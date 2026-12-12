; ============================================================
; main.asm - Ghost-Vault main program
; Shows the menu, reads a checked choice and uses a jump table
; to call the procedure for that choice.
; This is the ONLY file with "END main".
; ============================================================

INCLUDE ghost.inc

INPUT_SIZE = 64             ; max characters read for one menu choice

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
badMsg    BYTE "Invalid choice, enter 0 to 7.",0
byeMsg    BYTE "Goodbye.",0

hideMsg     BYTE "Hide: not built yet",0
extractMsg  BYTE "Extract: not built yet",0
infoMsg     BYTE "Picture info: not built yet",0
compareMsg  BYTE "Compare pictures: not built yet",0
catalogMsg  BYTE "Catalog: not built yet",0
selfTestMsg BYTE "Self-tests: not built yet",0
helpMsg     BYTE "Help: not built yet",0

inputBuf  BYTE INPUT_SIZE+1 DUP(0)    ; text typed by the user (+1 for the zero byte)

; Jump table: the address of the procedure for choices 1 to 7.
; Entry 0 is choice 1, entry 1 is choice 2, ... (each entry is 4 bytes)
menuTable DWORD DoHide, DoExtract, DoInfo, DoCompare, DoCatalog, DoSelfTest, DoHelp

.code
; ------------------------------------------------------------
; main: show the menu again and again until the user picks 0.
; ------------------------------------------------------------
main PROC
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
    cmp  eax, 1
    jne  BadInput               ; empty or more than one character

    movzx eax, inputBuf         ; EAX = the one character typed
    cmp  al, '0'
    jb   BadInput               ; below '0'
    cmp  al, '7'
    ja   BadInput               ; above '7'
    sub  eax, '0'               ; turn the character '0'..'7' into 0..7
    ret

BadInput:
    mov  edx, OFFSET badMsg
    call WriteString
    call Crlf
    jmp  AskAgain
ReadMenuChoice ENDP

; ------------------------------------------------------------
; Menu procedures for choices 1 to 7.
; For now each one only prints "not built yet".
; Later steps replace the body of their own procedure.
; ------------------------------------------------------------
DoHide PROC USES edx
    mov  edx, OFFSET hideMsg
    call WriteString
    call Crlf
    ret
DoHide ENDP

DoExtract PROC USES edx
    mov  edx, OFFSET extractMsg
    call WriteString
    call Crlf
    ret
DoExtract ENDP

DoInfo PROC USES edx
    mov  edx, OFFSET infoMsg
    call WriteString
    call Crlf
    ret
DoInfo ENDP

DoCompare PROC USES edx
    mov  edx, OFFSET compareMsg
    call WriteString
    call Crlf
    ret
DoCompare ENDP

DoCatalog PROC USES edx
    mov  edx, OFFSET catalogMsg
    call WriteString
    call Crlf
    ret
DoCatalog ENDP

DoSelfTest PROC USES edx
    mov  edx, OFFSET selfTestMsg
    call WriteString
    call Crlf
    ret
DoSelfTest ENDP

DoHelp PROC USES edx
    mov  edx, OFFSET helpMsg
    call WriteString
    call Crlf
    ret
DoHelp ENDP

END main
