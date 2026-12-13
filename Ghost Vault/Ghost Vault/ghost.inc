; ============================================================
; ghost.inc - shared include file for every Ghost-Vault module
; Every .asm file starts with:  INCLUDE ghost.inc
; It brings in Irvine32, our constants, error codes and the
; PROTO line of every procedure (all STDCALL, called with INVOKE).
; ============================================================

INCLUDE Irvine32.inc

; ---------- Constants ----------
HEADER_SIZE = 56            ; vault header size in bytes (stored in carriers 0..447)

DEBUG EQU 1                 ; 1 = print extra debug output, 0 = final build
                            ; use it like:  IF DEBUG ... ENDIF

PATH_SIZE = 260             ; bytes for one file path (Windows MAX_PATH)

; ---------- Error codes (returned in EAX, 0 = success) ----------
ERR_OK            EQU 0     ; success
ERR_FILE          EQU 1     ; could not open or read file
ERR_NOT_BMP       EQU 2     ; not a valid BMP
ERR_UNSUPPORTED   EQU 3     ; unsupported BMP (not 24-bit, compressed or top-down)
ERR_TOO_BIG       EQU 4     ; secret too big for this picture
ERR_NO_VAULT      EQU 5     ; no Ghost-Vault data found
ERR_BAD_PASSWORD  EQU 6     ; wrong password or damaged data
ERR_WRITE         EQU 7     ; write failed
ERR_MEMORY        EQU 8     ; out of memory
ERR_CANCELLED     EQU 9     ; cancelled by user (ESC)
ERR_CATALOG_FULL  EQU 10    ; catalog full
ERR_INPUT         EQU 11    ; invalid input
ERR_SIZE_MISMATCH EQU 12    ; the two pictures have a different width or height
ERR_CATALOG_BAD   EQU 13    ; vault.cat is damaged (the catalog starts empty)
ERR_LAST          EQU 13    ; highest error code (size of the message table - 1)

; ---------- BMP file layout (S2.1) ----------
; All numbers in a BMP file are little-endian.
; A BMP starts with the 14-byte file header, then the 40-byte info header.
BMPFILEHDR STRUCT
    bfType       WORD  ?    ; offset 0:  must be 'BM' (bytes 42h 4Dh = WORD 4D42h)
    bfSize       DWORD ?    ; offset 2:  file size (we do not trust it)
    bfReserved1  WORD  ?    ; offset 6
    bfReserved2  WORD  ?    ; offset 8
    bfOffBits    DWORD ?    ; offset 10: where the pixel bytes start
BMPFILEHDR ENDS

BMPINFOHDR STRUCT           ; starts at file offset 14
    biSize          DWORD  ?    ; offset 14: header size, must be >= 40
    biWidth         SDWORD ?    ; offset 18: width in pixels, > 0
    biHeight        SDWORD ?    ; offset 22: > 0 = bottom-up, < 0 = top-down (rejected)
    biPlanes        WORD   ?    ; offset 26: must be 1
    biBitCount      WORD   ?    ; offset 28: must be 24
    biCompression   DWORD  ?    ; offset 30: must be 0 (BI_RGB, no compression)
    biSizeImage     DWORD  ?    ; offset 34
    biXPelsPerMeter SDWORD ?    ; offset 38
    biYPelsPerMeter SDWORD ?    ; offset 42
    biClrUsed       DWORD  ?    ; offset 46
    biClrImportant  DWORD  ?    ; offset 50
BMPINFOHDR ENDS

BMP_INFO_START = 14         ; file offset of the info header (= SIZEOF BMPFILEHDR)
BMP_MIN_SIZE   = 54         ; 14 + 40: smallest possible BMP file
BMP_SIGNATURE  = 4D42h      ; 'BM' read as a little-endian WORD
HEADER_BITS    = HEADER_SIZE * 8    ; 448 carriers hold the vault header

; ---------- Vault header (S5.2) ----------
; Stored in plain order in carriers 0..447 (56 bytes x 8 bits).
; The UNION puts two names on the SAME 4 bytes at offset 0:
;   magic      = the 4 letters "GVLT" as bytes
;   magicValue = the same 4 bytes read as one DWORD (VAULT_MAGIC),
;                so one CMP checks all 4 letters
VAULTHDR STRUCT
    UNION
      magic      BYTE  4 DUP(?) ; offset 0:  "GVLT" as 4 bytes
      magicValue DWORD ?        ; offset 0:  the same 4 bytes as a DWORD
    ENDS                        ; the union is 4 bytes, like before
    version    BYTE  ?          ; offset 4:  VAULT_VERSION
    flags      BYTE  ?          ; offset 5:  0 (not used yet)
    reserved   WORD  ?          ; offset 6:  0
    payloadLen DWORD ?          ; offset 8:  bytes of encrypted payload
    salt       BYTE  16 DUP(?)  ; offset 12: for KdfDerive
    nonce      BYTE  8 DUP(?)   ; offset 28: first half of the CTR counter block
    tag        BYTE  16 DUP(?)  ; offset 36: zeros (room for a MAC later)
    headerCrc  DWORD ?          ; offset 52: CalcCrc32 of bytes 0..51
VAULTHDR ENDS

VAULT_MAGIC    = 544C5647h  ; "GVLT" read as a little-endian DWORD ('G' is the low byte)
VAULT_VERSION  = 1
HDR_CRC_BYTES  = 52         ; the header CRC covers bytes 0..51
PAYLOAD_EXTRA  = 5          ; nameLen byte (1) + CRC32 (4) around name and file
NAME_MAX       = 255        ; a name length must fit in one byte
PASS_MAX       = 64         ; longest password we read

; ---------- Scatter walker (S6.1) ----------
; Gives the payload positions 0..M-1 in a mixed-up order, each
; exactly once, without any big table (cycle-walking over an LCG).
WALKER STRUCT
    lcgState DWORD ?        ; LCG state (must stay the FIRST field)
    bitMask  DWORD ?        ; 2^k - 1, the smallest 2^k >= M
    posCount DWORD ?        ; M = number of payload carriers
WALKER ENDS
LCG_MUL = 1664525
LCG_ADD = 1013904223

; ---------- Catalog (S6.2) ----------
; One catalog entry = 304 bytes. It never holds a password, a key
; or the hidden file's name (the label is chosen by the user).
; Field names: "label" is a MASM directive and "crc32" an x86
; instruction (MASM ignores case), so we use entryLabel and fileCrc.
CATENTRY STRUCT
    entryLabel   BYTE 32 DUP(?)     ; offset 0:   zero-terminated, 1..31 characters
    imagePath    BYTE 260 DUP(?)    ; offset 32:  full path of the picture with the data
    payloadBytes DWORD ?            ; offset 292: size of the encrypted payload
    fileCrc      DWORD ?            ; offset 296: CRC32 of the hidden file's bytes
    dateStamp    DWORD ?            ; offset 300: YYYYMMDD, e.g. 20261212
CATENTRY ENDS
CAT_MAX       = 32          ; entries in the catalog
LABEL_SIZE    = 32          ; bytes in entryLabel (31 characters + zero)
CAT_MAGIC     = 54435647h   ; "GVCT" read as a little-endian DWORD
SORT_LABEL    = 0
SORT_SIZE     = 1
SORT_DATE     = 2

; ---------- Windows functions missing from Irvine's SmallWin.inc ----------
INVALID_FILE_SIZE = 0FFFFFFFFh      ; GetFileSize returns this on error
GetFileSize PROTO, hFile:DWORD, lpFileSizeHigh:PTR DWORD    ; returns size in EAX
DeleteFile  EQU <DeleteFileA>
DeleteFile  PROTO, lpFileName:PTR BYTE                      ; EAX = 0 on failure
GetFullPathName EQU <GetFullPathNameA>
GetFullPathName PROTO, lpFileName:PTR BYTE, nBufferLength:DWORD, lpBuffer:PTR BYTE, lpFilePart:PTR DWORD
lstrcmpi    EQU <lstrcmpiA>
lstrcmpi    PROTO, lpString1:PTR BYTE, lpString2:PTR BYTE    ; 0 = equal, ignoring case
GetAsyncKeyState PROTO, vKey:DWORD          ; user32: AX bit 15 = key is down now,
                                            ;         bit 0 = pressed since the last call

; ---------- Windows dialogs and Shell (menu only) ----------
; comdlg32.lib: GetOpenFileName, GetSaveFileName
; shell32.lib:  SHBrowseForFolder, SHGetPathFromIDList, ShellExecute
; ole32.lib:    CoInitialize, CoTaskMemFree
; kernel32.lib: GetConsoleWindow, Get/SetCurrentDirectory, GetTempPath
OPENFILENAME STRUCT                 ; 88 bytes, filled in for the Open/Save dialog
    lStructSize       DWORD ?       ; SIZEOF OPENFILENAME
    hwndOwner         DWORD ?       ; the console window, so the dialog comes to the front
    hInstance         DWORD ?
    lpstrFilter       DWORD ?       ; "text",0,"*.bmp",0, ... ,0
    lpstrCustomFilter DWORD ?
    nMaxCustFilter    DWORD ?
    nFilterIndex      DWORD ?
    lpstrFile         DWORD ?       ; buffer that gets the chosen path
    nMaxFile          DWORD ?       ; size of that buffer
    lpstrFileTitle    DWORD ?
    nMaxFileTitle     DWORD ?
    lpstrInitialDir   DWORD ?
    lpstrTitle        DWORD ?       ; dialog title
    Flags             DWORD ?       ; OFN_... below
    nFileOffset       WORD  ?
    nFileExtension    WORD  ?
    lpstrDefExt       DWORD ?       ; "bmp": added if the user types no extension
    lCustData         DWORD ?
    lpfnHook          DWORD ?
    lpTemplateName    DWORD ?
    pvReserved        DWORD ?
    dwReserved        DWORD ?
    FlagsEx           DWORD ?
OPENFILENAME ENDS
OFN_OVERWRITEPROMPT = 2         ; Save: ask before replacing a file
OFN_HIDEREADONLY    = 4
OFN_NOCHANGEDIR     = 8
OFN_PATHMUSTEXIST   = 800h
OFN_FILEMUSTEXIST   = 1000h     ; Open: the file must exist

BROWSEINFO STRUCT                   ; 32 bytes, for the folder dialog
    hwndOwner      DWORD ?
    pidlRoot       DWORD ?
    pszDisplayName DWORD ?          ; PATH_SIZE buffer (the folder's display name)
    lpszTitle      DWORD ?          ; text shown above the tree
    ulFlags        DWORD ?          ; BIF_... below
    lpfn           DWORD ?
    lParam         DWORD ?
    iImage         DWORD ?
BROWSEINFO ENDS
BIF_RETURNONLYFSDIRS = 1        ; only real folders
BIF_NEWDIALOGSTYLE   = 40h      ; resizable dialog with "Make New Folder"
SW_SHOWNORMAL        = 1

GetConsoleWindow    PROTO                                   ; EAX = console window handle
GetCurrentDirectory EQU <GetCurrentDirectoryA>
GetCurrentDirectory PROTO, bufLen:DWORD, pBuf:PTR BYTE
SetCurrentDirectory EQU <SetCurrentDirectoryA>
SetCurrentDirectory PROTO, pPathName:PTR BYTE
GetTempPath         EQU <GetTempPathA>
GetTempPath         PROTO, bufLen:DWORD, pBuf:PTR BYTE      ; EAX = length, ends with "\"
GetOpenFileName     EQU <GetOpenFileNameA>
GetOpenFileName     PROTO, pOfn:PTR OPENFILENAME            ; EAX = 0 if cancelled
GetSaveFileName     EQU <GetSaveFileNameA>
GetSaveFileName     PROTO, pOfn:PTR OPENFILENAME            ; EAX = 0 if cancelled
SHBrowseForFolder   EQU <SHBrowseForFolderA>
SHBrowseForFolder   PROTO, pBi:PTR BROWSEINFO               ; EAX = item list (PIDL) or 0
SHGetPathFromIDList EQU <SHGetPathFromIDListA>
SHGetPathFromIDList PROTO, pidl:DWORD, pPath:PTR BYTE       ; EAX = 0 if not a real folder
ShellExecute        EQU <ShellExecuteA>
ShellExecute        PROTO, ownerWnd:DWORD, pVerb:PTR BYTE, pFile:PTR BYTE, pParams:PTR BYTE,
                           pDir:PTR BYTE, showCmd:DWORD     ; EAX > 32 = success
CoInitialize        PROTO, pReserved:DWORD                  ; COM, needed by SHBrowseForFolder
CoTaskMemFree       PROTO, pMem:DWORD                       ; frees the PIDL

; ---------- Progress bar (S8.1) ----------
BAR_WIDTH         = 20      ; characters between [ and ]
PROGRESS_PAUSE_MS = 10      ; tiny Sleep after each new percent, so the bar is
                            ; visible on small files (at most 101 x 10 ms = 1 s)

; ---------- Macros (S8.2) ----------
; PRINT "text": print a fixed text. The macro puts the text (with a
; zero byte) in the data segment under a new unique label, switches
; back to the code segment and calls PrintText with its address.
; Example:  PRINT "Saved:     "
;   expands to:   .data
;                 ??0001 BYTE "Saved:     ",0
;                 .code
;                 INVOKE PrintText, ADDR ??0001
; All registers are kept (PrintText keeps them).
PRINT MACRO text
    LOCAL textLabel             ;; MASM makes a new name (??0001, ...) each time
.data
textLabel BYTE text, 0
.code
    INVOKE PrintText, ADDR textLabel
ENDM

; PRINTLN "text": PRINT, then go to a new line.
PRINTLN MACRO text
    PRINT text
    INVOKE PrintCrlf
ENDM

; ---------- Procedure prototypes ----------
; These are only declarations. The procedures are written in later steps.
; Unless marked "returns value", a procedure returns an error code in EAX.

; ----- util.asm -----
LoadFile        PROTO, pPath:PTR BYTE, ppBuf:PTR DWORD, pSize:PTR DWORD
SaveFile        PROTO, pPath:PTR BYTE, pBuf:PTR BYTE, bufSize:DWORD
FreeBuf         PROTO, pBuf:PTR BYTE
AllocBuf        PROTO, bufSize:DWORD                    ; returns value: zeroed buffer (+1 byte), or 0
WipeBytes       PROTO, pBuf:PTR BYTE, count:DWORD       ; overwrite with zeros
ReadPassword    PROTO, pBuf:PTR BYTE, maxLen:DWORD, pLen:PTR DWORD ; prints * for each key
ShowError       PROTO, errCode:DWORD                    ; prints "Error N: message"
GetErrorText    PROTO, errCode:DWORD                    ; returns value: address of the message
ParseChoice     PROTO, pText:PTR BYTE, textLen:DWORD, maxChoice:DWORD ; returns value: 0..maxChoice, or -1 if invalid
; Print helpers. They use WriteFile, so the text also appears when the
; output is redirected to a file (Irvine's WriteString only works on a
; real console window). All of them keep every register unchanged.
PrintText       PROTO, pText:PTR BYTE                   ; zero-terminated text
PrintCrlf       PROTO                                   ; new line
PrintHex32      PROTO, value:DWORD                      ; 8 hex digits
PrintDec32      PROTO, value:DWORD                      ; unsigned decimal
PrintDecPadded  PROTO, value:DWORD, fieldWidth:DWORD    ; right-aligned in fieldWidth columns
PrintPadded     PROTO, pText:PTR BYTE, fieldWidth:DWORD ; text, then spaces up to fieldWidth
ParseNumber     PROTO, pText:PTR BYTE, textLen:DWORD    ; returns value: 0..99999999, or -1 if not a number
PrintHexBytes   PROTO, pBuf:PTR BYTE, count:DWORD      ; bytes as hex, 2 digits each
PrintFixed      PROTO, pReal:PTR REAL8, decimals:DWORD  ; e.g. 51.14 (decimals 1..9)
RoundScaled     PROTO, pReal:PTR REAL8, scale:DWORD     ; returns value: round(value * scale)
; Command line: copy the next word (or "quoted text") into pArg.
NextArg         PROTO, pCmd:PTR BYTE, pArg:PTR BYTE, argMax:DWORD ; returns value: pointer after the word, or 0 if none

; ----- bmp.asm -----
ValidateBmp     PROTO, pBmp:PTR BYTE, fileSize:DWORD
GetStride       PROTO, imgWidth:DWORD                   ; returns value: row stride
GetCarrierCount PROTO, pBmp:PTR BYTE                    ; returns value: N = width*3*height
GetCapacity     PROTO, carriers:DWORD                   ; returns value: (N - 448) / 8, or 0
ShowBmpInfo     PROTO, pPath:PTR BYTE                   ; menu 3: load, check, print info
CarrierOffset   PROTO, pBmp:PTR BYTE, index:DWORD       ; returns value: byte offset in file
MakeOutputCopy  PROTO, pSrc:PTR BYTE, fileSize:DWORD, ppCopy:PTR DWORD

; ----- stego.asm -----
EmbedBit        PROTO, pBmp:PTR BYTE, index:DWORD, bitVal:DWORD
ExtractBit      PROTO, pBmp:PTR BYTE, index:DWORD       ; returns value: 0 or 1
EmbedBytes      PROTO, pBmp:PTR BYTE, startCarrier:DWORD, pData:PTR BYTE, dataLen:DWORD
ExtractBytes    PROTO, pBmp:PTR BYTE, startCarrier:DWORD, pData:PTR BYTE, dataLen:DWORD
HideInCopy      PROTO, pCover:PTR BYTE, coverSize:DWORD, pData:PTR BYTE, dataLen:DWORD, ppOut:PTR DWORD
EmbedHeader     PROTO, pBmp:PTR BYTE, pHdr:PTR BYTE     ; 56 bytes into carriers 0..447
ExtractHeader   PROTO, pBmp:PTR BYTE, pHdr:PTR BYTE     ; checks magic, version, header CRC
LcgNext         PROTO, pState:PTR DWORD                 ; returns value: new state
ScatterStart    PROTO, pWalk:PTR WALKER, seed:DWORD, positions:DWORD
ScatterNext     PROTO, pWalk:PTR WALKER                 ; returns value: next position 0..M-1
EmbedPayload    PROTO, pBmp:PTR BYTE, pData:PTR BYTE, dataLen:DWORD, seed:DWORD
ExtractPayload  PROTO, pBmp:PTR BYTE, pData:PTR BYTE, dataLen:DWORD, seed:DWORD

; ----- vault.asm (S5.2) -----
FileNamePart    PROTO, pPath:PTR BYTE                   ; returns value: address of the name after the last \ / :
HideCore        PROTO, pCover:PTR BYTE, coverSize:DWORD, pSecret:PTR BYTE, secretLen:DWORD,
                       pName:PTR BYTE, pPass:PTR BYTE, passLen:DWORD, ppOut:PTR DWORD
ExtractCore     PROTO, pBmp:PTR BYTE, bmpSize:DWORD, pPass:PTR BYTE, passLen:DWORD,
                       ppFile:PTR DWORD, pFileLen:PTR DWORD, pName:PTR BYTE, pCrc:PTR DWORD
HideFile        PROTO, pSecretPath:PTR BYTE, pCoverPath:PTR BYTE, pOutPath:PTR BYTE, pPass:PTR BYTE,
                       pPayloadLen:PTR DWORD, pFileCrc:PTR DWORD  ; the last two may be 0 (not wanted)
HideFileNamed   PROTO, pSecretPath:PTR BYTE, pStoredName:PTR BYTE, pCoverPath:PTR BYTE, pOutPath:PTR BYTE,
                       pPass:PTR BYTE, pPayloadLen:PTR DWORD, pFileCrc:PTR DWORD ; HideFile with a chosen stored name
ExtractFile     PROTO, pStegoPath:PTR BYTE, pOutFolder:PTR BYTE, pPass:PTR BYTE
ExtractFileTo   PROTO, pStegoPath:PTR BYTE, pOutFolder:PTR BYTE, pPass:PTR BYTE,
                       pSavedPath:PTR BYTE              ; also gives the saved file's path (or 0)

; ----- report.asm -----
CountChanged    PROTO, pBmpA:PTR BYTE, pBmpB:PTR BYTE   ; returns value: changed byte count
ComputeMse      PROTO, pBmpA:PTR BYTE, pBmpB:PTR BYTE, pMse:PTR REAL8
ComputePsnr     PROTO, pMse:PTR REAL8, pPsnr:PTR REAL8   ; returns value: 1 if MSE = 0 (identical), else 0
ShowCompare     PROTO, pPathA:PTR BYTE, pPathB:PTR BYTE ; menu 4: print changed, MSE, PSNR
; Progress bar and ESC cancel (S8.1). Everything is silent unless the
; PUBLIC flag progressOn = 1 (only the menu sets it), so /selftest,
; /hide and /extract never draw or wait.
ProgressStart   PROTO                                   ; remember the start time
ProgressStep    PROTO, doneCount:DWORD, totalCount:DWORD ; returns ERR_OK or ERR_CANCELLED
ProgressEnd     PROTO, result:DWORD                     ; new line, time taken
DrawProgress    PROTO, percent:DWORD                    ; [#####---------------] 25%

; ----- crc.asm -----
BuildCrcTable   PROTO
; Note: the name "Crc32" cannot be used because CRC32 is also an x86
; instruction and MASM ignores upper/lower case in names.
CalcCrc32       PROTO, pBuf:PTR BYTE, bufLen:DWORD      ; returns value: CRC32

; ----- aes.asm -----
KeyExpansion128 PROTO, pKey:PTR BYTE, pRoundKeys:PTR BYTE   ; 16-byte key -> 176 bytes
AesEncryptBlock PROTO, pRoundKeys:PTR BYTE, pIn:PTR BYTE, pOut:PTR BYTE
AesCtr          PROTO, pKey:PTR BYTE, pCounter:PTR BYTE, pBuf:PTR BYTE, bufLen:DWORD ; in place
SubBytes        PROTO, pState:PTR BYTE                  ; 16-byte state
ShiftRows       PROTO, pState:PTR BYTE
MixColumns      PROTO, pState:PTR BYTE
AddRoundKey     PROTO, pState:PTR BYTE, pRoundKey:PTR BYTE
IncCounter128   PROTO, pCounter:PTR BYTE                ; big-endian +1 on 16 bytes
IF DEBUG
AesSetTrace     PROTO, onOff:DWORD                      ; 1 = print state after every round
ENDIF

; ----- kdf.asm -----
InitRandom      PROTO                                   ; call once at program start
MakeSaltNonce   PROTO, pSalt:PTR BYTE, pNonce:PTR BYTE  ; 16-byte salt, 8-byte nonce
KdfDerive       PROTO, pPass:PTR BYTE, passLen:DWORD, pSalt:PTR BYTE, pKeyOut:PTR BYTE
DerivePositionSeed PROTO, pKey:PTR BYTE                 ; returns value: 32-bit LCG seed

; ----- catalog.asm -----
; catOrder[] holds entry indexes; lists, sorting and searching use it.
CatClear        PROTO                                   ; empty the catalog (memory only)
CatAdd          PROTO, pLabel:PTR BYTE, pPicPath:PTR BYTE, payloadBytes:DWORD, fileCrc:DWORD ; date = today
CatAddDated     PROTO, pLabel:PTR BYTE, pPicPath:PTR BYTE, payloadBytes:DWORD, fileCrc:DWORD, dateStamp:DWORD
CatList         PROTO                                   ; table in catOrder order
CatRemove       PROTO, index:DWORD                      ; index into the entry array
CatGetCount     PROTO                                   ; returns value: number of entries
CatSortBy       PROTO, sortKey:DWORD                    ; SORT_LABEL / SORT_SIZE / SORT_DATE
QuickSort       PROTO, lowIdx:SDWORD, highIdx:SDWORD, sortKey:DWORD ; sorts catOrder[lowIdx..highIdx]
BinarySearch    PROTO, pLabel:PTR BYTE                  ; returns value: entry index, or -1 (catOrder must be label-sorted)
CatSave         PROTO, pPath:PTR BYTE
CatLoad         PROTO, pPath:PTR BYTE                   ; missing file = empty catalog, ERR_OK
CatBackup       PROTO                                   ; copy the catalog aside (self-test)
CatRestore      PROTO                                   ; and put it back
TodayStamp      PROTO                                   ; returns value: YYYYMMDD from GetLocalTime
CatFindLabel    PROTO, pLabel:PTR BYTE                  ; returns value: entry index, or -1 (sorts by label first)
CatRecordHide   PROTO, pLabel:PTR BYTE, pPicPath:PTR BYTE, payloadBytes:DWORD, fileCrc:DWORD, pCatPath:PTR BYTE
CatMenu         PROTO, pCatPath:PTR BYTE                ; menu choice 5

; ----- dialogs.asm (menu only: never used by /selftest, /hide, /extract) -----
PICK_OPEN_ANY = 0               ; Open dialog, all files
PICK_OPEN_BMP = 1               ; Open dialog, *.bmp
PICK_SAVE_BMP = 2               ; Save dialog, *.bmp, asks before overwriting
PICK_FOLDER   = 3               ; folder dialog
PICK_SECRET   = 4               ; like PICK_OPEN_ANY, and N = write a message in Notepad
PickFile        PROTO, pBuf:PTR BYTE, pTitle:PTR BYTE, kind:DWORD ; returns value: 1 = chosen, 0 = cancelled
PickFolder      PROTO, pBuf:PTR BYTE, pTitle:PTR BYTE   ; returns value: 1 = chosen, 0 = cancelled
WriteMessage    PROTO, pPathOut:PTR BYTE                ; temp .txt + Notepad; ERR_OK, else the file is gone
IsSafeExtension PROTO, pPath:PTR BYTE                   ; returns value: 1 = on the safe list, 0 = not
OpenWithViewer  PROTO, pPath:PTR BYTE                   ; ShellExecute "open": ERR_OK or ERR_FILE

; ----- selftest.asm -----
RunAllTests     PROTO
