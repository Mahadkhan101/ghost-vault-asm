; ============================================================
; Ghost-Vault - hide an encrypted file inside a BMP picture
; Course:     COAL Lab CEL324, Bahria University Islamabad
; Team:       Mahad (01-134251-059) and Huzaifa (01-134251-025)
; GitHub:     https://github.com/Mahadkhan101/ghost-vault-asm
; ============================================================
;
; main.asm - Ghost-Vault main program
; Shows the menu, reads a checked choice and uses a jump table
; to call the procedure for that choice.
; This is the ONLY file with "END main".
;
; Command line options (no key press needed, for testing):
;   GhostVault.exe /selftest   run all self-tests, exit code 0 = all pass, 1 = a test failed
;   GhostVault.exe /copy <source> <dest>
;                              copy a file with LoadFile + SaveFile (S1.3 test),
;                              exit code 0 = OK, otherwise the error code
;   GhostVault.exe /info <bmp> same as menu choice 3 (picture info),
;                              exit code 0 = OK, otherwise the error code
;   GhostVault.exe /compare <bmp1> <bmp2>
;                              same as menu choice 4 (changed bytes, MSE, PSNR),
;                              exit code 0 = OK, otherwise the error code
;   GhostVault.exe /hide <secret> <cover> <out> <password> [label]
;                              with a label, the picture is also added to
;                              vault.cat (like menu choice 1)
;   GhostVault.exe /extract <stego> <outFolder> <password>
;                              same as menu choices 1 and 2. FOR TESTING ONLY:
;                              a password on the command line can be seen by
;                              other programs, so the menu is the real way.
; ============================================================

INCLUDE ghost.inc

; Procedures used only inside main.asm (written further down)
CopyOneFile PROTO, pSrc:PTR BYTE, pDst:PTR BYTE
ReadPath    PROTO, pBuf:PTR BYTE
AskPath     PROTO, pLabel:PTR BYTE, pBuf:PTR BYTE, kind:DWORD
OpenIfSafe  PROTO, pPath:PTR BYTE
AskShowPictures PROTO
ShowResult  PROTO, errCode:DWORD
CatalogHide PROTO

EXTERN progressOn:DWORD     ; PUBLIC in report.asm: 1 = progress bar and ESC (S8.1)

INPUT_SIZE = 64             ; max characters read for one menu choice
MENU_MAX   = 7              ; highest menu choice

.data
titleMsg  BYTE "===== Ghost-Vault =====",0
menuText  BYTE "1. Hide a file in a picture",0Dh,0Ah
          BYTE "2. Extract a file from a picture",0Dh,0Ah
          BYTE "3. Picture info",0Dh,0Ah
          BYTE "4. Compare two pictures",0Dh,0Ah
          BYTE "5. Catalog",0Dh,0Ah
          BYTE "6. Self-tests",0Dh,0Ah
          BYTE "7. Help",0Dh,0Ah
          BYTE "0. Exit",0Dh,0Ah,0
promptMsg BYTE "Your choice: ",0
badMsg    BYTE "Please enter a number from 0 to 7.",0
byeMsg    BYTE "Goodbye.",0

; Path prompts: AskPath prints the label, then the browse hint.
; The label is also the title of the dialog.
secretPrompt BYTE "Secret file",0
coverPrompt  BYTE "Cover BMP picture",0
outPrompt    BYTE "Output BMP picture (a new file)",0
stegoPrompt  BYTE "BMP picture with hidden data",0
folderPrompt BYTE "Output folder (type . for the current folder)",0
passPrompt   BYTE "Password: ",0
againPrompt  BYTE "Password again: ",0
noMatchMsg   BYTE "The passwords do not match.",0
emptyPassMsg BYTE "The password must not be empty.",0
doneMsg      BYTE "Done.",0
pathPrompt  BYTE "BMP picture",0
firstPrompt  BYTE "First BMP picture (original)",0
secondPrompt BYTE "Second BMP picture (with hidden data)",0
; Catalog (S7.3)
catFileName  BYTE "vault.cat",0          ; in the current folder
hideLen      DWORD 0                     ; from HideFile: payload size
hideCrc      DWORD 0                     ; from HideFile: CRC32 of the file bytes
labelBuf     BYTE INPUT_SIZE+1 DUP(0)    ; label typed after a hide
labelDefault BYTE PATH_SIZE DUP(0)       ; the secret's name, cut to 31 characters
labelPrompt1 BYTE "Label for the catalog (Enter = ",0
labelPrompt2 BYTE "): ",0
labelRuleMsg BYTE "A label has 1 to 31 characters.",0
labelUsedMsg BYTE "That label is already in the catalog. Please choose another.",0
addedMsg     BYTE "Added to the catalog as: ",0
notAddedMsg  BYTE "The picture was saved, but it was not added to the catalog.",0
helpMsg     BYTE "Help: not built yet",0
; Notepad message (menu 1)
messageName  BYTE "message.txt",0        ; name stored for a Notepad message
secretName   DWORD 0                     ; address of the name stored with the secret
messageMade  DWORD 0                     ; 1 = pathBuf is our temp file: delete it at the end

inputBuf  BYTE INPUT_SIZE+1 DUP(0)    ; text typed by the user (+1 for the zero byte)

; Command line
argBuf      BYTE PATH_SIZE DUP(0)     ; one word from the command line
cmdPos      DWORD 0                   ; where the rest of the command line starts
selfTestOpt BYTE "/selftest",0
copyOpt     BYTE "/copy",0
infoOpt     BYTE "/info",0
compareOpt  BYTE "/compare",0
hideOpt     BYTE "/hide",0
extractOpt  BYTE "/extract",0
srcPath     BYTE PATH_SIZE DUP(0)     ; /copy source file
dstPath     BYTE PATH_SIZE DUP(0)     ; /copy destination file
pathBuf     BYTE PATH_SIZE DUP(0)     ; a path typed in the menu
pathBuf2    BYTE PATH_SIZE DUP(0)     ; a second path typed in the menu
pathBuf3    BYTE PATH_SIZE DUP(0)     ; a third path typed in the menu
passBuf     BYTE PASS_MAX DUP(0)      ; password (wiped after use)
passBuf2    BYTE PASS_MAX DUP(0)      ; password typed again (wiped after use)
passLen     DWORD 0
passLen2    DWORD 0
usageMsg    BYTE "Usage: GhostVault.exe                      (menu)",0Dh,0Ah
            BYTE "       GhostVault.exe /selftest            (run all self-tests)",0Dh,0Ah
            BYTE "       GhostVault.exe /copy <source> <dest> (copy a file)",0Dh,0Ah
            BYTE "       GhostVault.exe /info <bmp>          (picture info)",0Dh,0Ah
            BYTE "       GhostVault.exe /compare <bmp1> <bmp2> (compare pictures)",0Dh,0Ah
            BYTE "       GhostVault.exe /hide <secret> <cover> <out> <password> [label]  (testing only)",0Dh,0Ah
            BYTE "       GhostVault.exe /extract <stego> <outFolder> <password>  (testing only)",0Dh,0Ah
            BYTE "Put a path in double quotes if it has spaces.",0Dh,0Ah,0

; Messages for /copy
copiedMsg1  BYTE "Copied ",0
copiedMsg2  BYTE " bytes.",0
copyFailMsg BYTE "Copy failed.",0

; Jump table: the address of the procedure for choices 1 to 7.
; Entry 0 is choice 1, entry 1 is choice 2, ... (each entry is 4 bytes)
menuTable DWORD DoHide, DoExtract, DoInfo, DoCompare, DoCatalog, DoSelfTest, DoHelp

.code
; ------------------------------------------------------------
; main: first check the command line for an option.
; With no option, show the menu again and again until the user picks 0.
; ------------------------------------------------------------
main PROC
    INVOKE InitRandom                           ; seed the random numbers once
    INVOKE GetCommandLine                       ; EAX = whole command line
    INVOKE NextArg, eax, ADDR argBuf, PATH_SIZE ; skip the program name
    cmp  eax, 0
    je   StartMenu
    INVOKE NextArg, eax, ADDR argBuf, PATH_SIZE ; first option, if any
    cmp  eax, 0
    je   StartMenu                              ; no option: normal menu
    mov  cmdPos, eax                            ; remember where we are

    INVOKE Str_compare, ADDR argBuf, ADDR selfTestOpt
    je   SelfTestMode
    INVOKE Str_compare, ADDR argBuf, ADDR copyOpt
    je   CopyMode
    INVOKE Str_compare, ADDR argBuf, ADDR infoOpt
    je   InfoMode
    INVOKE Str_compare, ADDR argBuf, ADDR compareOpt
    je   CompareMode
    INVOKE Str_compare, ADDR argBuf, ADDR hideOpt
    je   HideMode
    INVOKE Str_compare, ADDR argBuf, ADDR extractOpt
    je   ExtractMode
ShowUsage:                                      ; unknown option or missing path
    INVOKE PrintText, ADDR usageMsg
    INVOKE ExitProcess, 1

CopyMode:
    INVOKE NextArg, cmdPos, ADDR srcPath, PATH_SIZE
    cmp  eax, 0
    je   ShowUsage                              ; no source given
    INVOKE NextArg, eax, ADDR dstPath, PATH_SIZE
    cmp  eax, 0
    je   ShowUsage                              ; no destination given
    INVOKE CopyOneFile, ADDR srcPath, ADDR dstPath
    INVOKE ExitProcess, eax                     ; exit code = error code (0 = OK)

InfoMode:
    INVOKE NextArg, cmdPos, ADDR srcPath, PATH_SIZE
    cmp  eax, 0
    je   ShowUsage                              ; no file given
    INVOKE ShowBmpInfo, ADDR srcPath            ; EAX = error code
    mov  ebx, eax
    cmp  ebx, ERR_OK
    je   InfoExit
    INVOKE ShowError, ebx                       ; "Error N: message"
InfoExit:
    INVOKE ExitProcess, ebx                     ; exit code = error code (0 = OK)

CompareMode:
    INVOKE NextArg, cmdPos, ADDR srcPath, PATH_SIZE
    cmp  eax, 0
    je   ShowUsage                              ; no first file
    INVOKE NextArg, eax, ADDR dstPath, PATH_SIZE
    cmp  eax, 0
    je   ShowUsage                              ; no second file
    INVOKE ShowCompare, ADDR srcPath, ADDR dstPath
    mov  ebx, eax
    cmp  ebx, ERR_OK
    je   CompareExit
    INVOKE ShowError, ebx
CompareExit:
    INVOKE ExitProcess, ebx

HideMode:                                       ; /hide secret cover out password
    INVOKE NextArg, cmdPos, ADDR srcPath, PATH_SIZE
    cmp  eax, 0
    je   ShowUsage
    INVOKE NextArg, eax, ADDR dstPath, PATH_SIZE
    cmp  eax, 0
    je   ShowUsage
    INVOKE NextArg, eax, ADDR pathBuf, PATH_SIZE
    cmp  eax, 0
    je   ShowUsage
    INVOKE NextArg, eax, ADDR passBuf, PASS_MAX
    cmp  eax, 0
    je   ShowUsage
    mov  esi, eax                               ; ESI = rest of the line (label?)
    INVOKE HideFile, ADDR srcPath, ADDR dstPath, ADDR pathBuf, ADDR passBuf, ADDR hideLen, ADDR hideCrc
    mov  ebx, eax
    INVOKE WipeBytes, ADDR passBuf, PASS_MAX
    INVOKE ShowResult, ebx
    cmp  ebx, ERR_OK
    jne  HideExit                               ; nothing to add to the catalog
    INVOKE NextArg, esi, ADDR labelBuf, INPUT_SIZE
    cmp  eax, 0
    je   HideExit                               ; no label given
    INVOKE CatLoad, ADDR catFileName
    INVOKE CatRecordHide, ADDR labelBuf, ADDR pathBuf, hideLen, hideCrc, ADDR catFileName
    mov  ebx, eax                               ; exit code = catalog result
    INVOKE ShowResult, ebx
HideExit:
    INVOKE ExitProcess, ebx                     ; exit code = error code (0 = OK)

ExtractMode:                                    ; /extract stego folder password
    INVOKE NextArg, cmdPos, ADDR srcPath, PATH_SIZE
    cmp  eax, 0
    je   ShowUsage
    INVOKE NextArg, eax, ADDR dstPath, PATH_SIZE
    cmp  eax, 0
    je   ShowUsage
    INVOKE NextArg, eax, ADDR passBuf, PASS_MAX
    cmp  eax, 0
    je   ShowUsage
    INVOKE ExtractFile, ADDR srcPath, ADDR dstPath, ADDR passBuf
    mov  ebx, eax
    INVOKE WipeBytes, ADDR passBuf, PASS_MAX
    INVOKE ShowResult, ebx
    INVOKE ExitProcess, ebx

SelfTestMode:
    INVOKE RunAllTests                          ; EAX = number of failed tests
    cmp  eax, 0
    jne  TestsFailed
    INVOKE ExitProcess, 0                       ; exit code 0 = all passed
TestsFailed:
    INVOKE ExitProcess, 1                       ; exit code 1 = a test failed

StartMenu:                                      ; S7.2: load vault.cat once
    INVOKE CoInitialize, NULL                   ; COM for the folder dialog (menu only)
    INVOKE CatLoad, ADDR catFileName            ; missing file = empty catalog
    cmp  eax, ERR_OK
    je   MenuLoop
    INVOKE ShowError, eax                       ; damaged or unreadable: start empty

MenuLoop:
    call Crlf
    mov  edx, OFFSET titleMsg
    call WriteString
    call Crlf
    mov  edx, OFFSET menuText
    call WriteString

    call ReadMenuChoice         ; EAX = valid choice 0..7
    cmp  eax, 0
    je   ExitProgram            ; 0 = exit

    dec  eax                    ; choice 1..7 -> table index 0..6
    call menuTable[eax*4]       ; call the procedure stored in the table
    jmp  MenuLoop

ExitProgram:
    mov  edx, OFFSET byeMsg
    call WriteString
    call Crlf
    exit                        ; Irvine32 macro: ends the program
main ENDP

; ------------------------------------------------------------
; CopyOneFile: copy a file using LoadFile and SaveFile, then
; print the result. Used by "/copy" to test S1.3.
; Receives: pSrc, pDst = file names
; Returns:  EAX = ERR_OK or the error code
; ------------------------------------------------------------
CopyOneFile PROC USES ebx, pSrc:PTR BYTE, pDst:PTR BYTE
    LOCAL pData:DWORD, dataSize:DWORD
    INVOKE LoadFile, pSrc, ADDR pData, ADDR dataSize
    cmp  eax, ERR_OK
    jne  CopyFailed
    INVOKE SaveFile, pDst, pData, dataSize
    mov  ebx, eax                       ; keep the result while we free
    INVOKE FreeBuf, pData
    mov  eax, ebx
    cmp  eax, ERR_OK
    jne  CopyFailed

    INVOKE PrintText, ADDR copiedMsg1   ; "Copied N bytes."
    INVOKE PrintDec32, dataSize
    INVOKE PrintText, ADDR copiedMsg2
    INVOKE PrintCrlf
    mov  eax, ERR_OK
    ret

CopyFailed:
    mov  ebx, eax                       ; keep the error code
    INVOKE PrintText, ADDR copyFailMsg  ; "Copy failed."
    INVOKE PrintCrlf
    INVOKE ShowError, ebx               ; "Error N: message"
    mov  eax, ebx                       ; return the error code
    ret
CopyOneFile ENDP

; ------------------------------------------------------------
; ReadMenuChoice: ask until the user types exactly one
; character from '0' to '7'.
; Returns: EAX = the choice as a number 0..7
; ------------------------------------------------------------
ReadMenuChoice PROC USES ecx edx
AskAgain:
    mov  edx, OFFSET promptMsg
    call WriteString
    mov  edx, OFFSET inputBuf   ; ReadString: EDX = buffer
    mov  ecx, INPUT_SIZE        ;             ECX = max characters
    call ReadString             ; EAX = number of characters typed

    INVOKE ParseChoice, ADDR inputBuf, eax, MENU_MAX
    cmp  eax, -1
    je   BadInput               ; not one digit from 0 to 7
    ret                         ; EAX = valid choice 0..7

BadInput:
    INVOKE ShowError, ERR_INPUT ; "Error 11: Invalid input"
    mov  edx, OFFSET badMsg     ; "Please enter a number from 0 to 7."
    call WriteString
    call Crlf
    jmp  AskAgain
ReadMenuChoice ENDP

; ------------------------------------------------------------
; ReadPath: read one file path typed by the user into pBuf
; (PATH_SIZE bytes). If the user pasted it with double quotes
; ("Copy as path" in Explorer does that), the quotes are removed.
; Receives: pBuf
; Returns:  nothing, all registers kept
; ------------------------------------------------------------
ReadPath PROC USES eax ecx edx esi, pBuf:PTR BYTE
    mov  edx, pBuf                      ; ReadString: EDX = buffer
    mov  ecx, PATH_SIZE - 1             ;             ECX = max characters
    call ReadString
    mov  esi, pBuf
    cmp  BYTE PTR [esi], '"'
    jne  Done                           ; no quotes: keep the text as it is
    ; NextArg copies the text between the quotes into argBuf ...
    INVOKE NextArg, pBuf, ADDR argBuf, PATH_SIZE
    ; ... and we copy it back into pBuf
    INVOKE Str_copy, ADDR argBuf, pBuf
Done:
    ret
ReadPath ENDP

; ------------------------------------------------------------
; AskPath: ask for one path. The user can type or paste a path
; (the old way), or press Enter alone to choose it in a Windows
; dialog:
;   kind = PICK_OPEN_ANY / PICK_SECRET: Open dialog, all files
;   kind = PICK_OPEN_BMP:               Open dialog, *.bmp
;   kind = PICK_SAVE_BMP:               Save dialog, *.bmp
;   kind = PICK_FOLDER:                 folder dialog
; If the dialog is cancelled, we go back to the menu.
; With kind = PICK_SECRET, typing N alone means "write a message
; in Notepad" (EAX = 2, pBuf is not used).
; Receives: pLabel (e.g. "Cover BMP picture", also the dialog title),
;           pBuf (PATH_SIZE bytes, gets the path), kind
; Returns:  EAX = 1 if pBuf holds a path, 0 if cancelled, 2 = N
; ------------------------------------------------------------
AskPath PROC USES esi, pLabel:PTR BYTE, pBuf:PTR BYTE, kind:DWORD
    INVOKE PrintText, pLabel
    cmp  kind, PICK_SECRET
    jne  NormalHint
    PRINT " - Press Enter to browse, N to write a message in Notepad, or type/paste a path: "
    jmp  HintDone
NormalHint:
    PRINT " - Press Enter to browse, or type/paste a path: "
HintDone:
    INVOKE ReadPath, pBuf
    mov  esi, pBuf
    cmp  kind, PICK_SECRET
    jne  NotNotepad
    mov  al, [esi]                      ; exactly "N" or "n"?
    or   al, 20h                        ; 'N' -> 'n'
    cmp  al, 'n'
    jne  NotNotepad
    cmp  BYTE PTR [esi + 1], 0
    jne  NotNotepad
    mov  eax, 2                         ; 2 = write a message in Notepad
    ret
NotNotepad:
    cmp  BYTE PTR [esi], 0
    jne  GotPath                        ; something was typed: use it

    cmp  kind, PICK_FOLDER              ; Enter alone: open a dialog
    je   FolderDialog
    INVOKE PickFile, pBuf, pLabel, kind
    jmp  Picked
FolderDialog:
    INVOKE PickFolder, pBuf, pLabel
Picked:
    cmp  eax, 0
    je   Cancelled
    PRINT "    Chosen: "                ; show what the dialog gave us
    INVOKE PrintText, pBuf
    INVOKE PrintCrlf
GotPath:
    mov  eax, 1
    ret
Cancelled:
    PRINTLN "Nothing was chosen. Back to the menu."
    mov  eax, 0
    ret
AskPath ENDP

; ------------------------------------------------------------
; Menu procedures for choices 1 to 7.
; For now each one only prints "not built yet".
; Later steps replace the body of their own procedure.
; ------------------------------------------------------------
; ------------------------------------------------------------
; ShowResult: print "Done." for ERR_OK, else "Error N: message".
; ------------------------------------------------------------
ShowResult PROC, errCode:DWORD
    cmp  errCode, ERR_OK
    jne  ShowIt
    INVOKE PrintText, ADDR doneMsg
    INVOKE PrintCrlf
    ret
ShowIt:
    INVOKE ShowError, errCode
    ret
ShowResult ENDP

; ------------------------------------------------------------
; DoHide (menu choice 1, S5.2): ask for the secret file, the cover
; picture, the output picture and the password (twice), then hide.
; Every path can be typed or chosen in a dialog (AskPath). At the
; secret prompt, N writes a message in Notepad instead: it is
; hidden under the name message.txt, and its temp file is deleted
; at the end whatever happens.
; The password buffers are wiped at the end.
; S8.1: progressOn = 1 during HideFile: progress bar, ESC = cancel
; (error 9), and the time taken.
; S7.3: after a successful hide, CatalogHide adds a catalog entry.
; ------------------------------------------------------------
DoHide PROC USES eax ebx edx
    mov  messageMade, 0
    INVOKE AskPath, ADDR secretPrompt, ADDR pathBuf, PICK_SECRET
    cmp  eax, 0
    je   Done                           ; dialog cancelled: back to the menu
    cmp  eax, 2
    jne  SecretIsFile                   ; 2 = the user typed N
    INVOKE WriteMessage, ADDR pathBuf   ; temp file + Notepad, pathBuf = temp path
    cmp  eax, ERR_OK
    je   MessageOk
    INVOKE ShowError, eax               ; empty or failed (temp file already deleted)
    jmp  Done
MessageOk:
    mov  messageMade, 1                 ; from now on, Done deletes the temp file
    mov  secretName, OFFSET messageName ; stored as "message.txt"
    jmp  AskCover
SecretIsFile:
    INVOKE FileNamePart, ADDR pathBuf   ; stored name = the file's own name
    mov  secretName, eax
AskCover:
    INVOKE AskPath, ADDR coverPrompt, ADDR pathBuf2, PICK_OPEN_BMP
    cmp  eax, 0
    je   Done
    INVOKE AskPath, ADDR outPrompt, ADDR pathBuf3, PICK_SAVE_BMP
    cmp  eax, 0
    je   Done

    mov  edx, OFFSET passPrompt
    call WriteString
    INVOKE ReadPassword, ADDR passBuf, PASS_MAX, ADDR passLen
    mov  edx, OFFSET againPrompt
    call WriteString
    INVOKE ReadPassword, ADDR passBuf2, PASS_MAX, ADDR passLen2

    cmp  passLen, 0
    je   EmptyPass
    INVOKE Str_compare, ADDR passBuf, ADDR passBuf2
    jne  NoMatch                        ; the two passwords differ

    mov  progressOn, 1                  ; S8.1: bar, ESC and time (menu only)
    INVOKE HideFileNamed, ADDR pathBuf, secretName, ADDR pathBuf2, ADDR pathBuf3, ADDR passBuf,
           ADDR hideLen, ADDR hideCrc
    mov  progressOn, 0
    mov  ebx, eax
    INVOKE WipeBytes, ADDR passBuf, PASS_MAX    ; not needed any more
    INVOKE WipeBytes, ADDR passBuf2, PASS_MAX
    INVOKE ShowResult, ebx
    cmp  ebx, ERR_OK
    jne  Done
    INVOKE CatalogHide                  ; S7.3: ask for a label, add, save
    INVOKE AskShowPictures              ; open the cover and the new picture?
    jmp  Done
EmptyPass:
    mov  edx, OFFSET emptyPassMsg
    jmp  PassError
NoMatch:
    mov  edx, OFFSET noMatchMsg
PassError:
    call WriteString
    call Crlf
    INVOKE ShowError, ERR_INPUT
Done:
    INVOKE WipeBytes, ADDR passBuf, PASS_MAX
    INVOKE WipeBytes, ADDR passBuf2, PASS_MAX
    cmp  messageMade, 1
    jne  NoTempFile
    INVOKE DeleteFile, ADDR pathBuf     ; the Notepad temp file, in every case
    mov  messageMade, 0
NoTempFile:
    ret
DoHide ENDP

; ------------------------------------------------------------
; AskShowPictures: after a successful hide, ask "Show both pictures
; now? (y/n)". With y, open the original cover (pathBuf2) and the new
; picture (pathBuf3) in the default picture viewer (OpenIfSafe).
; ------------------------------------------------------------
AskShowPictures PROC USES eax ecx edx
    PRINT "Show both pictures now? (y/n): "
    mov  edx, OFFSET inputBuf           ; ReadString: EDX = buffer
    mov  ecx, INPUT_SIZE                ;             ECX = max characters
    call ReadString                     ; EAX = characters typed
    cmp  eax, 1
    jne  Done                           ; only "y" or "Y" opens them
    mov  al, inputBuf[0]
    or   al, 20h                        ; 'Y' -> 'y'
    cmp  al, 'y'
    jne  Done
    INVOKE OpenIfSafe, ADDR pathBuf2    ; the original cover
    INVOKE OpenIfSafe, ADDR pathBuf3    ; the picture with the hidden file
Done:
    ret
AskShowPictures ENDP

; ------------------------------------------------------------
; OpenIfSafe: open a file with its default program, but only if its
; extension is on the safe list (IsSafeExtension: txt md png jpg
; jpeg bmp gif pdf csv). Any other type (exe, bat, cmd, ps1, vbs,
; js, lnk, scr, dll, msi, ...) is not opened: only its path is shown.
; Receives: pPath
; ------------------------------------------------------------
OpenIfSafe PROC USES eax, pPath:PTR BYTE
    INVOKE IsSafeExtension, pPath
    cmp  eax, 1
    jne  NotSafe
    INVOKE OpenWithViewer, pPath        ; ShellExecute "open", file argument only
    cmp  eax, ERR_OK
    jne  Failed
    PRINT "    Opened: "
    INVOKE PrintText, pPath
    INVOKE PrintCrlf
    ret
Failed:
    PRINT "    Could not open: "
    INVOKE PrintText, pPath
    INVOKE PrintCrlf
    ret
NotSafe:
    PRINTLN "    Not opened automatically: this file type is not on the safe list"
    PRINT "    (txt md png jpg jpeg bmp gif pdf csv). The file is here: "
    INVOKE PrintText, pPath
    INVOKE PrintCrlf
    ret
OpenIfSafe ENDP

; ------------------------------------------------------------
; CatalogHide (S7.3): called after a successful hide. Asks for a
; label (Enter = the stored name, e.g. secret.txt or message.txt, cut to 31
; characters), then adds an entry for the output picture (pathBuf3)
; with hideLen and hideCrc, and saves vault.cat.
; A too long or already used label is asked again.
; ------------------------------------------------------------
CatalogHide PROC USES eax ebx ecx edx esi edi
    INVOKE CatGetCount
    cmp  eax, CAT_MAX
    jb   HasRoom
    INVOKE ShowError, ERR_CATALOG_FULL
    jmp  NotAdded
HasRoom:
    ; default label = the secret's name, at most 31 characters:
    ; copy min(name length, 31) bytes. CMOVB copies EAX into ECX only
    ; when the compare said "below", so ECX = the smaller length.
    mov  esi, secretName                ; ESI = the stored name (no folders)
    INVOKE Str_length, esi              ; EAX = name length
    mov  ecx, LABEL_SIZE - 1            ; ECX = 31
    cmp  eax, ecx
    cmovb ecx, eax                      ; ECX = min(length, 31) (unsigned)
    mov  edi, OFFSET labelDefault
    cld
    rep  movsb                          ; copy that many characters
    mov  BYTE PTR [edi], 0              ; end of text

AskLabel:
    INVOKE PrintText, ADDR labelPrompt1 ; Label for the catalog (Enter = name):
    INVOKE PrintText, ADDR labelDefault
    INVOKE PrintText, ADDR labelPrompt2
    mov  edx, OFFSET labelBuf           ; ReadString: EDX = buffer
    mov  ecx, INPUT_SIZE                ;             ECX = max characters
    call ReadString                     ; EAX = characters typed
    cmp  eax, 0
    jne  CheckLength
    INVOKE Str_copy, ADDR labelDefault, ADDR labelBuf ; Enter = the default
    jmp  CheckUsed
CheckLength:
    cmp  eax, LABEL_SIZE - 1
    jbe  CheckUsed
    INVOKE ShowError, ERR_INPUT         ; more than 31 characters
    INVOKE PrintText, ADDR labelRuleMsg
    INVOKE PrintCrlf
    jmp  AskLabel
CheckUsed:
    INVOKE CatFindLabel, ADDR labelBuf
    cmp  eax, -1
    je   AddIt
    INVOKE PrintText, ADDR labelUsedMsg
    INVOKE PrintCrlf
    jmp  AskLabel
AddIt:
    INVOKE CatRecordHide, ADDR labelBuf, ADDR pathBuf3, hideLen, hideCrc, ADDR catFileName
    cmp  eax, ERR_OK
    jne  Failed
    INVOKE PrintText, ADDR addedMsg
    INVOKE PrintText, ADDR labelBuf
    INVOKE PrintCrlf
    ret
Failed:
    mov  ebx, eax                       ; ShowError changes EAX
    INVOKE ShowError, ebx
    cmp  ebx, ERR_WRITE
    jne  NotAdded
    ret                                 ; added in memory, only the file failed
NotAdded:
    INVOKE PrintText, ADDR notAddedMsg
    INVOKE PrintCrlf
    ret
CatalogHide ENDP

; ------------------------------------------------------------
; DoExtract (menu choice 2, S5.2): ask for the picture, the
; password and the output folder, then extract.
; S8.1: progress bar, ESC = cancel and time taken, as in DoHide.
; Afterwards the extracted file is opened automatically ONLY if its
; type is on the safe list (OpenIfSafe); otherwise only its path is
; printed, so a hidden .exe or .bat never runs by itself.
; ------------------------------------------------------------
DoExtract PROC USES eax ebx edx
    INVOKE AskPath, ADDR stegoPrompt, ADDR pathBuf, PICK_OPEN_BMP
    cmp  eax, 0
    je   Done                           ; dialog cancelled: back to the menu
    mov  edx, OFFSET passPrompt
    call WriteString
    INVOKE ReadPassword, ADDR passBuf, PASS_MAX, ADDR passLen
    INVOKE AskPath, ADDR folderPrompt, ADDR pathBuf2, PICK_FOLDER
    cmp  eax, 0
    je   Done
    mov  progressOn, 1                  ; S8.1: bar, ESC and time (menu only)
    INVOKE ExtractFileTo, ADDR pathBuf, ADDR pathBuf2, ADDR passBuf, ADDR pathBuf3
    mov  progressOn, 0
    mov  ebx, eax                       ; keep the result: ShowResult changes EAX
    INVOKE ShowResult, ebx
    cmp  ebx, ERR_OK
    jne  Done                           ; failed: open nothing
    INVOKE OpenIfSafe, ADDR pathBuf3    ; pathBuf3 = where the file was saved
Done:
    INVOKE WipeBytes, ADDR passBuf, PASS_MAX
    ret
DoExtract ENDP

; ------------------------------------------------------------
; DoInfo (menu choice 3, S2.1): ask for a BMP path and show
; width, height, bits, stride, carriers and capacity.
; ------------------------------------------------------------
DoInfo PROC USES eax edx
    INVOKE AskPath, ADDR pathPrompt, ADDR pathBuf, PICK_OPEN_BMP
    cmp  eax, 0
    je   Done                           ; dialog cancelled
    INVOKE ShowBmpInfo, ADDR pathBuf    ; EAX = error code
    cmp  eax, ERR_OK
    je   Done
    INVOKE ShowError, eax               ; "Error N: message"
Done:
    ret
DoInfo ENDP

; ------------------------------------------------------------
; DoCompare (menu choice 4, S4.2): ask for two BMP paths and show
; changed bytes, MSE and PSNR.
; ------------------------------------------------------------
DoCompare PROC USES eax edx
    INVOKE AskPath, ADDR firstPrompt, ADDR pathBuf, PICK_OPEN_BMP
    cmp  eax, 0
    je   Done                           ; dialog cancelled
    INVOKE AskPath, ADDR secondPrompt, ADDR pathBuf2, PICK_OPEN_BMP
    cmp  eax, 0
    je   Done
    INVOKE ShowCompare, ADDR pathBuf, ADDR pathBuf2 ; EAX = error code
    cmp  eax, ERR_OK
    je   Done
    INVOKE ShowError, eax
Done:
    ret
DoCompare ENDP

; ------------------------------------------------------------
; DoCatalog (menu choice 5, S7.3): the catalog sub-menu.
; ------------------------------------------------------------
DoCatalog PROC
    INVOKE CatMenu, ADDR catFileName
    ret
DoCatalog ENDP

DoSelfTest PROC USES eax
    INVOKE RunAllTests                  ; prints PASS/FAIL lines and a summary
    ret
DoSelfTest ENDP

DoHelp PROC USES edx
    mov  edx, OFFSET helpMsg
    call WriteString
    call Crlf
    ret
DoHelp ENDP

END main
