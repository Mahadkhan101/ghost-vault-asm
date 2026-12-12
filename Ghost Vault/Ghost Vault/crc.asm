; ============================================================
; crc.asm - CRC32 checksum (the same one used by ZIP and PNG)
;   BuildCrcTable: fill a 256-entry table once
;   CalcCrc32:     CRC32 of a buffer, using the table
; Known answer: CRC32("123456789") = CBF43926 (self-test T5)
; ============================================================

INCLUDE ghost.inc

CRC_POLY = 0EDB88320h               ; CRC32 polynomial, bit-reversed form

.data
crcTable   DWORD 256 DUP(0)         ; crcTable[n] = CRC of the single byte n
tableReady DWORD 0                  ; 1 after BuildCrcTable has run

.code

; ------------------------------------------------------------
; BuildCrcTable: for every byte value n (0..255) run the CRC
; on its 8 bits and store the result in crcTable[n].
; For each bit: shift right by 1; if the bit that fell out
; was 1, XOR with the polynomial.
; Returns: EAX = ERR_OK
; ------------------------------------------------------------
BuildCrcTable PROC USES ebx ecx
    mov  ebx, 0                         ; EBX = n, the table index
NextEntry:
    mov  eax, ebx                       ; EAX = value being worked on
    mov  ecx, 8                         ; 8 bits per byte
BitLoop:
    shr  eax, 1                         ; lowest bit goes into the carry flag
    jnc  NoXor                          ; that bit was 0: nothing more
    xor  eax, CRC_POLY                  ; that bit was 1: XOR the polynomial
NoXor:
    loop BitLoop
    mov  crcTable[ebx*4], eax           ; 4 bytes per table entry
    inc  ebx
    cmp  ebx, 256
    jb   NextEntry
    mov  tableReady, 1
    mov  eax, ERR_OK
    ret
BuildCrcTable ENDP

; ------------------------------------------------------------
; CalcCrc32: CRC32 of bufLen bytes starting at pBuf.
;   crc = FFFFFFFF
;   for each byte b:  crc = crcTable[(crc XOR b) AND FF] XOR (crc SHR 8)
;   result = NOT crc
; Builds the table first if that has not been done yet.
; LODSB reads the next byte into AL and moves ESI on by 1, so the
; running CRC is kept in EDX (AL is busy with the bytes).
; Receives: pBuf, bufLen (bufLen may be 0)
; Returns:  EAX = the CRC32 value
; ------------------------------------------------------------
CalcCrc32 PROC USES ebx ecx edx esi, pBuf:PTR BYTE, bufLen:DWORD
    cmp  tableReady, 0
    jne  TableOk
    INVOKE BuildCrcTable
TableOk:
    mov  edx, 0FFFFFFFFh                ; EDX = running CRC, starts all ones
    mov  esi, pBuf                      ; ESI = next byte
    mov  ecx, bufLen                    ; ECX = bytes left
    cld                                 ; LODSB goes forward
    jecxz Finish                        ; empty buffer
ByteLoop:
    lodsb                               ; AL = byte b, ESI = ESI + 1
    movzx ebx, al                       ; EBX = b (upper bits 0)
    xor  bl, dl                         ; EBX = (crc XOR b) AND FF = table index
    shr  edx, 8                         ; crc SHR 8
    xor  edx, crcTable[ebx*4]           ; XOR the table entry
    loop ByteLoop
Finish:
    mov  eax, edx
    not  eax                            ; flip all bits at the end
    ret
CalcCrc32 ENDP

END
