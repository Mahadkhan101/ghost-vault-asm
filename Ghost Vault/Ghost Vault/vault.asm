; ============================================================
; vault.asm - the full hide and extract pipeline (S5.2)
;   HideCore / ExtractCore: all the work, on buffers in memory
;                           (the self-tests call these directly)
;   HideFile / ExtractFile: load the files, call the core, save
;   HideFileNamed / ExtractFileTo: the same, with a chosen stored
;                           name / giving back the saved path (menu)
;   FileNamePart, SamePath: small path helpers
;
; Payload plaintext (before encryption):
;   [nameLen 1 byte][name][file bytes][CRC32 of name+file, 4 bytes LE]
;   payloadLen = 1 + nameLen + fileLen + 4
; The whole payload is encrypted with AES-128-CTR:
;   key     = KdfDerive(password, salt)
;   counter = nonce (8 bytes) + 8 zero bytes
; Vault header (VAULTHDR, 56 bytes) goes into carriers 0..447 in
; plain order; the payload goes after it (EmbedPayload).
; ============================================================

INCLUDE ghost.inc

NAME_BUF_SIZE = NAME_MAX + 1        ; name + zero byte

.data
dotFolder    BYTE ".",0
slashText    BYTE "\",0

.code

; ------------------------------------------------------------
; FileNamePart: find the file name at the end of a path, e.g.
; "C:\docs\secret.txt" -> "secret.txt". The name starts after the
; last '\', '/' or ':'. S8.3: REPNE SCASB finds the end of the
; path, then we walk back to the last separator.
; Receives: pPath (zero-terminated)
; Returns:  EAX = address of the first character of the name
;           (points at the zero byte if the path ends with a slash)
; ------------------------------------------------------------
FileNamePart PROC USES ecx edx edi, pPath:PTR BYTE
    ; 1. find the end of the path with SCASB: REPNE SCASB compares AL
    ;    with [EDI] and moves EDI on, until it finds AL (the zero byte)
    mov  edi, pPath
    mov  al, 0                          ; look for the zero byte
    mov  ecx, -1                        ; no length limit (FFFFFFFF)
    cld                                 ; go forward
    repne scasb                         ; EDI = one past the zero byte
    dec  edi                            ; EDI = the zero byte (end of path)
    ; 2. go back from the end to just after the last separator
BackLoop:
    cmp  edi, pPath
    je   Done                           ; at the start: the whole path is the name
    mov  dl, [edi - 1]                  ; the character before EDI
    cmp  dl, '\'
    je   Done
    cmp  dl, '/'
    je   Done
    cmp  dl, ':'
    je   Done
    dec  edi
    jmp  BackLoop
Done:
    mov  eax, edi                       ; EAX = first character of the name
    ret
FileNamePart ENDP

; ------------------------------------------------------------
; SamePath: do two paths name the same file?  Both are turned into
; full paths with GetFullPathName (so "out.bmp" and ".\out.bmp"
; match) and compared without caring about upper/lower case.
; Receives: pPathA, pPathB
; Returns:  EAX = 1 if the same file, 0 if not
; ------------------------------------------------------------
SamePath PROC USES ebx, pPathA:PTR BYTE, pPathB:PTR BYTE
    LOCAL fullA[PATH_SIZE]:BYTE, fullB[PATH_SIZE]:BYTE
    INVOKE GetFullPathName, pPathA, PATH_SIZE, ADDR fullA, NULL
    cmp  eax, 0
    je   Different                      ; could not make a full path
    cmp  eax, PATH_SIZE
    jae  Different                      ; too long for our buffer
    INVOKE GetFullPathName, pPathB, PATH_SIZE, ADDR fullB, NULL
    cmp  eax, 0
    je   Different
    cmp  eax, PATH_SIZE
    jae  Different
    INVOKE lstrcmpi, ADDR fullA, ADDR fullB
    cmp  eax, 0
    jne  Different
    mov  eax, 1                         ; same file
    ret
Different:
    mov  eax, 0
    ret
SamePath ENDP

; ------------------------------------------------------------
; HideCore (S5.2): hide a secret in a new copy of the cover.
;   1. ValidateBmp; name length must be 1..255
;   2. payloadLen = 1 + nameLen + secretLen + 4; it must fit in
;      the capacity (N - 448) / 8, else ERR_TOO_BIG
;   3. build the payload: [nameLen][name][secret][CRC32]
;   4. header: magic, version, payloadLen, random salt and nonce
;   5. key = KdfDerive(password, salt), encrypt the payload (CTR)
;   6. headerCrc = CRC32 of header bytes 0..51
;   7. copy the cover, write the header and the payload into the copy
; Receives: pCover, coverSize, pSecret, secretLen (may be 0),
;           pName (the name only, no folders), pPass, passLen,
;           ppOut = gets the new picture (coverSize bytes, FreeBuf it)
; Returns:  EAX = ERR_OK or an error code (then *ppOut = 0),
;           ERR_CANCELLED if ESC was pressed (S8.1)
; ------------------------------------------------------------
HideCore PROC USES ebx ecx edx esi edi, pCover:PTR BYTE, coverSize:DWORD, pSecret:PTR BYTE, secretLen:DWORD,
                   pName:PTR BYTE, pPass:PTR BYTE, passLen:DWORD, ppOut:PTR DWORD
    LOCAL hdr:VAULTHDR, key[16]:BYTE, counter[16]:BYTE
    LOCAL pPayload:DWORD, payloadLen:DWORD, nameLen:DWORD, pOut:DWORD, seed:DWORD, result:DWORD

    mov  pPayload, 0                    ; nothing allocated yet
    mov  pOut, 0
    mov  ebx, ppOut
    mov  DWORD PTR [ebx], 0

    ; ---- 1. checks ----
    INVOKE ValidateBmp, pCover, coverSize
    cmp  eax, ERR_OK
    jne  Failed
    INVOKE Str_length, pName
    mov  nameLen, eax
    cmp  eax, 0
    je   BadInput                       ; no name
    cmp  eax, NAME_MAX
    ja   BadInput                       ; does not fit in one byte

    ; ---- 2. payload size and capacity ----
    mov  eax, secretLen
    add  eax, nameLen
    jc   TooBig                         ; 32-bit overflow
    add  eax, PAYLOAD_EXTRA
    jc   TooBig
    mov  payloadLen, eax
    INVOKE GetCarrierCount, pCover
    INVOKE GetCapacity, eax             ; EAX = capacity in bytes
    cmp  payloadLen, eax
    ja   TooBig                         ; unsigned compare

    ; ---- 3. build the plaintext payload ----
    INVOKE AllocBuf, payloadLen
    cmp  eax, 0
    je   NoMemory
    mov  pPayload, eax
    mov  edi, eax                       ; EDI = where we write
    mov  eax, nameLen
    mov  [edi], al                      ; [nameLen]
    inc  edi
    mov  esi, pName                     ; [name]
    mov  ecx, nameLen
    cld
    rep  movsb
    mov  esi, pSecret                   ; [file bytes]
    mov  ecx, secretLen
    rep  movsb
    mov  esi, pPayload
    inc  esi                            ; CRC covers name + file
    mov  ecx, nameLen
    add  ecx, secretLen
    INVOKE CalcCrc32, esi, ecx
    mov  [edi], eax                     ; [CRC32], little-endian

    ; ---- 4. header ----
    INVOKE WipeBytes, ADDR hdr, HEADER_SIZE ; all zero: flags, reserved, tag
    mov  hdr.magicValue, VAULT_MAGIC    ; "GVLT" (UNION: DWORD view of magic)
    mov  hdr.version, VAULT_VERSION
    mov  eax, payloadLen
    mov  hdr.payloadLen, eax
    INVOKE MakeSaltNonce, ADDR hdr.salt, ADDR hdr.nonce

    ; ---- 5. key, counter block, encrypt ----
    INVOKE KdfDerive, pPass, passLen, ADDR hdr.salt, ADDR key
    INVOKE WipeBytes, ADDR counter, 16  ; counter = nonce + 8 zero bytes
    lea  esi, hdr.nonce
    lea  edi, counter
    mov  ecx, 8
    rep  movsb
    INVOKE AesCtr, ADDR key, ADDR counter, pPayload, payloadLen
    INVOKE DerivePositionSeed, ADDR key
    mov  seed, eax

    ; ---- 6. header CRC ----
    INVOKE CalcCrc32, ADDR hdr, HDR_CRC_BYTES
    mov  hdr.headerCrc, eax

    ; ---- 7. write everything into a copy of the cover ----
    INVOKE MakeOutputCopy, pCover, coverSize, ADDR pOut
    cmp  eax, ERR_OK
    jne  Failed
    INVOKE EmbedHeader, pOut, ADDR hdr
    INVOKE EmbedPayload, pOut, pPayload, payloadLen, seed
    cmp  eax, ERR_OK
    jne  Failed                         ; ESC (ERR_CANCELLED): the copy is freed
    mov  eax, pOut
    mov  [ebx], eax                     ; give the picture to the caller
    mov  pOut, 0                        ; so the cleanup does not free it
    mov  eax, ERR_OK
    jmp  Cleanup

BadInput:
    mov  eax, ERR_INPUT
    jmp  Failed
TooBig:
    mov  eax, ERR_TOO_BIG
    jmp  Failed
NoMemory:
    mov  eax, ERR_MEMORY
Failed:
Cleanup:
    mov  result, eax                    ; INVOKE ADDR below changes EAX
    INVOKE WipeBytes, pPayload, payloadLen  ; (does nothing if pPayload = 0)
    INVOKE FreeBuf, pPayload
    INVOKE FreeBuf, pOut
    INVOKE WipeBytes, ADDR key, 16
    mov  eax, result
    ret
HideCore ENDP

; ------------------------------------------------------------
; ExtractCore (S5.2): get the hidden file out of a picture in memory.
;   1. ValidateBmp, ExtractHeader (magic, version, header CRC)
;   2. payloadLen must be 6 .. capacity, else ERR_NO_VAULT
;   3. key = KdfDerive(password, stored salt), read and decrypt payload
;   4. nameLen must fit, CRC32 of name+file must match the stored
;      CRC32, else ERR_BAD_PASSWORD (wrong password or damaged)
;   5. name: keep only the file-name part, reject "" and ".."
;      (ERR_BAD_PASSWORD), then copy the file bytes to a new buffer
; Receives: pBmp, bmpSize, pPass, passLen,
;           ppFile = gets the file bytes (FreeBuf it), pFileLen,
;           pName = 256-byte buffer for the name, pCrc = gets the CRC32
; Returns:  EAX = ERR_OK or an error code (then *ppFile = 0),
;           ERR_CANCELLED if ESC was pressed (S8.1)
; ------------------------------------------------------------
ExtractCore PROC USES ebx ecx edx esi edi, pBmp:PTR BYTE, bmpSize:DWORD, pPass:PTR BYTE, passLen:DWORD,
                      ppFile:PTR DWORD, pFileLen:PTR DWORD, pName:PTR BYTE, pCrc:PTR DWORD
    LOCAL hdr:VAULTHDR, key[16]:BYTE, counter[16]:BYTE
    LOCAL pPayload:DWORD, payloadLen:DWORD, nameLen:DWORD, fileLen:DWORD, seed:DWORD, result:DWORD

    mov  pPayload, 0
    mov  payloadLen, 0
    mov  ebx, ppFile                    ; start with "nothing found"
    mov  DWORD PTR [ebx], 0
    mov  ebx, pFileLen
    mov  DWORD PTR [ebx], 0
    mov  ebx, pCrc
    mov  DWORD PTR [ebx], 0
    mov  ebx, pName
    mov  BYTE PTR [ebx], 0

    ; ---- 1. picture and header ----
    INVOKE ValidateBmp, pBmp, bmpSize
    cmp  eax, ERR_OK
    jne  Cleanup
    INVOKE ExtractHeader, pBmp, ADDR hdr
    cmp  eax, ERR_OK
    jne  Cleanup                        ; ERR_NO_VAULT

    ; ---- 2. is payloadLen sane? ----
    mov  eax, hdr.payloadLen
    cmp  eax, PAYLOAD_EXTRA + 1
    jb   NoVault                        ; too short for even a 1-letter name
    mov  payloadLen, eax
    INVOKE GetCarrierCount, pBmp
    INVOKE GetCapacity, eax
    cmp  payloadLen, eax
    ja   NoVault                        ; bigger than the picture can hold

    ; ---- 3. key, read and decrypt ----
    INVOKE KdfDerive, pPass, passLen, ADDR hdr.salt, ADDR key
    INVOKE DerivePositionSeed, ADDR key
    mov  seed, eax
    INVOKE AllocBuf, payloadLen
    cmp  eax, 0
    je   NoMemory
    mov  pPayload, eax
    INVOKE ExtractPayload, pBmp, pPayload, payloadLen, seed
    cmp  eax, ERR_OK
    jne  Cleanup                        ; ESC (ERR_CANCELLED)
    INVOKE WipeBytes, ADDR counter, 16  ; counter = nonce + 8 zero bytes
    lea  esi, hdr.nonce
    lea  edi, counter
    mov  ecx, 8
    cld
    rep  movsb
    INVOKE AesCtr, ADDR key, ADDR counter, pPayload, payloadLen

    ; ---- 4. lengths and CRC ----
    mov  esi, pPayload
    movzx eax, BYTE PTR [esi]           ; nameLen
    mov  nameLen, eax
    cmp  eax, 0
    je   BadData                        ; a name must have at least 1 letter
    add  eax, PAYLOAD_EXTRA
    cmp  eax, payloadLen
    ja   BadData                        ; name longer than the payload
    mov  ecx, payloadLen
    sub  ecx, eax
    mov  fileLen, ecx                   ; fileLen = payloadLen - nameLen - 5

    inc  esi                            ; ESI = name
    mov  ecx, nameLen
    add  ecx, fileLen
    INVOKE CalcCrc32, esi, ecx          ; CRC of name + file
    mov  edi, pPayload
    add  edi, payloadLen
    cmp  eax, [edi - 4]                 ; stored CRC = last 4 bytes
    jne  BadData                        ; wrong password or damaged
    mov  ebx, eax                       ; EBX = CRC (kept for later)

    ; ---- 5. the name: copy, check, keep the file-name part ----
    mov  edi, pName
    mov  ecx, nameLen
NameLoop:
    mov  al, [esi]
    cmp  al, 0
    je   BadData                        ; a zero byte inside the name
    mov  [edi], al
    inc  esi
    inc  edi
    loop NameLoop
    mov  BYTE PTR [edi], 0
    INVOKE FileNamePart, pName          ; EAX = name without folders
    cmp  eax, pName
    je   NameAtStart
    INVOKE Str_copy, eax, pName         ; move it to the front (safe: forward copy)
NameAtStart:
    mov  edi, pName
    cmp  BYTE PTR [edi], 0
    je   BadData                        ; empty name
DotLoop:
    mov  al, [edi]
    cmp  al, 0
    je   NameOk
    cmp  al, '.'
    jne  NextChar
    cmp  BYTE PTR [edi + 1], '.'
    je   BadData                        ; ".." is not allowed
NextChar:
    inc  edi
    jmp  DotLoop
NameOk:

    ; file bytes start after [nameLen][name]
    INVOKE AllocBuf, fileLen
    cmp  eax, 0
    je   NoMemory
    mov  edi, eax
    mov  edx, pFileLen
    mov  ecx, fileLen
    mov  [edx], ecx
    mov  edx, ppFile
    mov  [edx], eax
    mov  esi, pPayload
    inc  esi
    add  esi, nameLen                   ; ESI = file bytes
    rep  movsb
    mov  edx, pCrc
    mov  [edx], ebx
    mov  eax, ERR_OK
    jmp  Cleanup

NoVault:
    mov  eax, ERR_NO_VAULT
    jmp  Cleanup
NoMemory:
    mov  eax, ERR_MEMORY
    jmp  Cleanup
BadData:
    mov  ebx, pName                     ; give back no name
    mov  BYTE PTR [ebx], 0
    mov  eax, ERR_BAD_PASSWORD
Cleanup:
    mov  result, eax
    INVOKE WipeBytes, pPayload, payloadLen  ; decrypted data
    INVOKE FreeBuf, pPayload
    INVOKE WipeBytes, ADDR key, 16
    mov  eax, result
    ret
ExtractCore ENDP

; ------------------------------------------------------------
; HideFile (S5.2): hide the file secretPath in coverPath and save
; the result as outPath. The name stored with the data is the
; file-name part of secretPath. All the work is done by
; HideFileNamed below; this is the short form used by /hide and
; the self-tests.
; Receives / Returns: as HideFileNamed, without pStoredName
; ------------------------------------------------------------
HideFile PROC, pSecretPath:PTR BYTE, pCoverPath:PTR BYTE, pOutPath:PTR BYTE, pPass:PTR BYTE,
                pPayloadLen:PTR DWORD, pFileCrc:PTR DWORD
    INVOKE FileNamePart, pSecretPath    ; EAX = "secret.txt" part of the path
    INVOKE HideFileNamed, pSecretPath, eax, pCoverPath, pOutPath, pPass, pPayloadLen, pFileCrc
    ret
HideFile ENDP

; ------------------------------------------------------------
; HideFileNamed (menu 1): hide the file secretPath in coverPath
; and save the result as outPath, storing pStoredName as the file's
; name (the menu uses "message.txt" for a Notepad message, whose
; real file is a temp file). The cover file is never changed.
; Refuses (ERR_INPUT) if outPath is the cover or the secret file.
; S8.1: ProgressStart/ProgressEnd around the work (bar and time in
; menu mode). The new picture is built in memory and saved only
; after the LAST bit, so an ESC cancel never leaves a half-written
; output file (and SaveFile deletes its file if a write fails).
; Receives: pSecretPath, pStoredName (name only, no folders),
;           pCoverPath, pOutPath, pPass (zero-terminated),
;           pPayloadLen, pFileCrc = DWORDs that get the payload size and
;           the CRC32 of the file bytes (for the catalog); 0 = not wanted
; Returns:  EAX = ERR_OK or an error code (the caller prints it)
; ------------------------------------------------------------
HideFileNamed PROC USES ebx ecx, pSecretPath:PTR BYTE, pStoredName:PTR BYTE, pCoverPath:PTR BYTE,
                pOutPath:PTR BYTE, pPass:PTR BYTE, pPayloadLen:PTR DWORD, pFileCrc:PTR DWORD
    LOCAL pCover:DWORD, coverSize:DWORD, pSecret:DWORD, secretLen:DWORD
    LOCAL pOut:DWORD, passLen:DWORD, pName:DWORD, result:DWORD
    mov  pCover, 0
    mov  pSecret, 0
    mov  secretLen, 0
    mov  pOut, 0
    INVOKE ProgressStart                ; S8.1: start time

    ; never overwrite the cover or the secret
    INVOKE SamePath, pCoverPath, pOutPath
    cmp  eax, 1
    je   BadInput
    INVOKE SamePath, pSecretPath, pOutPath
    cmp  eax, 1
    je   BadInput

    INVOKE LoadFile, pCoverPath, ADDR pCover, ADDR coverSize
    cmp  eax, ERR_OK
    jne  Cleanup
    INVOKE LoadFile, pSecretPath, ADDR pSecret, ADDR secretLen
    cmp  eax, ERR_OK
    jne  Cleanup

    INVOKE Str_length, pPass
    mov  passLen, eax
    mov  eax, pStoredName               ; the name stored with the data
    mov  pName, eax
    INVOKE HideCore, pCover, coverSize, pSecret, secretLen, pName, pPass, passLen, ADDR pOut
    cmp  eax, ERR_OK
    jne  Cleanup
    INVOKE SaveFile, pOutPath, pOut, coverSize
    cmp  eax, ERR_OK
    jne  Cleanup

    ; "Hidden:    name (n bytes)"
    PRINT "Hidden:    "
    INVOKE PrintText, pName
    PRINT " ("
    INVOKE PrintDec32, secretLen
    PRINTLN " bytes)"
    ; "Payload:   p of c bytes capacity"
    INVOKE Str_length, pName
    add  eax, secretLen
    add  eax, PAYLOAD_EXTRA
    mov  ebx, pPayloadLen               ; give it to the caller if wanted
    cmp  ebx, 0
    je   NoLenWanted
    mov  [ebx], eax
NoLenWanted:
    PRINT "Payload:   "
    INVOKE PrintDec32, eax
    PRINT " of "
    INVOKE GetCarrierCount, pCover
    INVOKE GetCapacity, eax
    INVOKE PrintDec32, eax
    PRINTLN " bytes capacity"
    ; "Saved:     out.bmp"
    PRINT "Saved:     "
    INVOKE PrintText, pOutPath
    INVOKE PrintCrlf
    mov  ebx, pFileCrc                  ; CRC32 of the file bytes, if wanted
    cmp  ebx, 0
    je   NoCrcWanted
    INVOKE CalcCrc32, pSecret, secretLen
    mov  [ebx], eax
NoCrcWanted:
    mov  eax, ERR_OK
    jmp  Cleanup

BadInput:
    mov  eax, ERR_INPUT
Cleanup:
    mov  result, eax
    INVOKE WipeBytes, pSecret, secretLen    ; the secret in plain text
    INVOKE FreeBuf, pSecret
    INVOKE FreeBuf, pCover
    INVOKE FreeBuf, pOut
    INVOKE ProgressEnd, result          ; S8.1: time taken
    mov  eax, result
    ret
HideFileNamed ENDP

; ------------------------------------------------------------
; ExtractFile (S5.2): the short form used by /extract and the
; self-tests: ExtractFileTo without asking for the saved path.
; Receives / Returns: as ExtractFileTo, without pSavedPath
; ------------------------------------------------------------
ExtractFile PROC, pStegoPath:PTR BYTE, pOutFolder:PTR BYTE, pPass:PTR BYTE
    INVOKE ExtractFileTo, pStegoPath, pOutFolder, pPass, 0
    ret
ExtractFile ENDP

; ------------------------------------------------------------
; ExtractFileTo (menu 2): get the hidden file out of stegoPath
; and save it in outFolder under its stored name.
; On success the full path of the saved file is copied to
; pSavedPath (if it is not 0), so the menu can open it. No file is made
; if anything is wrong (wrong password, damaged data, ESC, ...).
; S8.1: ProgressStart/ProgressEnd as in HideFile. The file is saved
; only after all payload bits were read, so ESC leaves no file.
; Receives: pStegoPath, pOutFolder ("" = current folder), pPass,
;           pSavedPath = PATH_SIZE buffer for the saved path, or 0
; Returns:  EAX = ERR_OK or an error code (the caller prints it)
; ------------------------------------------------------------
ExtractFileTo PROC USES ebx ecx edi, pStegoPath:PTR BYTE, pOutFolder:PTR BYTE, pPass:PTR BYTE,
                pSavedPath:PTR BYTE
    LOCAL pBmp:DWORD, bmpSize:DWORD, pFile:DWORD, fileLen:DWORD, crc:DWORD
    LOCAL passLen:DWORD, folderLen:DWORD, result:DWORD
    LOCAL nameBuf[NAME_BUF_SIZE]:BYTE, outPath[PATH_SIZE]:BYTE
    mov  pBmp, 0
    mov  pFile, 0
    mov  fileLen, 0
    INVOKE ProgressStart                ; S8.1: start time

    INVOKE LoadFile, pStegoPath, ADDR pBmp, ADDR bmpSize
    cmp  eax, ERR_OK
    jne  Cleanup
    INVOKE Str_length, pPass
    mov  passLen, eax
    INVOKE ExtractCore, pBmp, bmpSize, pPass, passLen, ADDR pFile, ADDR fileLen, ADDR nameBuf, ADDR crc
    cmp  eax, ERR_OK
    jne  Cleanup

    ; ---- outPath = folder + "\" + name ----
    mov  ebx, pOutFolder
    INVOKE Str_length, ebx
    cmp  eax, 0
    jne  HaveFolder
    mov  ebx, OFFSET dotFolder          ; no folder given: current folder
    mov  eax, 1
HaveFolder:
    mov  folderLen, eax
    INVOKE Str_length, ADDR nameBuf     ; folder + "\" + name + zero must fit
    add  eax, folderLen
    add  eax, 2
    cmp  eax, PATH_SIZE
    ja   BadInput
    INVOKE Str_copy, ebx, ADDR outPath
    lea  edi, outPath
    add  edi, folderLen
    mov  al, [edi - 1]                  ; last character of the folder
    cmp  al, '\'
    je   AddName
    cmp  al, '/'
    je   AddName
    mov  BYTE PTR [edi], '\'
    inc  edi
AddName:
    INVOKE Str_copy, ADDR nameBuf, edi

    INVOKE SaveFile, ADDR outPath, pFile, fileLen
    cmp  eax, ERR_OK
    jne  Cleanup

    PRINT "Extracted: "
    INVOKE PrintText, ADDR outPath
    INVOKE PrintCrlf
    PRINT "Size:      "
    INVOKE PrintDec32, fileLen
    PRINTLN " bytes"
    PRINT "CRC32:     "
    INVOKE CalcCrc32, pFile, fileLen    ; CRC of the file alone, so it can be
    INVOKE PrintHex32, eax              ; checked with any other CRC32 tool
    INVOKE PrintCrlf
    cmp  pSavedPath, 0
    je   NoPathWanted
    INVOKE Str_copy, ADDR outPath, pSavedPath   ; tell the caller where it is
NoPathWanted:
    mov  eax, ERR_OK
    jmp  Cleanup

BadInput:
    mov  eax, ERR_INPUT
Cleanup:
    mov  result, eax
    INVOKE WipeBytes, pFile, fileLen    ; the secret in plain text
    INVOKE FreeBuf, pFile
    INVOKE FreeBuf, pBmp
    INVOKE ProgressEnd, result          ; S8.1: time taken
    mov  eax, result
    ret
ExtractFileTo ENDP

END
