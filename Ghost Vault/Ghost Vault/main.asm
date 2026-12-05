INCLUDE Irvine32.inc
.data
msg BYTE "Ghost-Vault ready",0
.code
main PROC
    mov edx, OFFSET msg
    call WriteString
    call Crlf
    call WaitMsg
    exit
main ENDP
END main