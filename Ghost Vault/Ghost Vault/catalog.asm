; ============================================================
; catalog.asm - the catalog of hidden files (vault.cat)
;   S6.2: CatClear, CatAdd, CatAddDated, CatList, CatRemove,
;         CatGetCount, TodayStamp, CatBackup, CatRestore
;   S7.1: LabelCompare, CompareEntries, QuickSort (recursive),
;         CatSortBy, BinarySearch
;   S7.2: CatSave, CatLoad
;   S7.3: CatFindLabel, CatRecordHide, CatMenu (menu choice 5) and its
;         helpers PrintRow, ReadLine, SearchEntry, RemoveEntry
;
; vault.cat file format (S7.2):
;   "GVCT" (4 bytes) | count (DWORD, 0..32) | count entries of 304 bytes
; The entries are saved in array order (the order they were added).
;
; The catalog is an array of CAT_MAX CATENTRY structs (304 bytes
; each, see ghost.inc) plus a count. Entries 0..catCount-1 are used,
; with no gaps. catOrder[] holds entry indexes: CatList shows the
; entries in that order, and sorting only moves the indexes, never
; the 304-byte entries.
; The catalog never stores a password, a key or the hidden file's
; name: only the label the user typed.
; ============================================================

INCLUDE ghost.inc

PUBLIC catEntries, catOrder, catCount   ; the self-test reads them

ERROR_FILE_NOT_FOUND = 2            ; GetLastError values: the file
ERROR_PATH_NOT_FOUND = 3            ; or its folder does not exist
CAT_HEAD_SIZE        = 8            ; "GVCT" + count

.data?                              ; not stored in the .exe (Windows fills it with 0)
catEntries    CATENTRY CAT_MAX DUP(<>)
backupEntries CATENTRY CAT_MAX DUP(<>)  ; CatBackup / CatRestore

.data
catOrder     DWORD CAT_MAX DUP(0)   ; catOrder[i] = entry index shown at place i
catCount     DWORD 0                ; entries in use
backupCount  DWORD 0

emptyMsg     BYTE "The catalog is empty.",0
; column widths: No 4, Label 32, Size 12, Date 10, CRC32 8 (2 spaces between)
tableHead    BYTE "  No  Label                           ",
                  "Size (bytes)  Date        CRC32     Picture",0
twoSpaces    BYTE "  ",0
CAT_INPUT    = 64                   ; max characters read for one answer
catInput     BYTE CAT_INPUT + 1 DUP(0)
labelInput   BYTE CAT_INPUT + 1 DUP(0)
catMenuHead  BYTE "----- Catalog: ",0
catMenuOf    BYTE " of 32 entries -----",0
catMenuText  BYTE "1. List",0Dh,0Ah
             BYTE "2. Sort by label",0Dh,0Ah
             BYTE "3. Sort by size",0Dh,0Ah
             BYTE "4. Sort by date",0Dh,0Ah
             BYTE "5. Search by label",0Dh,0Ah
             BYTE "6. Remove an entry",0Dh,0Ah
             BYTE "7. Clear all entries",0Dh,0Ah
             BYTE "0. Back",0Dh,0Ah,0
catPrompt    BYTE "Your choice: ",0
catBadMsg    BYTE "Please enter a number from 0 to 7.",0
searchPrompt BYTE "Label to search for: ",0
labelRule    BYTE "A label has 1 to 31 characters.",0
notFoundMsg  BYTE "No entry has the label: ",0
sortedNote   BYTE "(The list is now sorted by label.)",0
removePrompt BYTE "Number of the entry to remove (Enter = cancel): ",0
numberRule   BYTE "Please enter a number from the No column.",0
sureMsg1     BYTE "Remove ",22h,0
sureMsg2     BYTE 22h," from the catalog? The picture itself is not deleted. (y/n): ",0
cancelMsg    BYTE "Nothing was removed.",0
removedMsg   BYTE "Removed, and the catalog was saved.",0
dashText     BYTE "-",0
zeroDigit    BYTE "0",0

.code

; ------------------------------------------------------------
; EntryAddress: address of entry number index.
;   address = catEntries + index * SIZEOF CATENTRY (304)
; Receives: index.  Returns: EAX = address
; ------------------------------------------------------------
EntryAddress PROC, index:DWORD
    mov  eax, index
    imul eax, eax, SIZEOF CATENTRY
    add  eax, OFFSET catEntries
    ret
EntryAddress ENDP

; ------------------------------------------------------------
; ResetOrder: catOrder = 0, 1, 2, ..., catCount-1 (the order the
; entries were added). Called after every add, remove or load.
; ------------------------------------------------------------
ResetOrder PROC USES ecx
    mov  ecx, 0
OrderLoop:
    cmp  ecx, catCount
    jae  Done
    mov  catOrder[ecx*4], ecx
    inc  ecx
    jmp  OrderLoop
Done:
    ret
ResetOrder ENDP

; ------------------------------------------------------------
; CatGetCount: Returns EAX = number of entries (the variable is catCount;
; MASM ignores case, so the procedure needs a different name).
; ------------------------------------------------------------
CatGetCount PROC
    mov  eax, catCount
    ret
CatGetCount ENDP

; ------------------------------------------------------------
; CatClear (S6.2): empty the catalog in memory (not the file).
; Returns: EAX = ERR_OK
; ------------------------------------------------------------
CatClear PROC
    mov  catCount, 0
    INVOKE WipeBytes, ADDR catEntries, CAT_MAX * SIZEOF CATENTRY
    mov  eax, ERR_OK
    ret
CatClear ENDP

; ------------------------------------------------------------
; TodayStamp (S6.2): today's date as one number YYYYMMDD.
;   year * 10000 + month * 100 + day, e.g. 20261212
; Returns: EAX = the date number
; ------------------------------------------------------------
TodayStamp PROC USES ebx
    LOCAL now:SYSTEMTIME
    INVOKE GetLocalTime, ADDR now
    movzx eax, now.wYear
    imul eax, eax, 10000
    movzx ebx, now.wMonth
    imul ebx, ebx, 100
    add  eax, ebx
    movzx ebx, now.wDay
    add  eax, ebx
    ret
TodayStamp ENDP

; ------------------------------------------------------------
; CatAddDated (S6.2): add one entry with a given date.
; The entry is wiped to zeros first, so the unused bytes after the
; label and the path are 0 (BinarySearch compares all 32 label bytes).
; Receives: pLabel (1..31 characters), pPicPath (1..259 characters),
;           payloadBytes, fileCrc, dateStamp (YYYYMMDD)
; Returns:  EAX = ERR_OK, ERR_CATALOG_FULL or ERR_INPUT
; ------------------------------------------------------------
CatAddDated PROC USES ebx edi, pLabel:PTR BYTE, pPicPath:PTR BYTE, payloadBytes:DWORD, fileCrc:DWORD, dateStamp:DWORD
    cmp  catCount, CAT_MAX
    jae  Full                           ; all 32 places used

    INVOKE Str_length, pLabel
    cmp  eax, 0
    je   BadInput                       ; empty label
    cmp  eax, LABEL_SIZE - 1
    ja   BadInput                       ; does not fit with its zero byte
    INVOKE Str_length, pPicPath
    cmp  eax, 0
    je   BadInput
    cmp  eax, PATH_SIZE - 1
    ja   BadInput

    INVOKE EntryAddress, catCount       ; the first free place
    mov  edi, eax
    INVOKE WipeBytes, edi, SIZEOF CATENTRY
    INVOKE Str_copy, pLabel, edi        ; entryLabel is at offset 0
    lea  ebx, (CATENTRY PTR [edi]).imagePath
    INVOKE Str_copy, pPicPath, ebx
    mov  eax, payloadBytes
    mov  (CATENTRY PTR [edi]).payloadBytes, eax
    mov  eax, fileCrc
    mov  (CATENTRY PTR [edi]).fileCrc, eax
    mov  eax, dateStamp
    mov  (CATENTRY PTR [edi]).dateStamp, eax

    inc  catCount
    INVOKE ResetOrder
    mov  eax, ERR_OK
    ret
Full:
    mov  eax, ERR_CATALOG_FULL
    ret
BadInput:
    mov  eax, ERR_INPUT
    ret
CatAddDated ENDP

; ------------------------------------------------------------
; CatAdd (S6.2): add one entry dated today (GetLocalTime).
; Receives: pLabel, pPicPath, payloadBytes, fileCrc
; Returns:  EAX = ERR_OK, ERR_CATALOG_FULL or ERR_INPUT
; ------------------------------------------------------------
CatAdd PROC, pLabel:PTR BYTE, pPicPath:PTR BYTE, payloadBytes:DWORD, fileCrc:DWORD
    INVOKE TodayStamp
    INVOKE CatAddDated, pLabel, pPicPath, payloadBytes, fileCrc, eax
    ret
CatAdd ENDP

; ------------------------------------------------------------
; CatRemove (S6.2): remove entry number index and close the gap:
; the entries after it move down one place (REP MOVSB).
; Receives: index (0 .. catCount-1, an index into the entry array)
; Returns:  EAX = ERR_OK or ERR_INPUT (no such entry)
; ------------------------------------------------------------
CatRemove PROC USES ecx esi edi, index:DWORD
    mov  eax, index
    cmp  eax, catCount
    jae  BadIndex                       ; unsigned: also catches "negative"

    INVOKE EntryAddress, index
    mov  edi, eax                       ; EDI = the entry to remove
    mov  esi, eax
    add  esi, SIZEOF CATENTRY           ; ESI = the entry after it
    mov  ecx, catCount
    dec  ecx
    sub  ecx, index                     ; entries after it
    imul ecx, ecx, SIZEOF CATENTRY      ; bytes to move
    cld
    rep  movsb                          ; move them down one place

    dec  catCount
    INVOKE EntryAddress, catCount       ; the old last place is now free
    INVOKE WipeBytes, eax, SIZEOF CATENTRY
    INVOKE ResetOrder
    mov  eax, ERR_OK
    ret
BadIndex:
    mov  eax, ERR_INPUT
    ret
CatRemove ENDP

; ------------------------------------------------------------
; Print2Digits: print 0..99 with a leading zero, e.g. 07.
; ------------------------------------------------------------
Print2Digits PROC, value:DWORD
    cmp  value, 10
    jae  NoZero
    INVOKE PrintText, ADDR zeroDigit
NoZero:
    INVOKE PrintDec32, value
    ret
Print2Digits ENDP

; ------------------------------------------------------------
; PrintDate: print a YYYYMMDD number as YYYY-MM-DD.
;   year = stamp / 10000, month = (stamp / 100) MOD 100,
;   day = stamp MOD 100
; ------------------------------------------------------------
PrintDate PROC USES eax ebx edx, stamp:DWORD
    mov  eax, stamp
    mov  edx, 0
    mov  ebx, 100
    div  ebx                            ; EAX = YYYYMM, EDX = DD
    push edx
    mov  edx, 0
    div  ebx                            ; EAX = YYYY, EDX = MM
    INVOKE PrintDec32, eax
    INVOKE PrintText, ADDR dashText
    INVOKE Print2Digits, edx
    INVOKE PrintText, ADDR dashText
    pop  edx
    INVOKE Print2Digits, edx
    ret
PrintDate ENDP

; ------------------------------------------------------------
; PrintRow (S6.2): print one table row: its number in the list,
; then label, size, date, CRC32 and picture path.
; Receives: number (1, 2, ...), index (entry index)
; ------------------------------------------------------------
PrintRow PROC USES eax edi, number:DWORD, index:DWORD
    INVOKE EntryAddress, index
    mov  edi, eax                       ; EDI = the entry
    INVOKE PrintDecPadded, number, 4
    INVOKE PrintText, ADDR twoSpaces
    INVOKE PrintPadded, edi, LABEL_SIZE ; entryLabel is at offset 0
    INVOKE PrintDecPadded, (CATENTRY PTR [edi]).payloadBytes, 12
    INVOKE PrintText, ADDR twoSpaces
    INVOKE PrintDate, (CATENTRY PTR [edi]).dateStamp
    INVOKE PrintText, ADDR twoSpaces
    INVOKE PrintHex32, (CATENTRY PTR [edi]).fileCrc
    INVOKE PrintText, ADDR twoSpaces
    lea  eax, (CATENTRY PTR [edi]).imagePath
    INVOKE PrintText, eax
    INVOKE PrintCrlf
    ret
PrintRow ENDP

; ------------------------------------------------------------
; CatList (S6.2): print the catalog as a table, in catOrder order.
; "No" is the place in this list (1, 2, 3, ...); the remove menu
; uses the same numbers.
; Returns: EAX = ERR_OK
; ------------------------------------------------------------
CatList PROC USES ecx
    cmp  catCount, 0
    jne  HasEntries
    INVOKE PrintText, ADDR emptyMsg
    INVOKE PrintCrlf
    mov  eax, ERR_OK
    ret
HasEntries:
    INVOKE PrintText, ADDR tableHead
    INVOKE PrintCrlf
    mov  ecx, 0                         ; ECX = place in the list
RowLoop:
    cmp  ecx, catCount
    jae  Done
    mov  eax, ecx
    inc  eax                            ; numbers start at 1
    INVOKE PrintRow, eax, catOrder[ecx*4]
    inc  ecx
    jmp  RowLoop
Done:
    mov  eax, ERR_OK
    ret
CatList ENDP

; ------------------------------------------------------------
; LabelCompare (S7.1): compare two 32-byte label fields with
; REPE CMPSB. The bytes after a label's zero byte are also 0, so
; comparing all 32 bytes gives normal string order ("alph" < "alpha"
; because 0 < 'a'). Upper case comes before lower case (ASCII order).
; Receives: pA, pB = two 32-byte label fields
; Returns:  EAX = -1 if A < B, 0 if equal, 1 if A > B
; ------------------------------------------------------------
LabelCompare PROC USES ecx esi edi, pA:PTR BYTE, pB:PTR BYTE
    mov  esi, pA
    mov  edi, pB
    mov  ecx, LABEL_SIZE
    cld
    repe cmpsb                          ; stop at the first different byte
    je   Equal                          ; all 32 bytes the same
    mov  al, [esi - 1]                  ; the two different bytes
    cmp  al, [edi - 1]                  ; (CMPSB already moved past them)
    jb   Less                           ; unsigned byte compare
    mov  eax, 1
    ret
Less:
    mov  eax, -1
    ret
Equal:
    mov  eax, 0
    ret
LabelCompare ENDP

; ------------------------------------------------------------
; CompareEntries (S7.1): compare entries idxA and idxB by the key.
;   SORT_LABEL: LabelCompare; SORT_SIZE: payloadBytes;
;   SORT_DATE: dateStamp (YYYYMMDD numbers sort like dates)
; Receives: idxA, idxB (entry indexes), sortKey
; Returns:  EAX = -1, 0 or 1 (like LabelCompare)
; ------------------------------------------------------------
CompareEntries PROC USES esi edi, idxA:DWORD, idxB:DWORD, sortKey:DWORD
    INVOKE EntryAddress, idxA
    mov  esi, eax
    INVOKE EntryAddress, idxB
    mov  edi, eax
    cmp  sortKey, SORT_SIZE
    je   BySize
    cmp  sortKey, SORT_DATE
    je   ByDate
    INVOKE LabelCompare, esi, edi       ; SORT_LABEL
    ret
BySize:
    mov  eax, (CATENTRY PTR [esi]).payloadBytes
    cmp  eax, (CATENTRY PTR [edi]).payloadBytes
    jmp  NumberResult
ByDate:
    mov  eax, (CATENTRY PTR [esi]).dateStamp
    cmp  eax, (CATENTRY PTR [edi]).dateStamp
NumberResult:
    jb   Less                           ; unsigned: sizes and dates
    ja   Greater
    mov  eax, 0
    ret
Less:
    mov  eax, -1
    ret
Greater:
    mov  eax, 1
    ret
CompareEntries ENDP

; ------------------------------------------------------------
; QuickSort (S7.1): sort catOrder[lowIdx..highIdx] by the key.
; Recursive, with the last element as the pivot (Lomuto partition):
;   i = low - 1
;   for j = low .. high-1:
;       if entry(order[j]) <= pivot entry: i = i + 1, swap order[i], order[j]
;   swap order[i+1], order[high]     -> the pivot is now in its place
;   QuickSort(low, i), QuickSort(i+2, high)
; Only the DWORD indexes move (swapped with XCHG), not the entries.
; lowIdx and highIdx are SIGNED because high can be -1 (empty part),
; so this procedure uses JGE/JG (signed jumps) for them.
; Receives: lowIdx, highIdx, sortKey
; ------------------------------------------------------------
QuickSort PROC USES eax ebx ecx edx, lowIdx:SDWORD, highIdx:SDWORD, sortKey:DWORD
    mov  eax, lowIdx
    cmp  eax, highIdx
    jge  Done                           ; 0 or 1 element: already sorted

    mov  eax, highIdx
    mov  ebx, catOrder[eax*4]           ; EBX = pivot (an entry index)
    mov  ecx, lowIdx
    dec  ecx                            ; ECX = i, end of the "<= pivot" part
    mov  edx, lowIdx                    ; EDX = j
PartLoop:
    cmp  edx, highIdx
    jge  PartDone
    INVOKE CompareEntries, catOrder[edx*4], ebx, sortKey
    cmp  eax, 0
    jg   NoSwap                         ; bigger than the pivot: leave it
    inc  ecx
    mov  eax, catOrder[ecx*4]           ; swap order[i] and order[j]
    xchg eax, catOrder[edx*4]
    mov  catOrder[ecx*4], eax
NoSwap:
    inc  edx
    jmp  PartLoop
PartDone:
    inc  ecx                            ; ECX = the pivot's final place
    mov  edx, highIdx
    mov  eax, catOrder[ecx*4]           ; swap order[i+1] and order[high]
    xchg eax, catOrder[edx*4]
    mov  catOrder[ecx*4], eax

    mov  eax, ecx
    dec  eax
    INVOKE QuickSort, lowIdx, eax, sortKey   ; the part before the pivot
    mov  eax, ecx
    inc  eax
    INVOKE QuickSort, eax, highIdx, sortKey  ; the part after the pivot
Done:
    ret
QuickSort ENDP

; ------------------------------------------------------------
; CatSortBy (S7.1): put catOrder in sorted order for the key.
; Receives: sortKey = SORT_LABEL, SORT_SIZE or SORT_DATE
; Returns:  EAX = ERR_OK or ERR_INPUT (unknown key)
; ------------------------------------------------------------
CatSortBy PROC, sortKey:DWORD
    cmp  sortKey, SORT_DATE
    ja   BadKey                         ; only 0, 1, 2
    INVOKE ResetOrder
    mov  eax, catCount
    dec  eax                            ; last place (-1 if empty: QuickSort does nothing)
    INVOKE QuickSort, 0, eax, sortKey
    mov  eax, ERR_OK
    ret
BadKey:
    mov  eax, ERR_INPUT
    ret
CatSortBy ENDP

; ------------------------------------------------------------
; BinarySearch (S7.1): find a label. catOrder must be sorted by
; label (call CatSortBy, SORT_LABEL first).
;   low = 0, high = count - 1
;   while low <= high:
;       mid = (low + high) / 2
;       compare the label with entry(order[mid])
;       equal: found; smaller: high = mid - 1; bigger: low = mid + 1
; The label is first copied into a zeroed 32-byte field, so it can be
; compared with LabelCompare (REPE CMPSB over 32 bytes).
; Receives: pLabel
; Returns:  EAX = entry index, or -1 if not found
; ------------------------------------------------------------
BinarySearch PROC USES ebx ecx edx esi, pLabel:PTR BYTE
    LOCAL key[LABEL_SIZE]:BYTE
    INVOKE Str_length, pLabel
    cmp  eax, 0
    je   NotFound                       ; empty label
    cmp  eax, LABEL_SIZE - 1
    ja   NotFound                       ; too long to be in the catalog
    lea  esi, key                       ; ESI = our 32-byte copy
    INVOKE WipeBytes, esi, LABEL_SIZE
    INVOKE Str_copy, pLabel, esi

    mov  ebx, 0                         ; EBX = low
    mov  edx, catCount
    dec  edx                            ; EDX = high (signed: -1 if empty)
SearchLoop:
    cmp  ebx, edx
    jg   NotFound                       ; signed: low > high, nothing left
    mov  ecx, ebx
    add  ecx, edx
    shr  ecx, 1                         ; ECX = mid = (low + high) / 2
    INVOKE EntryAddress, catOrder[ecx*4]
    INVOKE LabelCompare, esi, eax
    cmp  eax, 0
    je   Found
    jl   GoLeft                         ; our label is smaller
    mov  ebx, ecx
    inc  ebx                            ; low = mid + 1
    jmp  SearchLoop
GoLeft:
    mov  edx, ecx
    dec  edx                            ; high = mid - 1
    jmp  SearchLoop
Found:
    mov  eax, catOrder[ecx*4]           ; the entry index
    ret
NotFound:
    mov  eax, -1
    ret
BinarySearch ENDP

; ------------------------------------------------------------
; CatSave (S7.2): write the whole catalog to a file (replacing it).
;   CreateFile (CREATE_ALWAYS), WriteFile the 8-byte head, WriteFile
;   the entries, CloseHandle. Every WriteFile must write all bytes.
; Receives: pPath (e.g. "vault.cat")
; Returns:  EAX = ERR_OK or ERR_WRITE
; ------------------------------------------------------------
CatSave PROC USES ebx ecx edx, pPath:PTR BYTE
    LOCAL hFile:DWORD, written:DWORD, result:DWORD
    LOCAL head[CAT_HEAD_SIZE]:BYTE
    mov  result, ERR_WRITE

    INVOKE CreateFile, pPath, GENERIC_WRITE, 0, 0, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, 0
    cmp  eax, INVALID_HANDLE_VALUE
    je   Finish                         ; could not create the file
    mov  hFile, eax

    ; the head: magic and count
    mov  DWORD PTR head[0], CAT_MAGIC   ; bytes "GVCT"
    mov  eax, catCount
    mov  DWORD PTR head[4], eax
    INVOKE WriteFile, hFile, ADDR head, CAT_HEAD_SIZE, ADDR written, 0
    cmp  eax, 0
    je   CloseIt                        ; WriteFile failed
    cmp  written, CAT_HEAD_SIZE
    jne  CloseIt

    ; the entries
    mov  ebx, catCount
    imul ebx, ebx, SIZEOF CATENTRY      ; EBX = bytes of entries
    INVOKE WriteFile, hFile, ADDR catEntries, ebx, ADDR written, 0
    cmp  eax, 0
    je   CloseIt
    cmp  written, ebx
    jne  CloseIt
    mov  result, ERR_OK
CloseIt:
    INVOKE CloseHandle, hFile
Finish:
    mov  eax, result
    ret
CatSave ENDP

; ------------------------------------------------------------
; CatLoad (S7.2): read the catalog from a file.
;   - file does not exist          -> empty catalog, ERR_OK
;   - cannot open it for another reason -> empty catalog, ERR_FILE
;   - damaged: short head, wrong magic, count above 32, the file is
;     shorter or longer than 8 + count*304 bytes, or an entry has a
;     bad label or path            -> empty catalog, ERR_CATALOG_BAD
; The entries are read into a buffer first and added one by one with
; CatAddDated, which checks the label and path lengths again and
; zeroes the unused bytes after them (BinarySearch needs that).
; Receives: pPath
; Returns:  EAX = ERR_OK, ERR_FILE, ERR_CATALOG_BAD or ERR_MEMORY
; ------------------------------------------------------------
CatLoad PROC USES ebx ecx edx esi, pPath:PTR BYTE
    LOCAL hFile:DWORD, got:DWORD, result:DWORD, fileCount:DWORD
    LOCAL pBuf:DWORD, bufSize:DWORD
    LOCAL head[CAT_HEAD_SIZE]:BYTE
    mov  pBuf, 0
    mov  hFile, INVALID_HANDLE_VALUE
    mov  result, ERR_CATALOG_BAD
    INVOKE CatClear                     ; start empty in every case

    INVOKE CreateFile, pPath, GENERIC_READ, FILE_SHARE_READ, 0, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, 0
    cmp  eax, INVALID_HANDLE_VALUE
    jne  Opened
    INVOKE GetLastError
    mov  result, ERR_OK                 ; no file yet: an empty catalog is fine
    cmp  eax, ERROR_FILE_NOT_FOUND
    je   Finish
    cmp  eax, ERROR_PATH_NOT_FOUND
    je   Finish
    mov  result, ERR_FILE               ; it exists but we cannot open it
    jmp  Finish
Opened:
    mov  hFile, eax

    ; the head: 8 bytes, "GVCT", count 0..32
    INVOKE ReadFile, hFile, ADDR head, CAT_HEAD_SIZE, ADDR got, 0
    cmp  eax, 0
    je   Finish
    cmp  got, CAT_HEAD_SIZE
    jne  Finish                         ; file too short
    cmp  DWORD PTR head[0], CAT_MAGIC
    jne  Finish                         ; wrong magic
    mov  eax, DWORD PTR head[4]
    cmp  eax, CAT_MAX
    ja   Finish                         ; count above 32 (unsigned)
    mov  fileCount, eax

    ; the entries: ask for one byte more than expected, so a file
    ; that is too long is noticed (got would be bigger)
    imul eax, eax, SIZEOF CATENTRY
    mov  bufSize, eax
    INVOKE AllocBuf, bufSize            ; bufSize + 1 zeroed bytes
    cmp  eax, 0
    jne  HaveBuf
    mov  result, ERR_MEMORY
    jmp  Finish
HaveBuf:
    mov  pBuf, eax
    mov  ebx, bufSize
    inc  ebx
    INVOKE ReadFile, hFile, pBuf, ebx, ADDR got, 0
    cmp  eax, 0
    je   Finish
    mov  eax, got
    cmp  eax, bufSize
    jne  Finish                         ; too short or too long

    ; add each entry; each label and path must end with a zero
    ; inside its field, then CatAddDated checks the rest
    mov  esi, pBuf
    mov  ecx, 0                         ; ECX = entry number
EntryLoop:
    cmp  ecx, fileCount
    jae  AllAdded
    cmp  (CATENTRY PTR [esi]).entryLabel[LABEL_SIZE - 1], 0
    jne  Damaged
    cmp  (CATENTRY PTR [esi]).imagePath[PATH_SIZE - 1], 0
    jne  Damaged
    lea  ebx, (CATENTRY PTR [esi]).imagePath
    INVOKE CatAddDated, esi, ebx, (CATENTRY PTR [esi]).payloadBytes,
                        (CATENTRY PTR [esi]).fileCrc, (CATENTRY PTR [esi]).dateStamp
    cmp  eax, ERR_OK
    jne  Damaged                        ; empty or too long label/path
    add  esi, SIZEOF CATENTRY
    inc  ecx
    jmp  EntryLoop
AllAdded:
    mov  result, ERR_OK
    jmp  Finish
Damaged:
    INVOKE CatClear                     ; do not keep half a catalog
Finish:
    cmp  hFile, INVALID_HANDLE_VALUE
    je   NoClose
    INVOKE CloseHandle, hFile
NoClose:
    INVOKE FreeBuf, pBuf                ; does nothing if pBuf = 0
    mov  eax, result
    ret
CatLoad ENDP

; ------------------------------------------------------------
; CatFindLabel (S7.3): sort the list by label, then BinarySearch.
; Receives: pLabel
; Returns:  EAX = entry index, or -1 if no entry has this label
; ------------------------------------------------------------
CatFindLabel PROC, pLabel:PTR BYTE
    INVOKE CatSortBy, SORT_LABEL
    INVOKE BinarySearch, pLabel
    ret
CatFindLabel ENDP

; ------------------------------------------------------------
; CatRecordHide (S7.3): after a successful hide, add an entry for
; the new picture and save the catalog file.
; The picture path is stored as a full path (GetFullPathName), so
; the entry is still right when the program runs from another folder.
; Labels must be different, so that search by label finds one entry.
; Receives: pLabel, pPicPath (the output picture), payloadBytes,
;           fileCrc (CRC32 of the hidden file's bytes), pCatPath
; Returns:  EAX = ERR_OK, ERR_CATALOG_FULL, ERR_INPUT (bad or used
;           label) or ERR_WRITE (the entry is added but not saved)
; ------------------------------------------------------------
CatRecordHide PROC USES ebx, pLabel:PTR BYTE, pPicPath:PTR BYTE, payloadBytes:DWORD, fileCrc:DWORD, pCatPath:PTR BYTE
    LOCAL fullPath[PATH_SIZE]:BYTE
    cmp  catCount, CAT_MAX
    jae  Full
    INVOKE CatFindLabel, pLabel
    cmp  eax, -1
    jne  BadLabel                       ; this label is already used

    mov  ebx, pPicPath                  ; EBX = the path we store
    INVOKE GetFullPathName, pPicPath, PATH_SIZE, ADDR fullPath, 0
    cmp  eax, 0
    je   AddIt                          ; failed: keep the typed path
    cmp  eax, PATH_SIZE
    jae  AddIt                          ; too long: keep the typed path
    lea  ebx, fullPath
AddIt:
    INVOKE CatAdd, pLabel, ebx, payloadBytes, fileCrc
    cmp  eax, ERR_OK
    jne  Finish                         ; ERR_INPUT for a bad label
    INVOKE CatSave, pCatPath
Finish:
    ret
Full:
    mov  eax, ERR_CATALOG_FULL
    ret
BadLabel:
    mov  eax, ERR_INPUT
    ret
CatRecordHide ENDP

; ------------------------------------------------------------
; ReadLine (S7.3): read one answer typed by the user (Irvine
; ReadString, at most CAT_INPUT characters).
; Receives: pBuf (CAT_INPUT + 1 bytes)
; Returns:  EAX = number of characters typed
; ------------------------------------------------------------
ReadLine PROC USES ecx edx, pBuf:PTR BYTE
    mov  edx, pBuf                      ; ReadString: EDX = buffer
    mov  ecx, CAT_INPUT                 ;             ECX = max characters
    call ReadString
    ret
ReadLine ENDP

; ------------------------------------------------------------
; SearchEntry (S7.3): ask for a label and show its entry.
; ------------------------------------------------------------
SearchEntry PROC USES eax ecx
    cmp  catCount, 0
    je   Empty
    INVOKE PrintText, ADDR searchPrompt
    INVOKE ReadLine, ADDR labelInput
    cmp  eax, 0
    je   BadLabel                       ; nothing typed
    cmp  eax, LABEL_SIZE - 1
    ja   BadLabel                       ; too long to be a label

    INVOKE CatFindLabel, ADDR labelInput ; EAX = entry index or -1
    cmp  eax, -1
    je   NotFound
    mov  ecx, 0                         ; find its place in the list
FindPlace:
    cmp  catOrder[ecx*4], eax
    je   PlaceFound
    inc  ecx
    jmp  FindPlace                      ; it is always there
PlaceFound:
    inc  ecx                            ; numbers start at 1
    INVOKE PrintText, ADDR tableHead
    INVOKE PrintCrlf
    INVOKE PrintRow, ecx, eax
    jmp  ShowNote
NotFound:
    INVOKE PrintText, ADDR notFoundMsg
    INVOKE PrintText, ADDR labelInput
    INVOKE PrintCrlf
ShowNote:
    INVOKE PrintText, ADDR sortedNote
    INVOKE PrintCrlf
    ret
BadLabel:
    INVOKE ShowError, ERR_INPUT
    INVOKE PrintText, ADDR labelRule
    INVOKE PrintCrlf
    ret
Empty:
    INVOKE PrintText, ADDR emptyMsg
    INVOKE PrintCrlf
    ret
SearchEntry ENDP

; ------------------------------------------------------------
; RemoveEntry (S7.3): show the list, ask for a number from the No
; column, ask y/n, then remove the entry and save the catalog.
; Only the catalog entry is removed, never the picture file.
; Receives: pCatPath
; ------------------------------------------------------------
RemoveEntry PROC USES eax ebx, pCatPath:PTR BYTE
    cmp  catCount, 0
    je   Empty
    INVOKE CatList                      ; the numbers to choose from
    INVOKE PrintText, ADDR removePrompt
    INVOKE ReadLine, ADDR catInput
    cmp  eax, 0
    je   Cancelled                      ; Enter alone = cancel
    INVOKE ParseNumber, ADDR catInput, eax ; EAX = number or -1
    cmp  eax, -1
    je   BadNumber
    cmp  eax, 0
    je   BadNumber                      ; the list starts at 1
    cmp  eax, catCount
    ja   BadNumber                      ; past the end of the list
    mov  ebx, catOrder[eax*4 - 4]       ; EBX = entry index of place eax

    INVOKE PrintText, ADDR sureMsg1     ; Remove "label" from the catalog? ...
    INVOKE EntryAddress, ebx
    INVOKE PrintText, eax
    INVOKE PrintText, ADDR sureMsg2
    INVOKE ReadLine, ADDR catInput
    cmp  eax, 1
    jne  Cancelled                      ; only "y" or "Y" removes
    mov  al, catInput[0]
    or   al, 20h                        ; 'Y' -> 'y' (upper to lower case)
    cmp  al, 'y'
    jne  Cancelled

    INVOKE CatRemove, ebx
    INVOKE CatSave, pCatPath
    cmp  eax, ERR_OK
    jne  SaveFailed
    INVOKE PrintText, ADDR removedMsg
    INVOKE PrintCrlf
    ret
SaveFailed:
    INVOKE ShowError, eax
    ret
BadNumber:
    INVOKE ShowError, ERR_INPUT
    INVOKE PrintText, ADDR numberRule
    INVOKE PrintCrlf
    ret
Cancelled:
    INVOKE PrintText, ADDR cancelMsg
    INVOKE PrintCrlf
    ret
Empty:
    INVOKE PrintText, ADDR emptyMsg
    INVOKE PrintCrlf
    ret
RemoveEntry ENDP

; ------------------------------------------------------------
; ClearAllEntries (catalog menu 7): ask "y/n"; with y, empty the
; catalog (CatClear) and save the empty catalog to vault.cat.
; Only the catalog list is emptied: no picture is deleted.
; Receives: pCatPath
; ------------------------------------------------------------
ClearAllEntries PROC USES eax, pCatPath:PTR BYTE
    cmp  catCount, 0
    je   Empty
    PRINT "Remove ALL "
    INVOKE PrintDec32, catCount
    PRINT " entries from the catalog? The pictures are not deleted. (y/n): "
    INVOKE ReadLine, ADDR catInput      ; EAX = characters typed
    cmp  eax, 1
    jne  Cancelled                      ; only "y" or "Y" clears
    mov  al, catInput[0]
    or   al, 20h                        ; 'Y' -> 'y'
    cmp  al, 'y'
    jne  Cancelled

    INVOKE CatClear                     ; count = 0 (memory)
    INVOKE CatSave, pCatPath            ; and the file
    cmp  eax, ERR_OK
    jne  SaveFailed
    PRINTLN "All entries were removed, and the empty catalog was saved."
    ret
SaveFailed:
    INVOKE ShowError, eax
    ret
Cancelled:
    INVOKE PrintText, ADDR cancelMsg    ; "Nothing was removed."
    INVOKE PrintCrlf
    ret
Empty:
    INVOKE PrintText, ADDR emptyMsg
    INVOKE PrintCrlf
    ret
ClearAllEntries ENDP

; ------------------------------------------------------------
; CatMenu (S7.3, menu choice 5): the catalog sub-menu. It repeats
; until the user picks 0 (back to the main menu).
;   1 list, 2/3/4 sort by label/size/date and list,
;   5 search by label, 6 remove an entry, 7 clear all entries
; Receives: pCatPath (the catalog file, "vault.cat")
; ------------------------------------------------------------
CatMenu PROC USES eax, pCatPath:PTR BYTE
ShowMenu:
    INVOKE PrintCrlf
    INVOKE PrintText, ADDR catMenuHead  ; ----- Catalog: N of 32 entries -----
    INVOKE PrintDec32, catCount
    INVOKE PrintText, ADDR catMenuOf
    INVOKE PrintCrlf
    INVOKE PrintText, ADDR catMenuText
AskChoice:
    INVOKE PrintText, ADDR catPrompt
    INVOKE ReadLine, ADDR catInput
    INVOKE ParseChoice, ADDR catInput, eax, 7 ; EAX = 0..7 or -1
    cmp  eax, -1
    jne  ChoiceOk
    INVOKE ShowError, ERR_INPUT
    INVOKE PrintText, ADDR catBadMsg
    INVOKE PrintCrlf
    jmp  AskChoice
ChoiceOk:
    cmp  eax, 0
    je   Back
    cmp  eax, 1
    je   ListIt
    cmp  eax, 5
    je   SearchIt
    cmp  eax, 6
    je   RemoveIt
    cmp  eax, 7
    je   ClearIt
    sub  eax, 2                         ; choices 2, 3, 4 -> SORT_LABEL, SORT_SIZE, SORT_DATE
    INVOKE CatSortBy, eax
ListIt:
    INVOKE CatList
    jmp  ShowMenu
SearchIt:
    INVOKE SearchEntry
    jmp  ShowMenu
RemoveIt:
    INVOKE RemoveEntry, pCatPath
    jmp  ShowMenu
ClearIt:
    INVOKE ClearAllEntries, pCatPath
    jmp  ShowMenu
Back:
    ret
CatMenu ENDP

; ------------------------------------------------------------
; CatBackup / CatRestore: copy the whole catalog aside and back.
; The self-test uses them so menu 6 does not lose the user's
; catalog in memory (the vault.cat file is never touched by tests).
; ------------------------------------------------------------
CatBackup PROC USES ecx esi edi
    mov  esi, OFFSET catEntries
    mov  edi, OFFSET backupEntries
    mov  ecx, CAT_MAX * SIZEOF CATENTRY
    cld
    rep  movsb
    mov  eax, catCount
    mov  backupCount, eax
    mov  eax, ERR_OK
    ret
CatBackup ENDP

CatRestore PROC USES ecx esi edi
    mov  esi, OFFSET backupEntries
    mov  edi, OFFSET catEntries
    mov  ecx, CAT_MAX * SIZEOF CATENTRY
    cld
    rep  movsb
    mov  eax, backupCount
    mov  catCount, eax
    INVOKE ResetOrder
    mov  eax, ERR_OK
    ret
CatRestore ENDP

END
