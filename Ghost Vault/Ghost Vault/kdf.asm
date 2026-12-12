; ============================================================
; kdf.asm - random salt/nonce and turning a password into a key
;   S4.3: InitRandom, MakeSaltNonce
;   S5.1: KdfDerive (KDF v1), DerivePositionSeed
;
; Note for the viva: Irvine's Random32 is a simple generator with
; a 32-bit seed. It is fine for a salt and nonce in a course
; project (they only have to be different each time, not secret),
; but it is not a cryptographic random number generator.
; ============================================================

INCLUDE ghost.inc

SALT_SIZE  = 16
NONCE_SIZE = 8
KDF_ROUNDS = 4096

.data
positionText BYTE "GVLT-POSITIONS!!"   ; exactly 16 bytes, no zero byte

.code

; ------------------------------------------------------------
; InitRandom (S4.3): seed Irvine's random generator ONCE, at the
; start of the program. Randomize uses the time of day; to mix in
; the CPU clock as well, RDTSC (cycles since power-on) decides how
; many random numbers we throw away (0..1023), so two runs in the
; same millisecond still start at different places.
; Returns:  EAX = ERR_OK
; ------------------------------------------------------------
InitRandom PROC USES ecx edx
    call Randomize                      ; seed from the clock
    rdtsc                               ; EDX:EAX = CPU cycle counter
    and  eax, 3FFh                      ; keep the low 10 bits: 0..1023
    mov  ecx, eax
    jecxz Done
SkipLoop:
    call Random32                       ; throw one number away
    loop SkipLoop
Done:
    mov  eax, ERR_OK
    ret
InitRandom ENDP

; ------------------------------------------------------------
; MakeSaltNonce (S4.3): fill a 16-byte salt and an 8-byte nonce
; with random bytes: RandomRange(256) gives 0..255 for each byte.
; InitRandom must have been called once before.
; Receives: pSalt (16 bytes), pNonce (8 bytes)
; Returns:  EAX = ERR_OK
; ------------------------------------------------------------
MakeSaltNonce PROC USES ecx edi, pSalt:PTR BYTE, pNonce:PTR BYTE
    mov  edi, pSalt
    mov  ecx, SALT_SIZE
SaltLoop:
    mov  eax, 256                       ; RandomRange: EAX = range
    call RandomRange                    ; EAX = 0..255
    mov  [edi], al
    inc  edi
    loop SaltLoop

    mov  edi, pNonce
    mov  ecx, NONCE_SIZE
NonceLoop:
    mov  eax, 256
    call RandomRange
    mov  [edi], al
    inc  edi
    loop NonceLoop
    mov  eax, ERR_OK
    ret
MakeSaltNonce ENDP

; ------------------------------------------------------------
; FoldByte (S5.1 helper): mix one password or salt byte into H.
;   j = index MOD 16
;   H[j] = ROL(H[j] XOR value, 3) + index      (all as bytes)
; Receives: pH = 16 bytes, index = i (0, 1, 2, ...), value = the byte
; ------------------------------------------------------------
FoldByte PROC USES eax ebx esi, pH:PTR BYTE, index:DWORD, value:DWORD
    mov  esi, pH
    mov  ebx, index
    and  ebx, 15                        ; j = i MOD 16
    mov  al, [esi + ebx]                ; H[j]
    xor  al, BYTE PTR value             ; XOR the byte (low byte of the DWORD)
    rol  al, 3                          ; rotate left 3 bits
    add  al, BYTE PTR index             ; + i (low byte, so it wraps at 256)
    mov  [esi + ebx], al
    ret
FoldByte ENDP

; ------------------------------------------------------------
; KdfDerive (S5.1): KDF v1, password + salt -> 16-byte AES key.
;   1. H = 16 zero bytes
;   2. fold every password byte, then every salt byte, into H
;      with FoldByte (i counts on from the password into the salt)
;   3. 4096 times:  H = AES(key = H, block = H) XOR H
;   4. key = H
; The 4096 rounds make every password guess cost 4096 AES runs.
; Receives: pPass, passLen (may be 0), pSalt (16 bytes),
;           pKeyOut (16 bytes)
; Returns:  EAX = ERR_OK
; ------------------------------------------------------------
KdfDerive PROC USES ebx ecx edx esi edi, pPass:PTR BYTE, passLen:DWORD, pSalt:PTR BYTE, pKeyOut:PTR BYTE
    LOCAL h[16]:BYTE, roundKeys[176]:BYTE, block[16]:BYTE

    ; 1. H = 0
    lea  edi, h                         ; EDI = H for the whole procedure
    mov  ecx, 16
    mov  al, 0
    cld
    rep  stosb
    lea  edi, h                         ; (STOSB moved EDI on)

    ; 2. fold the password, then the salt
    mov  ebx, 0                         ; EBX = i
    mov  esi, pPass
    mov  ecx, passLen
    jecxz SaltPart
PassLoop:
    movzx edx, BYTE PTR [esi]
    INVOKE FoldByte, edi, ebx, edx
    inc  esi
    inc  ebx
    loop PassLoop
SaltPart:
    mov  esi, pSalt
    mov  ecx, SALT_SIZE
SaltLoop:
    movzx edx, BYTE PTR [esi]
    INVOKE FoldByte, edi, ebx, edx
    inc  esi
    inc  ebx
    loop SaltLoop

    ; 3. H = AES_H(H) XOR H, 4096 times
    mov  ecx, KDF_ROUNDS
RoundLoop:
    INVOKE KeyExpansion128, edi, ADDR roundKeys     ; key = H
    INVOKE AesEncryptBlock, ADDR roundKeys, edi, ADDR block ; block = AES(H)
    mov  edx, 0
XorLoop:
    mov  al, block[edx]
    xor  [edi + edx], al                ; H = block XOR H
    inc  edx
    cmp  edx, 16
    jb   XorLoop
    dec  ecx                            ; (the loop body is too long for LOOP)
    jnz  RoundLoop

    ; 4. key = H
    mov  esi, edi
    mov  edi, pKeyOut
    mov  ecx, 16
    rep  movsb

    ; wipe H, the round keys and the block from the stack
    lea  edi, h
    mov  ecx, 16
    mov  al, 0
    rep  stosb
    lea  edi, roundKeys
    mov  ecx, 176
    rep  stosb
    lea  edi, block
    mov  ecx, 16
    rep  stosb
    mov  eax, ERR_OK
    ret
KdfDerive ENDP

; ------------------------------------------------------------
; DerivePositionSeed (S5.1): a 32-bit seed for the scatter LCG,
; made from the key so a different password gives different
; positions:  AES(key, "GVLT-POSITIONS!!"), first 4 bytes read as
; a little-endian DWORD.
; Receives: pKey = 16-byte key from KdfDerive
; Returns:  EAX = the seed
; ------------------------------------------------------------
DerivePositionSeed PROC USES ecx edi, pKey:PTR BYTE
    LOCAL roundKeys[176]:BYTE, block[16]:BYTE
    INVOKE KeyExpansion128, pKey, ADDR roundKeys
    INVOKE AesEncryptBlock, ADDR roundKeys, ADDR positionText, ADDR block
    lea  edi, roundKeys                 ; wipe the round keys
    mov  ecx, 176
    mov  al, 0
    cld
    rep  stosb
    mov  eax, DWORD PTR block           ; bytes 0..3, little-endian
    ret
DerivePositionSeed ENDP

END
