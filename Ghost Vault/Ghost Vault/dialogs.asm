; ============================================================
; dialogs.asm - standard Windows dialogs and Shell helpers.
; Used by the MENU only (main.asm). The self-tests, /hide and
; /extract never call the dialog code, so they stay silent and
; never wait.
;   PickFile:   Open dialog (all files or *.bmp) or Save dialog (*.bmp)
;   PickFolder: folder dialog (SHBrowseForFolder)
;   WriteMessage: a temp .txt file written in Notepad, as the secret
;   IsSafeExtension: is a file type on the safe list (pure helper,
;                    tested by the self-tests)
;   OpenWithViewer:  open a file with its default program
;
; The Open dialog may change the program's current folder, and
; vault.cat is opened from the current folder. So every dialog
; saves the current folder first and puts it back afterwards.
; ============================================================

INCLUDE ghost.inc

.data
; Filters: pairs of "text shown",0,"pattern",0 and one extra 0 at the end
allFilter BYTE "All files (*.*)",0,"*.*",0,0
bmpFilter BYTE "BMP pictures (*.bmp)",0,"*.bmp",0,"All files (*.*)",0,"*.*",0,0
bmpExt    BYTE "bmp",0                  ; Save: added when no extension is typed
savedDir  BYTE PATH_SIZE DUP(0)         ; current folder before a dialog

; ----- WriteMessage -----
openVerb   BYTE "open",0
notepadExe BYTE "notepad.exe",0
msgPrefix  BYTE "GhostVault_message_",0     ; temp name: prefix + 8 hex digits + .txt
txtExt     BYTE ".txt",0
hexChars   BYTE "0123456789ABCDEF"
TEMP_ROOM  = 40                             ; room for our name after the temp folder
paramBuf   BYTE PATH_SIZE + 2 DUP(0)        ; the temp path in double quotes
enterBuf   BYTE 16 DUP(0)                   ; whatever is typed before Enter

; ----- IsSafeExtension -----
; Only these file types may be opened automatically. They are opened
; by a viewer or editor and cannot run code by themselves. Types like
; exe, bat, cmd, ps1, vbs, js, lnk, scr, dll, msi are NOT here, and
; anything not on the list counts as unsafe.
; A 2D array of characters: every row is SAFE_ROW bytes (the word,
; then zero bytes), so row r starts at safeExts + r*SAFE_ROW.
SAFE_ROW = 5                                ; 4 letters at most + zero byte
safeExts   BYTE "txt",0,0
           BYTE "md",0,0,0
           BYTE "png",0,0
           BYTE "jpg",0,0
           BYTE "jpeg",0
           BYTE "bmp",0,0
           BYTE "gif",0,0
           BYTE "pdf",0,0
           BYTE "csv",0,0
SAFE_COUNT = ($ - safeExts) / SAFE_ROW      ; 9 rows

.code

; ------------------------------------------------------------
; PickFile: show the Open or Save dialog.
;   kind = PICK_OPEN_ANY or PICK_SECRET: Open, all files
;   kind = PICK_OPEN_BMP:                Open, *.bmp first
;   kind = PICK_SAVE_BMP:                Save, *.bmp, default extension
;                                        "bmp", asks before overwriting
; The console window is the owner, so the dialog comes to the front.
; Receives: pBuf (PATH_SIZE bytes, gets the path), pTitle, kind
; Returns:  EAX = 1 if a file was chosen, 0 if cancelled
; ------------------------------------------------------------
PickFile PROC USES ebx ecx edx edi, pBuf:PTR BYTE, pTitle:PTR BYTE, kind:DWORD
    LOCAL ofn:OPENFILENAME
    INVOKE WipeBytes, ADDR ofn, SIZEOF OPENFILENAME   ; all fields 0
    mov  ofn.lStructSize, SIZEOF OPENFILENAME
    INVOKE GetConsoleWindow
    mov  ofn.hwndOwner, eax
    mov  edi, pBuf
    mov  BYTE PTR [edi], 0              ; no file name to start with
    mov  ofn.lpstrFile, edi
    mov  ofn.nMaxFile, PATH_SIZE
    mov  eax, pTitle
    mov  ofn.lpstrTitle, eax
    mov  ofn.lpstrFilter, OFFSET allFilter
    cmp  kind, PICK_OPEN_ANY
    je   FilterDone
    cmp  kind, PICK_SECRET
    je   FilterDone
    mov  ofn.lpstrFilter, OFFSET bmpFilter  ; the BMP kinds
FilterDone:
    mov  ofn.nFilterIndex, 1            ; the first filter is selected

    INVOKE GetCurrentDirectory, PATH_SIZE, ADDR savedDir
    cmp  kind, PICK_SAVE_BMP
    je   SaveDialog
    mov  ofn.Flags, OFN_FILEMUSTEXIST OR OFN_PATHMUSTEXIST OR OFN_HIDEREADONLY OR OFN_NOCHANGEDIR
    INVOKE GetOpenFileName, ADDR ofn    ; waits until OK or Cancel
    jmp  DialogDone
SaveDialog:
    mov  ofn.lpstrDefExt, OFFSET bmpExt
    mov  ofn.Flags, OFN_OVERWRITEPROMPT OR OFN_PATHMUSTEXIST OR OFN_HIDEREADONLY OR OFN_NOCHANGEDIR
    INVOKE GetSaveFileName, ADDR ofn
DialogDone:
    mov  ebx, eax                       ; EBX = 0 if cancelled (SetCurrentDirectory changes EAX)
    INVOKE SetCurrentDirectory, ADDR savedDir   ; back to our folder
    mov  eax, 0
    cmp  ebx, 0
    je   Done                           ; cancelled
    mov  eax, 1
Done:
    ret
PickFile ENDP

; ------------------------------------------------------------
; PickFolder: show the folder dialog (SHBrowseForFolder).
; It returns an "item ID list" (PIDL), not a path:
; SHGetPathFromIDList turns it into a path, and CoTaskMemFree
; gives its memory back. A non-folder choice (for example
; "This PC") has no path and counts as cancelled.
; CoInitialize must have been called once before (main.asm).
; Receives: pBuf (PATH_SIZE bytes, gets the folder), pTitle
; Returns:  EAX = 1 if a folder was chosen, 0 if cancelled
; ------------------------------------------------------------
PickFolder PROC USES ebx ecx edx esi, pBuf:PTR BYTE, pTitle:PTR BYTE
    LOCAL bi:BROWSEINFO, displayName[PATH_SIZE]:BYTE
    INVOKE WipeBytes, ADDR bi, SIZEOF BROWSEINFO
    INVOKE GetConsoleWindow
    mov  bi.hwndOwner, eax
    lea  eax, displayName
    mov  bi.pszDisplayName, eax
    mov  eax, pTitle
    mov  bi.lpszTitle, eax
    mov  bi.ulFlags, BIF_RETURNONLYFSDIRS OR BIF_NEWDIALOGSTYLE

    INVOKE GetCurrentDirectory, PATH_SIZE, ADDR savedDir
    mov  esi, 0                         ; ESI = result, 0 = cancelled
    INVOKE SHBrowseForFolder, ADDR bi   ; EAX = PIDL, or 0 if cancelled
    cmp  eax, 0
    je   Finished
    mov  ebx, eax                       ; EBX = PIDL
    INVOKE SHGetPathFromIDList, ebx, pBuf   ; EAX = 1 if it is a real folder
    mov  esi, eax
    INVOKE CoTaskMemFree, ebx           ; free the PIDL
Finished:
    INVOKE SetCurrentDirectory, ADDR savedDir
    mov  eax, 0
    cmp  esi, 0
    je   Done
    mov  eax, 1
Done:
    ret
PickFolder ENDP

; ------------------------------------------------------------
; WriteMessage: let the user type a secret message in Notepad.
;   1. temp file name = GetTempPath + "GhostVault_message_" +
;      8 hex digits (GetTickCount) + ".txt", created empty with
;      CREATE_NEW (fails if the name exists: then try the next number)
;   2. start Notepad with ShellExecute. The parameter is OUR temp
;      path in double quotes (it may contain spaces).
;   3. print the instructions and wait for Enter. We do NOT wait for
;      the Notepad process: Windows 11 Notepad hands the file to an
;      open Notepad window and the started process ends at once.
;   4. read the file back: an empty file (not saved?) is refused.
; On any error the temp file is deleted here. On success the caller
; uses it as the secret and must delete it afterwards.
; Receives: pPathOut (PATH_SIZE bytes, gets the temp file path)
; Returns:  EAX = ERR_OK, ERR_INPUT (empty message) or ERR_FILE
; ------------------------------------------------------------
WriteMessage PROC USES ebx ecx edx esi edi, pPathOut:PTR BYTE
    LOCAL folderLen:DWORD, tick:DWORD, tries:DWORD
    LOCAL pData:DWORD, dataLen:DWORD, result:DWORD

    ; ---- 1. the temp file ----
    INVOKE GetTempPath, PATH_SIZE - TEMP_ROOM, pPathOut  ; EAX = length, ends with "\"
    cmp  eax, 0
    je   NoFile                         ; failed
    cmp  eax, PATH_SIZE - TEMP_ROOM
    jae  NoFile                         ; did not fit
    mov  folderLen, eax
    INVOKE GetTickCount
    mov  tick, eax                      ; a different number every time
    mov  tries, 10
MakeName:
    mov  edi, pPathOut
    add  edi, folderLen                 ; EDI = just after the temp folder
    INVOKE Str_copy, ADDR msgPrefix, edi
    add  edi, SIZEOF msgPrefix - 1      ; after the prefix
    mov  eax, tick
    mov  ecx, 8                         ; 8 hex digits
HexLoop:
    rol  eax, 4                         ; top 4 bits to the bottom
    mov  ebx, eax
    and  ebx, 0Fh
    mov  bl, hexChars[ebx]
    mov  [edi], bl
    inc  edi
    loop HexLoop
    INVOKE Str_copy, ADDR txtExt, edi   ; ".txt" and the zero byte
    INVOKE CreateFile, pPathOut, GENERIC_WRITE, 0, NULL, CREATE_NEW, FILE_ATTRIBUTE_NORMAL, 0
    cmp  eax, INVALID_HANDLE_VALUE
    jne  Created
    inc  tick                           ; name in use: try the next number
    dec  tries
    jnz  MakeName
    jmp  NoFile
Created:
    INVOKE CloseHandle, eax             ; an empty file now exists

    ; ---- 2. Notepad ----
    mov  paramBuf[0], '"'
    INVOKE Str_copy, pPathOut, ADDR paramBuf + 1
    INVOKE Str_length, ADDR paramBuf
    mov  paramBuf[eax], '"'             ; closing quote
    mov  paramBuf[eax + 1], 0
    INVOKE GetConsoleWindow
    INVOKE ShellExecute, eax, ADDR openVerb, ADDR notepadExe, ADDR paramBuf, NULL, SW_SHOWNORMAL
    cmp  eax, 32
    jbe  NoNotepad                      ; 32 or less = error

    ; ---- 3. wait for the user, not for the process ----
    PRINTLN "Write your message, save it (Ctrl+S), close Notepad, then press Enter here."
    mov  edx, OFFSET enterBuf
    mov  ecx, SIZEOF enterBuf - 1
    call ReadString

    ; ---- 4. was something saved? ----
    INVOKE LoadFile, pPathOut, ADDR pData, ADDR dataLen
    cmp  eax, ERR_OK
    jne  DeleteIt                       ; ERR_FILE
    mov  ebx, dataLen
    INVOKE WipeBytes, pData, dataLen    ; the message in plain text
    INVOKE FreeBuf, pData
    cmp  ebx, 0
    je   EmptyMessage
    PRINTLN "    Message saved, it will be hidden as message.txt"
    mov  eax, ERR_OK
    ret

EmptyMessage:
    PRINTLN "The message is empty (was it saved with Ctrl+S?). Nothing was hidden."
    mov  eax, ERR_INPUT
    jmp  DeleteIt
NoNotepad:
    PRINTLN "Could not start Notepad."
    mov  eax, ERR_FILE
DeleteIt:
    mov  result, eax
    INVOKE DeleteFile, pPathOut         ; never leave the temp file behind
    mov  eax, result
    ret
NoFile:
    mov  eax, ERR_FILE
    ret
WriteMessage ENDP

; ------------------------------------------------------------
; IsSafeExtension: may this file be opened automatically?
;   1. take the name part of the path (FileNamePart), so a dot in a
;      folder name does not count
;   2. the extension is the text after the LAST dot:
;      "a.txt.exe" -> "exe"; no dot or nothing after it -> unsafe
;   3. copy it in lower case (only A..Z change: OR 20h), at most
;      4 letters; a longer extension is not on the list
;   4. compare it with every row of safeExts. Row address in EBX,
;      letter number in ESI: [ebx + esi] (base-index addressing)
; Receives: pPath
; Returns:  EAX = 1 if the extension is on the safe list, else 0
; ------------------------------------------------------------
IsSafeExtension PROC USES ebx ecx edx esi edi, pPath:PTR BYTE
    LOCAL ext[SAFE_ROW]:BYTE
    ; ---- 1 and 2: find the last dot in the name ----
    INVOKE FileNamePart, pPath          ; EAX = the name
    mov  esi, eax
    mov  edx, 0                         ; EDX = last dot seen (0 = none)
FindDot:
    mov  al, [esi]
    cmp  al, 0
    je   DotDone
    cmp  al, '.'
    jne  NextChar
    mov  edx, esi                       ; remember this dot
NextChar:
    inc  esi
    jmp  FindDot
DotDone:
    cmp  edx, 0
    je   NotSafe                        ; no extension at all
    inc  edx                            ; EDX = first letter after the dot

    ; ---- 3: lower-case copy into ext ----
    mov  ecx, 0                         ; ECX = letters copied
CopyLoop:
    mov  al, [edx + ecx]
    cmp  al, 0
    je   CopyDone
    cmp  ecx, SAFE_ROW - 1
    jae  NotSafe                        ; more than 4 letters
    cmp  al, 'A'
    jb   StoreIt
    cmp  al, 'Z'
    ja   StoreIt
    or   al, 20h                        ; 'A'..'Z' -> 'a'..'z'
StoreIt:
    mov  ext[ecx], al
    inc  ecx
    jmp  CopyLoop
CopyDone:
    cmp  ecx, 0
    je   NotSafe                        ; "name." : empty extension
    mov  ext[ecx], 0

    ; ---- 4: compare with each row of the table ----
    mov  ebx, OFFSET safeExts           ; EBX = start of row 0
    mov  edi, SAFE_COUNT                ; EDI = rows left
RowLoop:
    mov  esi, 0                         ; ESI = letter number (column)
ColumnLoop:
    mov  al, [ebx + esi]                ; letter of the table row
    cmp  al, ext[esi]                   ; letter of our extension
    jne  NextRow                        ; different word
    cmp  al, 0
    je   Safe                           ; both ended together: same word
    inc  esi
    jmp  ColumnLoop
NextRow:
    add  ebx, SAFE_ROW                  ; next row
    dec  edi
    jnz  RowLoop
NotSafe:
    mov  eax, 0
    ret
Safe:
    mov  eax, 1
    ret
IsSafeExtension ENDP

; ------------------------------------------------------------
; OpenWithViewer: open a file with the program Windows uses for
; its type (ShellExecute with the verb "open"), e.g. Photos for a
; BMP. The path is passed as the FILE argument, never put into a
; command line, so a strange name cannot add extra commands.
; The caller checks IsSafeExtension first.
; Receives: pPath
; Returns:  EAX = ERR_OK, or ERR_FILE if Windows could not open it
; ------------------------------------------------------------
OpenWithViewer PROC USES ecx edx, pPath:PTR BYTE
    INVOKE GetConsoleWindow
    INVOKE ShellExecute, eax, ADDR openVerb, pPath, NULL, NULL, SW_SHOWNORMAL
    cmp  eax, 32
    jbe  Failed                         ; 32 or less = error
    mov  eax, ERR_OK
    ret
Failed:
    mov  eax, ERR_FILE
    ret
OpenWithViewer ENDP

END
