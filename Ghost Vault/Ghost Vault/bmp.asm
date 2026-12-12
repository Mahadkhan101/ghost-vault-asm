; ============================================================
; bmp.asm - everything about the cover picture (24-bit BMP)
;   S2.1: ValidateBmp, GetStride, GetCarrierCount, GetCapacity,
;         ShowBmpInfo (menu choice 3)
;   S2.3: CarrierOffset, MakeOutputCopy
;
; Words used here:
;   stride   = bytes in one pixel row in the file, padded up to a
;              multiple of 4:  (width*3 + 3) AND 0FFFFFFFCh
;   carriers = the colour bytes we may change (never padding,
;              never headers):  N = width*3*height
; The BMP header STRUCTs are in ghost.inc.
; ============================================================

INCLUDE ghost.inc

; Width limit so that width*3 + 3 always fits in 32 bits.
MAX_WIDTH = 50000000h

.data
infoTitle   BYTE "----- Picture info -----",0
widthText   BYTE "Width:          ",0
heightText  BYTE "Height:         ",0
bitsText    BYTE "Bits per pixel: ",0
strideText  BYTE "Stride:         ",0
carrierText BYTE "Carriers N:     ",0
capText     BYTE "Capacity:       ",0
bytesText   BYTE " bytes",0
emptyText   BYTE 0

.code

; ------------------------------------------------------------
; ValidateBmp (S2.1): check that a loaded file is a BMP we can use.
; Rules (all numbers little-endian):
;   file at least 54 bytes, starts with 'BM'     else ERR_NOT_BMP
;   info header size >= 40, planes = 1           else ERR_NOT_BMP
;   bits per pixel = 24, compression = 0         else ERR_UNSUPPORTED
;   height < 0 (top-down)                        -> ERR_UNSUPPORTED
;   width > 0, height > 0                        else ERR_NOT_BMP
;   bfOffBits >= 54 and
;   file size >= bfOffBits + stride*height       else ERR_NOT_BMP (truncated)
; Receives: pBmp = the whole file in memory, fileSize = its size
; Returns:  EAX = ERR_OK, ERR_NOT_BMP or ERR_UNSUPPORTED
; ------------------------------------------------------------
ValidateBmp PROC USES ebx ecx edx esi, pBmp:PTR BYTE, fileSize:DWORD
    mov  esi, pBmp                      ; ESI = file header
    mov  ebx, esi
    add  ebx, BMP_INFO_START            ; EBX = info header (file offset 14)

    ; ---- is it a BMP at all? ----
    cmp  fileSize, BMP_MIN_SIZE
    jb   NotBmp                         ; too small to hold both headers
    cmp  (BMPFILEHDR PTR [esi]).bfType, BMP_SIGNATURE
    jne  NotBmp                         ; does not start with 'BM'
    cmp  (BMPINFOHDR PTR [ebx]).biSize, 40
    jb   NotBmp                         ; info header too short
    cmp  (BMPINFOHDR PTR [ebx]).biPlanes, 1
    jne  NotBmp

    ; ---- a BMP, but one we cannot use? ----
    cmp  (BMPINFOHDR PTR [ebx]).biBitCount, 24
    jne  Unsupported                    ; only 24-bit colour
    cmp  (BMPINFOHDR PTR [ebx]).biCompression, 0
    jne  Unsupported                    ; only uncompressed
    mov  eax, (BMPINFOHDR PTR [ebx]).biHeight
    cmp  eax, 0
    jl   Unsupported                    ; negative (signed!) = top-down
    je   NotBmp                         ; height 0 makes no sense

    ; ---- width must be 1 .. MAX_WIDTH ----
    mov  eax, (BMPINFOHDR PTR [ebx]).biWidth
    cmp  eax, 0
    jle  NotBmp                         ; 0 or negative (signed compare)
    cmp  eax, MAX_WIDTH
    ja   NotBmp                         ; so big the stride would overflow

    ; ---- is the file long enough for all pixel rows? ----
    mov  ecx, (BMPFILEHDR PTR [esi]).bfOffBits
    cmp  ecx, BMP_MIN_SIZE
    jb   NotBmp                         ; pixels cannot start inside the headers
    INVOKE GetStride, eax               ; EAX = stride
    mul  (BMPINFOHDR PTR [ebx]).biHeight ; EDX:EAX = stride * height
    jc   NotBmp                         ; CF=1: result did not fit in 32 bits
    add  eax, ecx                       ; + bfOffBits = bytes the file needs
    jc   NotBmp                         ; overflow
    cmp  eax, fileSize
    ja   NotBmp                         ; file is cut short (truncated)

    mov  eax, ERR_OK
    ret
NotBmp:
    mov  eax, ERR_NOT_BMP
    ret
Unsupported:
    mov  eax, ERR_UNSUPPORTED
    ret
ValidateBmp ENDP

; ------------------------------------------------------------
; GetStride (S2.1): bytes in one pixel row, rounded up to a
; multiple of 4 (BMP rows are padded that way).
;   stride = (width*3 + 3) AND 0FFFFFFFCh
; Example: width 5 -> 15 colour bytes -> stride 16 (1 padding byte)
; Receives: imgWidth
; Returns:  EAX = stride
; ------------------------------------------------------------
GetStride PROC, imgWidth:DWORD
    mov  eax, imgWidth
    imul eax, eax, 3                    ; 3 bytes per pixel (blue, green, red)
    add  eax, 3                         ; round up ...
    and  eax, 0FFFFFFFCh                ; ... to a multiple of 4 (clear the low 2 bits)
    ret
GetStride ENDP

; ------------------------------------------------------------
; GetCarrierCount (S2.1): number of colour bytes in the picture.
;   N = width * 3 * height   (padding bytes are not carriers)
; Call ValidateBmp first, so width and height are positive.
; Receives: pBmp = the file in memory
; Returns:  EAX = N
; ------------------------------------------------------------
GetCarrierCount PROC USES ebx edx, pBmp:PTR BYTE
    mov  ebx, pBmp
    add  ebx, BMP_INFO_START            ; EBX = info header
    mov  eax, (BMPINFOHDR PTR [ebx]).biWidth
    imul eax, eax, 3                    ; colour bytes in one row
    mul  (BMPINFOHDR PTR [ebx]).biHeight ; EAX = row bytes * height (EDX ignored)
    ret
GetCarrierCount ENDP

; ------------------------------------------------------------
; GetCapacity (S2.1): how many secret bytes fit in the picture.
; The first 448 carriers hold the 56-byte vault header, and every
; other carrier holds 1 bit, so 8 carriers hold 1 byte.
;   capacity = (N - 448) / 8,  or 0 if N <= 448
; Receives: carriers = N
; Returns:  EAX = capacity in bytes
; ------------------------------------------------------------
GetCapacity PROC, carriers:DWORD
    mov  eax, carriers
    cmp  eax, HEADER_BITS
    jbe  NoRoom                         ; unsigned: N <= 448
    sub  eax, HEADER_BITS               ; carriers left for the payload
    shr  eax, 3                         ; divide by 8 (shift right 3 bits)
    ret
NoRoom:
    mov  eax, 0
    ret
GetCapacity ENDP

; ------------------------------------------------------------
; InfoLine: print "<label><number><unit>" and a new line.
; Only used inside bmp.asm by ShowBmpInfo.
; ------------------------------------------------------------
InfoLine PROC, pLabel:PTR BYTE, value:DWORD, pUnit:PTR BYTE
    INVOKE PrintText, pLabel
    INVOKE PrintDec32, value
    INVOKE PrintText, pUnit
    INVOKE PrintCrlf
    ret
InfoLine ENDP

; ------------------------------------------------------------
; ShowBmpInfo (S2.1, menu choice 3): load a BMP, check it, and
; print width, height, bits per pixel, stride, carriers N and
; capacity in bytes. The file is only read, never changed.
; Receives: pPath = file name
; Returns:  EAX = ERR_OK, or the error code (the caller prints it)
; ------------------------------------------------------------
ShowBmpInfo PROC USES ebx esi edi, pPath:PTR BYTE
    LOCAL pData:DWORD, dataSize:DWORD, carriers:DWORD

    INVOKE LoadFile, pPath, ADDR pData, ADDR dataSize
    cmp  eax, ERR_OK
    jne  Done                           ; could not read: EAX = error code

    INVOKE ValidateBmp, pData, dataSize
    cmp  eax, ERR_OK
    jne  FreeAndDone                    ; not a usable BMP

    mov  esi, pData
    add  esi, BMP_INFO_START            ; ESI = info header
    INVOKE PrintText, ADDR infoTitle
    INVOKE PrintCrlf
    INVOKE InfoLine, ADDR widthText, (BMPINFOHDR PTR [esi]).biWidth, ADDR emptyText
    INVOKE InfoLine, ADDR heightText, (BMPINFOHDR PTR [esi]).biHeight, ADDR emptyText
    movzx eax, (BMPINFOHDR PTR [esi]).biBitCount   ; WORD -> DWORD
    INVOKE InfoLine, ADDR bitsText, eax, ADDR emptyText
    INVOKE GetStride, (BMPINFOHDR PTR [esi]).biWidth
    INVOKE InfoLine, ADDR strideText, eax, ADDR bytesText
    INVOKE GetCarrierCount, pData
    mov  carriers, eax
    INVOKE InfoLine, ADDR carrierText, carriers, ADDR emptyText
    INVOKE GetCapacity, carriers
    INVOKE InfoLine, ADDR capText, eax, ADDR bytesText
    mov  eax, ERR_OK

FreeAndDone:
    mov  ebx, eax                       ; keep the result while we free
    INVOKE FreeBuf, pData
    mov  eax, ebx
Done:
    ret
ShowBmpInfo ENDP

; ------------------------------------------------------------
; CarrierOffset (S2.3): file offset of carrier number index.
; Carriers are numbered row by row through the colour bytes only,
; so the padding at the end of each row is skipped:
;   rowBytes = width * 3
;   row      = index DIV rowBytes
;   column   = index MOD rowBytes
;   offset   = bfOffBits + row * stride + column
; Example: width 5 (rowBytes 15, stride 16): carrier 14 -> bfOffBits+14,
;          carrier 15 -> bfOffBits+16 (the padding byte 15 is skipped).
; Call ValidateBmp first. index must be below N.
; Receives: pBmp = the file in memory, index = carrier number 0..N-1
; Returns:  EAX = byte offset in the file (add pBmp to get the address)
; ------------------------------------------------------------
CarrierOffset PROC USES ebx ecx edx esi edi, pBmp:PTR BYTE, index:DWORD
    mov  ebx, pBmp
    add  ebx, BMP_INFO_START            ; EBX = info header
    INVOKE GetStride, (BMPINFOHDR PTR [ebx]).biWidth
    mov  esi, eax                       ; ESI = stride

    mov  ecx, (BMPINFOHDR PTR [ebx]).biWidth
    imul ecx, ecx, 3                    ; ECX = rowBytes = width * 3
    mov  eax, index
    mov  edx, 0                         ; clear EDX before DIV
    div  ecx                            ; EAX = row, EDX = column
    mov  edi, edx                       ; EDI = column (MUL changes EDX)

    mul  esi                            ; EAX = row * stride
    add  eax, edi                       ; + column
    mov  ebx, pBmp
    add  eax, (BMPFILEHDR PTR [ebx]).bfOffBits  ; + start of the pixels
    ret
CarrierOffset ENDP

; ------------------------------------------------------------
; MakeOutputCopy (S2.3): make a new heap buffer and copy the
; whole cover file into it with REP MOVSB. All hiding is done on
; the copy, so the loaded cover is never changed.
; The new buffer is 1 byte bigger (like LoadFile), so size 0 works.
; Free it with FreeBuf.
; Receives: pSrc = the cover file in memory, fileSize = its size,
;           ppCopy = address of a DWORD that gets the new buffer
; Returns:  EAX = ERR_OK or ERR_MEMORY (then *ppCopy = 0)
; ------------------------------------------------------------
MakeOutputCopy PROC USES ebx ecx esi edi, pSrc:PTR BYTE, fileSize:DWORD, ppCopy:PTR DWORD
    mov  ebx, ppCopy
    mov  DWORD PTR [ebx], 0             ; start with "no copy"

    INVOKE GetProcessHeap               ; EAX = heap handle
    mov  ecx, fileSize
    inc  ecx                            ; one extra byte
    INVOKE HeapAlloc, eax, HEAP_ZERO_MEMORY, ecx
    cmp  eax, NULL
    je   NoMemory

    mov  [ebx], eax                     ; give the address to the caller
    mov  esi, pSrc                      ; ESI = from
    mov  edi, eax                       ; EDI = to
    mov  ecx, fileSize                  ; ECX = how many bytes
    cld                                 ; copy forwards
    rep  movsb                          ; copy ECX bytes from [ESI] to [EDI]
    mov  eax, ERR_OK
    ret
NoMemory:
    mov  eax, ERR_MEMORY
    ret
MakeOutputCopy ENDP

END
