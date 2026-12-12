; ============================================================
; ghost.inc - shared include file for every Ghost-Vault module
; Every .asm file starts with:  INCLUDE ghost.inc
; It brings in Irvine32, our constants, error codes and the
; PROTO line of every procedure (all STDCALL, called with INVOKE).
; ============================================================

INCLUDE Irvine32.inc

; ---------- Constants ----------
HEADER_SIZE = 56            ; vault header size in bytes (stored in carriers 0..447)

DEBUG EQU 1                 ; 1 = print extra debug output, 0 = final build
                            ; use it like:  IF DEBUG ... ENDIF

PATH_SIZE = 260             ; bytes for one file path (Windows MAX_PATH)

; ---------- Error codes (returned in EAX, 0 = success) ----------
ERR_OK            EQU 0     ; success
ERR_FILE          EQU 1     ; could not open or read file
ERR_NOT_BMP       EQU 2     ; not a valid BMP
ERR_UNSUPPORTED   EQU 3     ; unsupported BMP (not 24-bit, compressed or top-down)
ERR_TOO_BIG       EQU 4     ; secret too big for this picture
ERR_NO_VAULT      EQU 5     ; no Ghost-Vault data found
ERR_BAD_PASSWORD  EQU 6     ; wrong password or damaged data
ERR_WRITE         EQU 7     ; write failed
ERR_MEMORY        EQU 8     ; out of memory
ERR_CANCELLED     EQU 9     ; cancelled by user (ESC)
ERR_CATALOG_FULL  EQU 10    ; catalog full
ERR_INPUT         EQU 11    ; invalid input
ERR_LAST          EQU 11    ; highest error code (size of the message table - 1)

; ---------- Windows functions missing from Irvine's SmallWin.inc ----------
INVALID_FILE_SIZE = 0FFFFFFFFh      ; GetFileSize returns this on error
GetFileSize PROTO, hFile:DWORD, lpFileSizeHigh:PTR DWORD    ; returns size in EAX
DeleteFile  EQU <DeleteFileA>
DeleteFile  PROTO, lpFileName:PTR BYTE                      ; EAX = 0 on failure

; ---------- Procedure prototypes ----------
; These are only declarations. The procedures are written in later steps.
; Unless marked "returns value", a procedure returns an error code in EAX.

; ----- util.asm -----
LoadFile        PROTO, pPath:PTR BYTE, ppBuf:PTR DWORD, pSize:PTR DWORD
SaveFile        PROTO, pPath:PTR BYTE, pBuf:PTR BYTE, bufSize:DWORD
FreeBuf         PROTO, pBuf:PTR BYTE
ReadPassword    PROTO, pBuf:PTR BYTE, maxLen:DWORD, pLen:PTR DWORD
ShowError       PROTO, errCode:DWORD                    ; prints "Error N: message"
GetErrorText    PROTO, errCode:DWORD                    ; returns value: address of the message
ParseChoice     PROTO, pText:PTR BYTE, textLen:DWORD, maxChoice:DWORD ; returns value: 0..maxChoice, or -1 if invalid
; Print helpers. They use WriteFile, so the text also appears when the
; output is redirected to a file (Irvine's WriteString only works on a
; real console window). All of them keep every register unchanged.
PrintText       PROTO, pText:PTR BYTE                   ; zero-terminated text
PrintCrlf       PROTO                                   ; new line
PrintHex32      PROTO, value:DWORD                      ; 8 hex digits
PrintDec32      PROTO, value:DWORD                      ; unsigned decimal
; Command line: copy the next word (or "quoted text") into pArg.
NextArg         PROTO, pCmd:PTR BYTE, pArg:PTR BYTE, argMax:DWORD ; returns value: pointer after the word, or 0 if none

; ----- bmp.asm -----
ValidateBmp     PROTO, pBmp:PTR BYTE, fileSize:DWORD
GetStride       PROTO, imgWidth:DWORD                   ; returns value: row stride
CarrierOffset   PROTO, pBmp:PTR BYTE, index:DWORD       ; returns value: byte offset in file
MakeOutputCopy  PROTO, pSrc:PTR BYTE, fileSize:DWORD, ppCopy:PTR DWORD

; ----- stego.asm -----
EmbedBit        PROTO, pBmp:PTR BYTE, index:DWORD, bitVal:DWORD
ExtractBit      PROTO, pBmp:PTR BYTE, index:DWORD       ; returns value: 0 or 1
EmbedHeader     PROTO, pBmp:PTR BYTE, pHdr:PTR BYTE     ; 56 bytes into carriers 0..447
ExtractHeader   PROTO, pBmp:PTR BYTE, pHdr:PTR BYTE     ; checks magic and header CRC
LcgNext         PROTO, pState:PTR DWORD                 ; returns value: new state
EmbedPayload    PROTO, pBmp:PTR BYTE, pData:PTR BYTE, dataLen:DWORD, seed:DWORD
ExtractPayload  PROTO, pBmp:PTR BYTE, pData:PTR BYTE, dataLen:DWORD, seed:DWORD

; ----- report.asm -----
CountChanged    PROTO, pBmpA:PTR BYTE, pBmpB:PTR BYTE   ; returns value: changed byte count
ComputeMse      PROTO, pBmpA:PTR BYTE, pBmpB:PTR BYTE, pMse:PTR REAL8
ComputePsnr     PROTO, pMse:PTR REAL8, pPsnr:PTR REAL8
DrawProgress    PROTO, doneCount:DWORD, totalCount:DWORD

; ----- crc.asm -----
BuildCrcTable   PROTO
; Note: the name "Crc32" cannot be used because CRC32 is also an x86
; instruction and MASM ignores upper/lower case in names.
CalcCrc32       PROTO, pBuf:PTR BYTE, bufLen:DWORD      ; returns value: CRC32

; ----- aes.asm -----
KeyExpansion128 PROTO, pKey:PTR BYTE, pRoundKeys:PTR BYTE   ; 16-byte key -> 176 bytes
AesEncryptBlock PROTO, pRoundKeys:PTR BYTE, pIn:PTR BYTE, pOut:PTR BYTE
AesCtr          PROTO, pKey:PTR BYTE, pCounter:PTR BYTE, pBuf:PTR BYTE, bufLen:DWORD ; in place

; ----- kdf.asm -----
KdfDerive       PROTO, pPass:PTR BYTE, passLen:DWORD, pSalt:PTR BYTE, pKeyOut:PTR BYTE, pSeedOut:PTR DWORD
MakeSaltNonce   PROTO, pSalt:PTR BYTE, pNonce:PTR BYTE

; ----- catalog.asm -----
CatAdd          PROTO, pLabel:PTR BYTE, pPicPath:PTR BYTE, secretSize:DWORD
CatList         PROTO
CatRemove       PROTO, index:DWORD
QuickSort       PROTO, lowIdx:SDWORD, highIdx:SDWORD, sortKey:DWORD ; key 0=label 1=size 2=date
BinarySearch    PROTO, pLabel:PTR BYTE                  ; returns value: index, or -1 if not found
CatSave         PROTO                                   ; always uses vault.cat
CatLoad         PROTO

; ----- selftest.asm -----
RunAllTests     PROTO
