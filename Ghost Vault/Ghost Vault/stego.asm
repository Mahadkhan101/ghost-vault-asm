; ============================================================
; stego.asm - LSB steganography: hide bits in the lowest bit of
; carrier bytes (the colour bytes of the picture).
;   S3.2: EmbedBit, ExtractBit, EmbedBytes, ExtractBytes (plain order)
;   S3.3: HideInCopy (always hides in a new copy of the cover)
;         For now the data goes in plain order right after the
;         448 header carriers. S6.1 will scatter it with the LCG.
;
; Bit order: the LOWEST bit of each data byte goes first, so data
; byte k uses carriers start+8k (bit 0) ... start+8k+7 (bit 7).
; Only bit 0 of a carrier byte is ever changed, and only carrier
; bytes are touched (CarrierOffset skips headers and row padding).
; ============================================================

INCLUDE ghost.inc

.code

; ------------------------------------------------------------
; EmbedBit (S3.2): put one bit into the lowest bit of carrier index.
;   byte = (byte AND 0FEh) + bit
; SHR moves the bit into the carry flag, ADC adds the carry.
; Receives: pBmp, index = carrier number, bitVal = 0 or 1
;           (only bit 0 of bitVal is used)
; Returns:  EAX = ERR_OK
; ------------------------------------------------------------
EmbedBit PROC USES ecx esi, pBmp:PTR BYTE, index:DWORD, bitVal:DWORD
    INVOKE CarrierOffset, pBmp, index   ; EAX = offset in the file
    mov  esi, pBmp
    add  esi, eax                       ; ESI = address of the carrier byte
    mov  al, [esi]
    and  al, 0FEh                       ; clear the lowest bit (also clears CF)
    mov  ecx, bitVal
    shr  ecx, 1                         ; bit 0 of bitVal -> carry flag
    adc  al, 0                          ; AL = AL + 0 + carry
    mov  [esi], al
    mov  eax, ERR_OK
    ret
EmbedBit ENDP

; ------------------------------------------------------------
; ExtractBit (S3.2): read the lowest bit of carrier index.
; Receives: pBmp, index
; Returns:  EAX = 0 or 1
; ------------------------------------------------------------
ExtractBit PROC USES esi, pBmp:PTR BYTE, index:DWORD
    INVOKE CarrierOffset, pBmp, index   ; EAX = offset in the file
    mov  esi, pBmp
    movzx eax, BYTE PTR [esi + eax]     ; the carrier byte
    and  eax, 1                         ; keep only the lowest bit
    ret
ExtractBit ENDP

; ------------------------------------------------------------
; CheckRoom: do carriers startCarrier .. startCarrier + 8*dataLen - 1
; all exist in this picture?  (used by EmbedBytes and ExtractBytes)
; Receives: pBmp, startCarrier, dataLen
; Returns:  EAX = ERR_OK or ERR_TOO_BIG
; ------------------------------------------------------------
CheckRoom PROC USES ebx edx, pBmp:PTR BYTE, startCarrier:DWORD, dataLen:DWORD
    INVOKE GetCarrierCount, pBmp
    mov  ebx, eax                       ; EBX = N
    mov  eax, dataLen
    mov  edx, 8
    mul  edx                            ; EDX:EAX = 8 * dataLen = carriers needed
    jc   TooBig                         ; did not fit in 32 bits
    add  eax, startCarrier              ; last carrier + 1
    jc   TooBig
    cmp  eax, ebx
    ja   TooBig                         ; unsigned: needs more than N carriers
    mov  eax, ERR_OK
    ret
TooBig:
    mov  eax, ERR_TOO_BIG
    ret
CheckRoom ENDP

; ------------------------------------------------------------
; EmbedBytes (S3.2): hide dataLen bytes in plain order, starting
; at carrier startCarrier. For every data byte, 8 times:
;   find the carrier byte, clear its lowest bit,
;   SHR the data byte (its lowest bit -> carry), ADC the carry in.
; Receives: pBmp, startCarrier, pData, dataLen (may be 0)
; Returns:  EAX = ERR_OK, or ERR_TOO_BIG (nothing is changed then)
; ------------------------------------------------------------
EmbedBytes PROC USES ebx ecx edx esi edi, pBmp:PTR BYTE, startCarrier:DWORD, pData:PTR BYTE, dataLen:DWORD
    INVOKE CheckRoom, pBmp, startCarrier, dataLen
    cmp  eax, ERR_OK
    jne  Done

    mov  esi, pData                     ; ESI = next data byte
    mov  ebx, startCarrier              ; EBX = next carrier number
    mov  ecx, dataLen                   ; ECX = data bytes left
    jecxz Finished
ByteLoop:
    mov  dl, [esi]                      ; DL = the data byte
    mov  edi, 8                         ; EDI = bits left in this byte
BitLoop:
    INVOKE CarrierOffset, pBmp, ebx     ; EAX = offset (changes flags,
    add  eax, pBmp                      ;  so we do it before SHR)
    mov  dh, [eax]                      ; DH = carrier byte
    and  dh, 0FEh                       ; clear its lowest bit
    shr  dl, 1                          ; lowest data bit -> carry flag
    adc  dh, 0                          ; add the carry into the lowest bit
    mov  [eax], dh
    inc  ebx                            ; next carrier
    dec  edi
    jnz  BitLoop
    inc  esi                            ; next data byte
    loop ByteLoop
Finished:
    mov  eax, ERR_OK
Done:
    ret
EmbedBytes ENDP

; ------------------------------------------------------------
; ExtractBytes (S3.2): read dataLen bytes back, plain order, from
; carrier startCarrier. For every data byte, 8 times:
;   SHR the carrier byte (its lowest bit -> carry),
;   RCR the carry into the top of DL.
; The first bit read ends up in bit 0 after 8 RCRs.
; Receives: pBmp, startCarrier, pData = buffer, dataLen
; Returns:  EAX = ERR_OK or ERR_TOO_BIG
; ------------------------------------------------------------
ExtractBytes PROC USES ebx ecx edx esi edi, pBmp:PTR BYTE, startCarrier:DWORD, pData:PTR BYTE, dataLen:DWORD
    INVOKE CheckRoom, pBmp, startCarrier, dataLen
    cmp  eax, ERR_OK
    jne  Done

    mov  esi, pData                     ; ESI = where the next byte goes
    mov  ebx, startCarrier
    mov  ecx, dataLen
    jecxz Finished
ByteLoop:
    mov  dl, 0                          ; DL collects 8 bits
    mov  edi, 8
BitLoop:
    INVOKE CarrierOffset, pBmp, ebx
    add  eax, pBmp
    mov  dh, [eax]                      ; DH = carrier byte
    shr  dh, 1                          ; its lowest bit -> carry flag
    rcr  dl, 1                          ; carry -> top bit of DL, rest move down
    inc  ebx
    dec  edi
    jnz  BitLoop
    mov  [esi], dl                      ; store the rebuilt byte
    inc  esi
    loop ByteLoop
Finished:
    mov  eax, ERR_OK
Done:
    ret
ExtractBytes ENDP

; ------------------------------------------------------------
; HideInCopy (S3.3): hide data in a NEW copy of the cover picture.
; The cover itself is never changed, and because EmbedBytes only
; uses CarrierOffset, the BMP headers and row padding stay as they
; were. The data goes after the header area (from carrier 448).
;   1. ValidateBmp
;   2. dataLen must be <= capacity = (N - 448) / 8, else ERR_TOO_BIG
;   3. MakeOutputCopy (REP MOVSB into a new buffer)
;   4. EmbedBytes into the copy
; Receives: pCover, coverSize, pData, dataLen,
;           ppOut = address of a DWORD that gets the new picture
;           (same size as the cover; free it with FreeBuf)
; Returns:  EAX = ERR_OK, ERR_NOT_BMP, ERR_UNSUPPORTED, ERR_TOO_BIG
;           or ERR_MEMORY. On error *ppOut = 0.
; ------------------------------------------------------------
HideInCopy PROC USES ebx, pCover:PTR BYTE, coverSize:DWORD, pData:PTR BYTE, dataLen:DWORD, ppOut:PTR DWORD
    mov  ebx, ppOut
    mov  DWORD PTR [ebx], 0             ; start with "no output"

    INVOKE ValidateBmp, pCover, coverSize
    cmp  eax, ERR_OK
    jne  Done

    INVOKE GetCarrierCount, pCover      ; EAX = N
    INVOKE GetCapacity, eax             ; EAX = capacity in bytes
    cmp  dataLen, eax
    ja   TooBig                         ; unsigned: more than fits

    INVOKE MakeOutputCopy, pCover, coverSize, ppOut
    cmp  eax, ERR_OK
    jne  Done                           ; out of memory

    mov  ebx, [ebx]                     ; EBX = the new copy
    INVOKE EmbedBytes, ebx, HEADER_BITS, pData, dataLen
Done:
    ret
TooBig:
    mov  eax, ERR_TOO_BIG
    ret
HideInCopy ENDP

END
