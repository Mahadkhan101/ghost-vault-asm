; ============================================================
; stego.asm - LSB steganography: hide bits in the lowest bit of
; carrier bytes (the colour bytes of the picture).
;   S3.2: EmbedBit, ExtractBit, EmbedBytes, ExtractBytes (plain order)
;   S3.3: HideInCopy (always hides in a new copy of the cover)
;         It uses plain order after the 448 header carriers; it is
;         kept as the S3.3 test helper. The real pipeline (HideCore
;         in vault.asm) uses the scattered EmbedPayload below.
;   S5.2: EmbedHeader, ExtractHeader (56-byte vault header, carriers 0..447)
;         EmbedPayload, ExtractPayload (the encrypted payload)
;   S8.1: both call ProgressStep after every byte (bar, ESC cancel)
;   S6.1: LcgNext, ScatterStart, ScatterNext: the payload bits are
;         scattered over carriers 448..N-1 in an order that only the
;         right key can repeat. The header stays in plain order.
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

; ------------------------------------------------------------
; EmbedHeader (S5.2): write the 56-byte vault header into carriers
; 0..447 in plain order.
; Receives: pBmp, pHdr = a VAULTHDR
; Returns:  EAX = ERR_OK, or ERR_TOO_BIG if the picture has < 448 carriers
; ------------------------------------------------------------
EmbedHeader PROC, pBmp:PTR BYTE, pHdr:PTR BYTE
    INVOKE EmbedBytes, pBmp, 0, pHdr, HEADER_SIZE
    ret
EmbedHeader ENDP

; ------------------------------------------------------------
; ExtractHeader (S5.2): read the 56-byte header from carriers
; 0..447 and check it:
;   magic = "GVLT", version = 1, headerCrc = CRC32 of bytes 0..51
; Receives: pBmp, pHdr = a VAULTHDR to fill
; Returns:  EAX = ERR_OK, or ERR_NO_VAULT if anything is wrong
; ------------------------------------------------------------
ExtractHeader PROC USES ebx, pBmp:PTR BYTE, pHdr:PTR BYTE
    INVOKE ExtractBytes, pBmp, 0, pHdr, HEADER_SIZE
    cmp  eax, ERR_OK
    jne  NoVault                        ; picture too small for a header
    mov  ebx, pHdr
    cmp  (VAULTHDR PTR [ebx]).magicValue, VAULT_MAGIC ; all 4 letters at once (UNION)
    jne  NoVault                        ; first 4 bytes are not "GVLT"
    cmp  (VAULTHDR PTR [ebx]).version, VAULT_VERSION
    jne  NoVault
    INVOKE CalcCrc32, pHdr, HDR_CRC_BYTES
    cmp  eax, (VAULTHDR PTR [ebx]).headerCrc
    jne  NoVault                        ; header damaged
    mov  eax, ERR_OK
    ret
NoVault:
    mov  eax, ERR_NO_VAULT
    ret
ExtractHeader ENDP

; ------------------------------------------------------------
; LcgNext (S6.1): one step of our linear congruential generator.
;   state = state * 1664525 + 1013904223   (32-bit, wraps around)
; IMUL keeps only the low 32 bits of the product, which is exactly
; the "mod 2^32" we want (low bits are the same signed or unsigned).
; Receives: pState = address of the DWORD state
; Returns:  EAX = the new state (also stored back)
; ------------------------------------------------------------
LcgNext PROC USES ebx, pState:PTR DWORD
    mov  ebx, pState
    mov  eax, [ebx]
    imul eax, eax, LCG_MUL              ; low 32 bits of state * 1664525
    add  eax, LCG_ADD                   ; + 1013904223 (carry is thrown away)
    mov  [ebx], eax
    ret
LcgNext ENDP

; ------------------------------------------------------------
; ScatterStart (S6.1): get a walker ready for M = range positions.
;   mask = 2^k - 1 for the smallest k (at least 1) with 2^k >= M
; Example: M = 100 -> 2^7 = 128 -> mask = 127.
; Receives: pWalk, seed (from DerivePositionSeed), positions = M (> 0)
; Returns:  EAX = ERR_OK
; ------------------------------------------------------------
ScatterStart PROC USES ebx, pWalk:PTR WALKER, seed:DWORD, positions:DWORD
    mov  ebx, pWalk
    mov  eax, seed
    mov  (WALKER PTR [ebx]).lcgState, eax
    mov  eax, positions
    mov  (WALKER PTR [ebx]).posCount, eax

    mov  eax, 2                         ; 2^k, starting with k = 1
PowerLoop:
    cmp  eax, positions
    jae  Found                          ; unsigned: 2^k >= M
    shl  eax, 1                         ; next power of 2
    jc   AllBits                        ; went past 2^31: k = 32
    jmp  PowerLoop
Found:
    dec  eax                            ; 2^k - 1 = k one-bits
    mov  (WALKER PTR [ebx]).bitMask, eax
    mov  eax, ERR_OK
    ret
AllBits:
    mov  (WALKER PTR [ebx]).bitMask, 0FFFFFFFFh
    mov  eax, ERR_OK
    ret
ScatterStart ENDP

; ------------------------------------------------------------
; ScatterNext (S6.1): the next payload position, 0..M-1.
;   repeat: state = LcgNext(state); v = state AND mask
;   until v < M                       ("cycle-walking")
; Why every position comes exactly once in the first M calls: the
; low k bits of this LCG run through all 2^k values before any
; value repeats (full period), and we only skip the values >= M.
; Because 2^k < 2*M, on average fewer than 2 tries are needed.
; Receives: pWalk
; Returns:  EAX = position v (0 .. M-1)
; ------------------------------------------------------------
ScatterNext PROC USES ebx, pWalk:PTR WALKER
    mov  ebx, pWalk
TryAgain:
    INVOKE LcgNext, ebx                 ; state is the first field, so &state = pWalk
    and  eax, (WALKER PTR [ebx]).bitMask   ; keep the low k bits
    cmp  eax, (WALKER PTR [ebx]).posCount
    jae  TryAgain                       ; outside 0..M-1: skip it
    ret
ScatterNext ENDP

; ------------------------------------------------------------
; PayloadRange: M = N - 448, and check that dataLen bytes fit.
; Used by EmbedPayload and ExtractPayload.
; Receives: pBmp, dataLen
; Returns:  EAX = M, or 0 if the payload does not fit
; ------------------------------------------------------------
PayloadRange PROC USES ebx edx, pBmp:PTR BYTE, dataLen:DWORD
    INVOKE GetCarrierCount, pBmp
    cmp  eax, HEADER_BITS
    jbe  NoRoom                         ; no carriers after the header
    sub  eax, HEADER_BITS
    mov  ebx, eax                       ; EBX = M
    mov  eax, dataLen
    mov  edx, 8
    mul  edx                            ; EAX = bits needed
    jc   NoRoom
    cmp  eax, ebx
    ja   NoRoom                         ; more bits than carriers
    mov  eax, ebx
    ret
NoRoom:
    mov  eax, 0
    ret
PayloadRange ENDP

; ------------------------------------------------------------
; EmbedPayload (S5.2, scattered in S6.1): hide the encrypted payload.
; Bit j of the payload (lowest bit of each byte first) goes into
; carrier 448 + ScatterNext(). The walker starts at the seed from
; DerivePositionSeed, so only the right key gives the same order.
; S8.1: after every byte, ProgressStep draws the bar and checks ESC.
; Receives: pBmp, pData, dataLen, seed
; Returns:  EAX = ERR_OK, ERR_TOO_BIG or ERR_CANCELLED (ESC)
; ------------------------------------------------------------
EmbedPayload PROC USES ebx ecx edx esi edi, pBmp:PTR BYTE, pData:PTR BYTE, dataLen:DWORD, seed:DWORD
    LOCAL walk:WALKER
    INVOKE PayloadRange, pBmp, dataLen
    cmp  eax, 0
    je   TooBig
    INVOKE ScatterStart, ADDR walk, seed, eax

    mov  esi, pData                     ; ESI = next data byte
    mov  ecx, dataLen                   ; ECX = bytes left
    jecxz Finished
ByteLoop:
    mov  dl, [esi]                      ; DL = the data byte
    mov  edi, 8                         ; EDI = bits left in it
BitLoop:
    INVOKE ScatterNext, ADDR walk       ; EAX = position v
    add  eax, HEADER_BITS               ; carrier = 448 + v
    INVOKE CarrierOffset, pBmp, eax
    add  eax, pBmp                      ; EAX = address of the carrier byte
    mov  dh, [eax]
    and  dh, 0FEh                       ; clear the lowest bit
    shr  dl, 1                          ; next data bit -> carry
    adc  dh, 0                          ; carry -> lowest bit
    mov  [eax], dh
    dec  edi
    jnz  BitLoop
    inc  esi
    mov  eax, esi                       ; S8.1: bytes done = ESI - pData
    sub  eax, pData
    INVOKE ProgressStep, eax, dataLen   ; bar, and ESC check
    cmp  eax, ERR_OK
    jne  Stopped                        ; ERR_CANCELLED
    dec  ecx
    jnz  ByteLoop
Finished:
    mov  eax, ERR_OK
Stopped:
    ret
TooBig:
    mov  eax, ERR_TOO_BIG
    ret
EmbedPayload ENDP

; ------------------------------------------------------------
; ExtractPayload (S5.2, scattered in S6.1): read the payload back
; from the same positions in the same order (same seed).
; SHR the carrier byte (lowest bit -> carry), RCR it into DL.
; S8.1: after every byte, ProgressStep draws the bar and checks ESC.
; Receives: pBmp, pData = buffer, dataLen, seed
; Returns:  EAX = ERR_OK, ERR_TOO_BIG or ERR_CANCELLED (ESC)
; ------------------------------------------------------------
ExtractPayload PROC USES ebx ecx edx esi edi, pBmp:PTR BYTE, pData:PTR BYTE, dataLen:DWORD, seed:DWORD
    LOCAL walk:WALKER
    INVOKE PayloadRange, pBmp, dataLen
    cmp  eax, 0
    je   TooBig
    INVOKE ScatterStart, ADDR walk, seed, eax

    mov  esi, pData
    mov  ecx, dataLen
    jecxz Finished
ByteLoop:
    mov  dl, 0
    mov  edi, 8
BitLoop:
    INVOKE ScatterNext, ADDR walk
    add  eax, HEADER_BITS
    INVOKE CarrierOffset, pBmp, eax
    add  eax, pBmp
    mov  dh, [eax]
    shr  dh, 1                          ; lowest bit -> carry
    rcr  dl, 1                          ; carry -> top of DL
    dec  edi
    jnz  BitLoop
    mov  [esi], dl
    inc  esi
    mov  eax, esi                       ; S8.1: bytes done = ESI - pData
    sub  eax, pData
    INVOKE ProgressStep, eax, dataLen   ; bar, and ESC check
    cmp  eax, ERR_OK
    jne  Stopped                        ; ERR_CANCELLED
    dec  ecx
    jnz  ByteLoop
Finished:
    mov  eax, ERR_OK
Stopped:
    ret
TooBig:
    mov  eax, ERR_TOO_BIG
    ret
ExtractPayload ENDP

END
