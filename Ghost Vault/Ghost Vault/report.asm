; ============================================================
; report.asm - how much did hiding change the picture? (S4.2)
;   CountChanged: carrier bytes that differ between two pictures
;   ComputeMse:   mean squared error, added up in the FPU
;   ComputePsnr:  PSNR = 10 * log10(255^2 / MSE) in dB, with the FPU
;   ShowCompare:  menu choice 4
;   S8.1: ProgressStart, ProgressStep, DrawProgress, ProgressEnd:
;         progress bar, ESC cancel and time taken for hide/extract
; Only carrier (colour) bytes are compared: headers and row
; padding are skipped. Both pictures must already be checked with
; ValidateBmp and have the same width and height.
; ============================================================

INCLUDE ghost.inc

.data
peakSquared  REAL8 65025.0          ; 255 * 255, the biggest possible error squared
tenReal      REAL8 10.0


; ----- Progress bar and ESC cancel (S8.1) -----
PUBLIC progressOn, testCancelAt     ; main.asm and selftest.asm set them
progressOn   DWORD 0            ; 1 = draw the bar and watch ESC (menu only)
testCancelAt DWORD 0            ; T15: > 0 = act as if ESC was pressed after
                                ; this many payload bytes (0 = never)
lastPercent  DWORD -1           ; percent drawn last (-1 = nothing drawn yet)
barShown     DWORD 0            ; 1 = the bar is on the screen
barRow       WORD  0            ; screen row of the bar
startTick    DWORD 0            ; GetTickCount at the start
barText      BYTE "[", BAR_WIDTH DUP("-"), "] ",0
percentText  BYTE "%",0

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

    PRINTLN "----- Picture comparison -----"
    PRINT "Carrier bytes:  "
    INVOKE GetCarrierCount, pA
    INVOKE PrintDec32, eax
    INVOKE PrintCrlf
    PRINT "Changed bytes:  "
    INVOKE CountChanged, pA, pB
    INVOKE PrintDec32, eax
    INVOKE PrintCrlf

    INVOKE ComputeMse, pA, pB, ADDR mse
    INVOKE ComputePsnr, ADDR mse, ADDR psnr
    cmp  eax, 1
    je   SamePictures
    PRINT "MSE:            "
    INVOKE PrintFixed, ADDR mse, 4      ; 4 digits after the point
    INVOKE PrintCrlf
    PRINT "PSNR:           "
    INVOKE PrintFixed, ADDR psnr, 2     ; 2 digits after the point
    PRINTLN " dB"
    mov  eax, ERR_OK
    jmp  Cleanup
SamePictures:
    PRINTLN "The images are identical (MSE = 0, PSNR is infinite)."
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

; ------------------------------------------------------------
; ProgressStart (S8.1): called at the start of HideFile and
; ExtractFile. Remembers the start time (GetTickCount = milliseconds
; since Windows started) and forgets any old bar.
; Returns:  nothing, all registers kept
; ------------------------------------------------------------
ProgressStart PROC USES eax ecx edx
    mov  lastPercent, -1                ; nothing drawn yet
    mov  barShown, 0
    INVOKE GetTickCount
    mov  startTick, eax
    cmp  progressOn, 0
    je   Done
    ; GetAsyncKeyState also remembers "ESC was pressed since the last
    ; call" (bit 0). Read it once now, so an old ESC press does not
    ; cancel this new job.
    INVOKE GetAsyncKeyState, VK_ESCAPE
Done:
    ret
ProgressStart ENDP

; ------------------------------------------------------------
; ShowBar (S8.1, used by ProgressStep): the first time, print the
; ESC hint on its own line and remember the row where the bar goes.
; GetConsoleScreenBufferInfo gives the cursor position; it fails if
; the output is not a real console (redirected): then no bar.
; Returns:  nothing, all registers kept; barShown = 1 if we can draw
; ------------------------------------------------------------
ShowBar PROC USES eax ecx edx
    LOCAL info:CONSOLE_SCREEN_BUFFER_INFO, hOut:DWORD
    PRINTLN "Working... press ESC to cancel"
    INVOKE GetStdHandle, STD_OUTPUT_HANDLE
    mov  hOut, eax                      ; (ADDR info below uses EAX)
    INVOKE GetConsoleScreenBufferInfo, hOut, ADDR info
    cmp  eax, 0
    je   Done                           ; not a console: no bar
    mov  ax, info.dwCursorPosition.Y    ; the row just below the hint
    mov  barRow, ax
    mov  barShown, 1
Done:
    ret
ShowBar ENDP

; ------------------------------------------------------------
; DrawProgress (S8.1): draw the bar on its row, for example
;   [#####---------------]  25%
; SetConsoleCursorPosition moves the cursor back to column 0 of
; the bar row, so the new bar is written over the old one.
;   number of '#' = percent * BAR_WIDTH / 100, the rest is '-'
; Receives: percent (0..100)
; Returns:  nothing, all registers kept
; ------------------------------------------------------------
DrawProgress PROC USES eax ebx ecx edx edi, percent:DWORD
    LOCAL pos:COORD
    cmp  barShown, 0
    je   Done                           ; no console to draw on

    mov  pos.X, 0                       ; column 0
    mov  ax, barRow
    mov  pos.Y, ax                      ; the bar row
    INVOKE GetStdHandle, STD_OUTPUT_HANDLE
    INVOKE SetConsoleCursorPosition, eax, pos

    mov  eax, percent
    mov  ebx, BAR_WIDTH
    mul  ebx                            ; EAX = percent * 20 (at most 2000)
    mov  edx, 0                         ; clear EDX before DIV
    mov  ecx, 100
    div  ecx                            ; EAX = number of '#' (0..20)
    mov  ebx, eax                       ; EBX = filled part

    mov  edi, OFFSET barText + 1        ; first character after "["
    cld
    mov  ecx, ebx
    mov  al, '#'
    rep  stosb                          ; filled part
    mov  ecx, BAR_WIDTH
    sub  ecx, ebx
    mov  al, '-'
    rep  stosb                          ; empty part

    INVOKE PrintText, ADDR barText      ; "[#####---------------] "
    INVOKE PrintDecPadded, percent, 3   ; " 25"
    INVOKE PrintText, ADDR percentText  ; "%" (kept as data: % is a macro operator)
Done:
    ret
DrawProgress ENDP

; ------------------------------------------------------------
; ProgressStep (S8.1): EmbedPayload and ExtractPayload call this
; after every payload byte.
;   1. Self-test T15: if testCancelAt > 0 and that many bytes are
;      done, act as if ESC was pressed (no key needed).
;   2. If progressOn = 0 (self-tests, /hide, /extract): nothing
;      more, never waits.
;   3. percent = doneCount * 100 / totalCount. Only when the percent
;      changes: draw the bar, Sleep a tiny bit, check ESC.
; GetAsyncKeyState does not wait for a key (non-blocking): it only
; looks whether ESC is down now (bit 15) or was pressed since the
; last check (bit 0).
; Receives: doneCount (bytes done), totalCount (all bytes, > 0)
; Returns:  EAX = ERR_OK to go on, ERR_CANCELLED to stop
; ------------------------------------------------------------
ProgressStep PROC USES ecx edx, doneCount:DWORD, totalCount:DWORD
    ; ---- 1. simulated cancel for the self-test ----
    cmp  testCancelAt, 0
    je   NoTestCancel
    mov  eax, doneCount
    cmp  eax, testCancelAt
    jae  Cancel                         ; unsigned: enough bytes done
NoTestCancel:
    ; ---- 2. silent mode ----
    cmp  progressOn, 0
    je   GoOn

    ; ---- 3. percent ----
    mov  eax, doneCount
    mov  ecx, 100
    mul  ecx                            ; EDX:EAX = doneCount * 100 (64-bit,
                                        ; so EDX is the high half, not rubbish)
    div  totalCount                     ; EAX = percent 0..100
    cmp  eax, lastPercent
    je   GoOn                           ; same percent: nothing to redraw
    cmp  lastPercent, -1
    jne  Redraw
    INVOKE ShowBar                      ; first time: hint line and bar row
Redraw:
    mov  lastPercent, eax
    INVOKE DrawProgress, eax
    cmp  eax, 100
    jb   NotFull
    cmp  barShown, 0
    je   NotFull
    INVOKE PrintCrlf                    ; 100%: leave the bar line, so the
    mov  barShown, 0                    ; next text starts on a new line
NotFull:
    INVOKE Sleep, PROGRESS_PAUSE_MS     ; tiny pause so small files show the bar
    INVOKE GetAsyncKeyState, VK_ESCAPE
    test ax, 8001h                      ; down now, or pressed since last check?
    jnz  Cancel
GoOn:
    mov  eax, ERR_OK
    ret
Cancel:
    mov  eax, ERR_CANCELLED
    ret
ProgressStep ENDP

; ------------------------------------------------------------
; ProgressEnd (S8.1): called at the end of HideFile and ExtractFile.
; In menu mode: end the bar line and print "Time taken: N ms"
; (GetTickCount now - GetTickCount at the start). After a cancel,
; the ESC key press is still waiting in the console input, so we
; throw it away (FlushConsoleInputBuffer) before the next question.
; Receives: result = the error code of the job
; Returns:  nothing, all registers kept
; ------------------------------------------------------------
ProgressEnd PROC USES eax ecx edx, result:DWORD
    cmp  progressOn, 0
    je   Done                           ; silent mode
    cmp  barShown, 0
    je   NoBar
    INVOKE PrintCrlf                    ; stopped before 100%: leave the bar line
    mov  barShown, 0
NoBar:
    cmp  result, ERR_OK
    je   ShowTime
    cmp  result, ERR_CANCELLED
    jne  Done                           ; other errors: no time line
    INVOKE GetStdHandle, STD_INPUT_HANDLE
    INVOKE FlushConsoleInputBuffer, eax ; forget the ESC key
ShowTime:
    INVOKE GetTickCount
    sub  eax, startTick                 ; milliseconds taken
    PRINT "Time taken: "
    INVOKE PrintDec32, eax
    PRINTLN " ms"
Done:
    ret
ProgressEnd ENDP

END
