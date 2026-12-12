; ============================================================
; report.asm - how much did hiding change the picture? (S4.2)
;   CountChanged: carrier bytes that differ between two pictures
;   ComputeMse:   mean squared error, added up in the FPU
;   ComputePsnr:  PSNR = 10 * log10(255^2 / MSE) in dB, with the FPU
;   ShowCompare:  menu choice 4
; Only carrier (colour) bytes are compared: headers and row
; padding are skipped. Both pictures must already be checked with
; ValidateBmp and have the same width and height.
; ============================================================

INCLUDE ghost.inc

.data
peakSquared  REAL8 65025.0          ; 255 * 255, the biggest possible error squared
tenReal      REAL8 10.0

cmpTitle     BYTE "----- Picture comparison -----",0
carrLabel    BYTE "Carrier bytes:  ",0
changedLabel BYTE "Changed bytes:  ",0
mseLabel     BYTE "MSE:            ",0
psnrLabel    BYTE "PSNR:           ",0
dbText       BYTE " dB",0
sameText     BYTE "The images are identical (MSE = 0, PSNR is infinite).",0

.code

; ------------------------------------------------------------
; CountChanged (S4.2): how many carrier bytes differ.
; Walks the pictures row by row; in each row only the first
; width*3 bytes are colour bytes, the rest is padding.
; Receives: pBmpA, pBmpB (same width and height)
; Returns:  EAX = number of carrier bytes that differ
; ------------------------------------------------------------
CountChanged PROC USES ebx ecx edx esi edi, pBmpA:PTR BYTE, pBmpB:PTR BYTE
    LOCAL rowBytes:DWORD, stride:DWORD, rowsLeft:DWORD
    mov  esi, pBmpA
    add  esi, BMP_INFO_START            ; ESI = info header of A
    mov  eax, (BMPINFOHDR PTR [esi]).biWidth
    imul eax, eax, 3
    mov  rowBytes, eax                  ; colour bytes per row
    INVOKE GetStride, (BMPINFOHDR PTR [esi]).biWidth
    mov  stride, eax
    mov  eax, (BMPINFOHDR PTR [esi]).biHeight
    mov  rowsLeft, eax

    mov  esi, pBmpA                     ; ESI = first row of A
    add  esi, (BMPFILEHDR PTR [esi]).bfOffBits
    mov  edi, pBmpB                     ; EDI = first row of B
    add  edi, (BMPFILEHDR PTR [edi]).bfOffBits
    mov  ebx, 0                         ; EBX = changed bytes
RowLoop:
    cmp  rowsLeft, 0
    je   Finished
    mov  ecx, 0                         ; ECX = column (byte in the row)
ColumnLoop:
    mov  dl, [esi + ecx]
    cmp  dl, [edi + ecx]
    je   Same
    inc  ebx                            ; this byte changed
Same:
    inc  ecx
    cmp  ecx, rowBytes
    jb   ColumnLoop
    add  esi, stride                    ; next row (skips the padding)
    add  edi, stride
    dec  rowsLeft
    jmp  RowLoop
Finished:
    mov  eax, ebx
    ret
CountChanged ENDP

; ------------------------------------------------------------
; ComputeMse (S4.2): mean squared error over all N carrier bytes.
;   sum = sum of (a - b)^2      (added up in the FPU)
;   MSE = sum / N
; For every byte: FILD the difference, FMUL ST(0),ST(0) squares
; it, FADDP adds it to the running sum in ST(1).
; Receives: pBmpA, pBmpB, pMse = address of a REAL8 for the result
; Returns:  EAX = ERR_OK
; ------------------------------------------------------------
ComputeMse PROC USES ebx ecx edx esi edi, pBmpA:PTR BYTE, pBmpB:PTR BYTE, pMse:PTR REAL8
    LOCAL rowBytes:DWORD, stride:DWORD, rowsLeft:DWORD, diff:SDWORD, carriers:DWORD
    mov  esi, pBmpA
    add  esi, BMP_INFO_START
    mov  eax, (BMPINFOHDR PTR [esi]).biWidth
    imul eax, eax, 3
    mov  rowBytes, eax
    INVOKE GetStride, (BMPINFOHDR PTR [esi]).biWidth
    mov  stride, eax
    mov  eax, (BMPINFOHDR PTR [esi]).biHeight
    mov  rowsLeft, eax

    mov  esi, pBmpA
    add  esi, (BMPFILEHDR PTR [esi]).bfOffBits
    mov  edi, pBmpB
    add  edi, (BMPFILEHDR PTR [edi]).bfOffBits

    fldz                                ; ST(0) = sum = 0.0
RowLoop:
    cmp  rowsLeft, 0
    je   Finished
    mov  ecx, 0
ColumnLoop:
    movzx eax, BYTE PTR [esi + ecx]     ; a (0..255)
    movzx edx, BYTE PTR [edi + ecx]     ; b (0..255)
    sub  eax, edx                       ; a - b (may be negative)
    jz   NextByte                       ; 0: adds nothing, skip the FPU work
    mov  diff, eax
    fild diff                           ; ST(0) = a - b,  ST(1) = sum
    fmul st(0), st(0)                   ; ST(0) = (a - b)^2
    faddp st(1), st(0)                  ; sum = sum + (a - b)^2, pop
NextByte:
    inc  ecx
    cmp  ecx, rowBytes
    jb   ColumnLoop
    add  esi, stride
    add  edi, stride
    dec  rowsLeft
    jmp  RowLoop

Finished:
    INVOKE GetCarrierCount, pBmpA
    mov  carriers, eax
    fild carriers                       ; ST(0) = N, ST(1) = sum
    fdivp st(1), st(0)                  ; ST(0) = sum / N
    mov  eax, pMse
    fstp REAL8 PTR [eax]                ; store MSE, FPU stack is empty again
    mov  eax, ERR_OK
    ret
ComputeMse ENDP

; ------------------------------------------------------------
; ComputePsnr (S4.2): PSNR = 10 * log10(65025 / MSE) in dB.
; The FPU has no log10, but FYL2X computes ST(1) * log2(ST(0)),
; and log10(x) = log10(2) * log2(x). FLDLG2 loads log10(2).
; If MSE is 0 the pictures are identical and there is no PSNR.
; Receives: pMse, pPsnr = address of a REAL8 for the result
; Returns:  EAX = 0 normally,
;           EAX = 1 if MSE = 0 (identical; *pPsnr is set to 0.0)
; ------------------------------------------------------------
ComputePsnr PROC USES esi, pMse:PTR REAL8, pPsnr:PTR REAL8
    mov  esi, pMse
    fld  REAL8 PTR [esi]                ; ST(0) = MSE
    ftst                                ; compare ST(0) with 0.0
    fnstsw ax                           ; FPU status word -> AX
    fstp st(0)                          ; pop MSE (AX is not changed)
    sahf                                ; FPU flag C3 -> ZF
    jz   Identical                      ; MSE = 0

    fldlg2                              ; ST(0) = log10(2)
    fld  peakSquared                    ; ST(0) = 65025, ST(1) = log10(2)
    fdiv REAL8 PTR [esi]                ; ST(0) = 65025 / MSE
    fyl2x                               ; ST(0) = log10(2) * log2(65025/MSE)
                                        ;       = log10(65025/MSE), one pop
    fmul tenReal                        ; ST(0) = 10 * log10(...)
    mov  esi, pPsnr
    fstp REAL8 PTR [esi]                ; store PSNR, stack empty
    mov  eax, 0
    ret
Identical:
    mov  esi, pPsnr
    fldz
    fstp REAL8 PTR [esi]                ; PSNR field = 0.0 (not used)
    mov  eax, 1
    ret
ComputePsnr ENDP

; ------------------------------------------------------------
; ShowCompare (S4.2, menu choice 4): load two pictures, check that
; both are valid BMPs with the same width and height, then print
; carriers, changed bytes, MSE and PSNR (or "identical").
; Receives: pPathA, pPathB
; Returns:  EAX = ERR_OK or an error code (the caller prints it)
; ------------------------------------------------------------
ShowCompare PROC USES ebx esi edi, pPathA:PTR BYTE, pPathB:PTR BYTE
    LOCAL pA:DWORD, sizeA:DWORD, pB:DWORD, sizeB:DWORD, mse:REAL8, psnr:REAL8
    mov  pA, 0                          ; nothing loaded yet (FreeBuf skips 0)
    mov  pB, 0

    INVOKE LoadFile, pPathA, ADDR pA, ADDR sizeA
    cmp  eax, ERR_OK
    jne  Cleanup
    INVOKE ValidateBmp, pA, sizeA
    cmp  eax, ERR_OK
    jne  Cleanup
    INVOKE LoadFile, pPathB, ADDR pB, ADDR sizeB
    cmp  eax, ERR_OK
    jne  Cleanup
    INVOKE ValidateBmp, pB, sizeB
    cmp  eax, ERR_OK
    jne  Cleanup

    ; same width and same height?
    mov  esi, pA
    add  esi, BMP_INFO_START
    mov  edi, pB
    add  edi, BMP_INFO_START
    mov  eax, (BMPINFOHDR PTR [esi]).biWidth
    cmp  eax, (BMPINFOHDR PTR [edi]).biWidth
    jne  NotSameSize
    mov  eax, (BMPINFOHDR PTR [esi]).biHeight
    cmp  eax, (BMPINFOHDR PTR [edi]).biHeight
    jne  NotSameSize

    INVOKE PrintText, ADDR cmpTitle
    INVOKE PrintCrlf
    INVOKE PrintText, ADDR carrLabel
    INVOKE GetCarrierCount, pA
    INVOKE PrintDec32, eax
    INVOKE PrintCrlf
    INVOKE PrintText, ADDR changedLabel
    INVOKE CountChanged, pA, pB
    INVOKE PrintDec32, eax
    INVOKE PrintCrlf

    INVOKE ComputeMse, pA, pB, ADDR mse
    INVOKE ComputePsnr, ADDR mse, ADDR psnr
    cmp  eax, 1
    je   SamePictures
    INVOKE PrintText, ADDR mseLabel
    INVOKE PrintFixed, ADDR mse, 4      ; 4 digits after the point
    INVOKE PrintCrlf
    INVOKE PrintText, ADDR psnrLabel
    INVOKE PrintFixed, ADDR psnr, 2     ; 2 digits after the point
    INVOKE PrintText, ADDR dbText
    INVOKE PrintCrlf
    mov  eax, ERR_OK
    jmp  Cleanup
SamePictures:
    INVOKE PrintText, ADDR sameText
    INVOKE PrintCrlf
    mov  eax, ERR_OK
    jmp  Cleanup

NotSameSize:
    mov  eax, ERR_SIZE_MISMATCH
Cleanup:
    mov  ebx, eax                       ; keep the result while we free
    INVOKE FreeBuf, pA
    INVOKE FreeBuf, pB
    mov  eax, ebx
    ret
ShowCompare ENDP

END
