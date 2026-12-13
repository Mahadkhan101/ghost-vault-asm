; ============================================================
; selftest.asm - known-answer self-tests
;   RunAllTests: runs every test, prints PASS or FAIL for each
;                and a summary. Menu choice 6 and the command
;                line option /selftest both call it.
; Tests never wait for a key press.
; S8.2: CHECK macro (result in EAX = expected code), PRINT/PRINTLN
;       macros from ghost.inc, IF DEBUG / ELSE / ENDIF debug output.
; ============================================================

INCLUDE ghost.inc

.data
passCount  DWORD 0                  ; tests passed in this run
failCount  DWORD 0                  ; tests failed in this run

passText   BYTE ": PASS",0
failText   BYTE ": FAIL",0
expectText BYTE "      expected ",0
gotText    BYTE ", got ",0
gotText2   BYTE "      got      ",0

; ----- S1.2: CRC32 -----
crcInput   BYTE "123456789"             ; no zero byte: we pass the length
crcA       BYTE "a"
t5Name     BYTE "T5  CRC32(",22h,"123456789",22h,") = CBF43926",0
crcAName   BYTE "    CRC32(",22h,"a",22h,") = E8B7BE43",0
crcEmptyName BYTE "    CRC32 of empty buffer = 00000000",0

; ----- S1.3: files -----
tmpFileName  BYTE "gv_selftest.tmp",0         ; made and deleted by the test
missingName  BYTE "gv_no_such_file.tmp",0     ; must NOT exist
testData     BYTE 256 DUP(0)                  ; filled with 0,1,2..255
loadedPtr    DWORD 0                          ; buffer from LoadFile
loadedSize   DWORD 0
saveName     BYTE "    SaveFile 256-byte test file returns OK",0
loadName     BYTE "    LoadFile test file returns OK",0
sizeName     BYTE "    Loaded size is 256",0
sameName     BYTE "    Loaded bytes equal saved bytes",0
emptyName    BYTE "    Save and load an empty file, size 0",0
missingTest  BYTE "    LoadFile of a missing file returns ERR_FILE (1)",0

; ----- S1.4: error table and menu input -----
err1Text     BYTE "Could not open or read the file",0   ; must match row 1
err11Text    BYTE "Invalid input",0                     ; must match row 11
unknownText  BYTE "Unknown error",0
allRowsName  BYTE "    Error codes 0..13 all have a message",0
row1Name     BYTE "    Error text for code 1 is correct",0
row11Name    BYTE "    Error text for code 11 is correct",0
unknownName  BYTE "    Error codes 14 and FFFFFFFF give ",22h,"Unknown error",22h,0

in0     BYTE "0"
in7     BYTE "7"
in8     BYTE "8"
inA     BYTE "a"
in12    BYTE "12"
inSp1   BYTE " 1"
inMinus BYTE "-1"
inSlash BYTE "/"                ; the character just below '0'
inColon BYTE ":"                ; the character just above '9'
pc0Name     BYTE "    ParseChoice(",22h,"0",22h,") = 0",0
pc7Name     BYTE "    ParseChoice(",22h,"7",22h,") = 7",0
pc8Name     BYTE "    ParseChoice(",22h,"8",22h,") = invalid",0
pcAName     BYTE "    ParseChoice(",22h,"a",22h,") = invalid",0
pc12Name    BYTE "    ParseChoice(",22h,"12",22h,") = invalid",0
pcEmptyName BYTE "    ParseChoice(empty) = invalid",0
pcSp1Name   BYTE "    ParseChoice(",22h," 1",22h,") = invalid",0
pcMinusName BYTE "    ParseChoice(",22h,"-1",22h,") = invalid",0
pcSlashName BYTE "    ParseChoice(",22h,"/",22h,") = invalid",0
pcColonName BYTE "    ParseChoice(",22h,":",22h,") = invalid",0

; ----- S2.1: BMP checks (T7) -----
; Test pictures are built in memory by MakeTestBmp, so the test
; does not depend on files or on the working folder.
TEST_BMP_MAX = 98304                          ; biggest test picture: 54 + 24*3930 = 94374 bytes
.data?                                        ; not stored in the .exe, only reserved
catSnap      BYTE 4 * SIZEOF CATENTRY DUP(?)  ; T14: the 4 entries before saving
catGood      BYTE 8 + 4 * SIZEOF CATENTRY + 1 DUP(?)  ; T14: the good saved file
catWork      BYTE 8 + 4 * SIZEOF CATENTRY + 1 DUP(?)  ; T14: a copy we damage
testBmp      BYTE TEST_BMP_MAX DUP(?)
.data
testBmpSize  DWORD 0                          ; file size from MakeTestBmp
t7w1Name     BYTE "T7  width 1, 24-bit, height 3 accepted",0
t7w5Name     BYTE "T7  width 5, 24-bit, height 3 accepted",0
t7w7Name     BYTE "T7  width 7, 24-bit, height 3 accepted",0
t7w8Name     BYTE "T7  width 8, 24-bit, height 3 accepted",0
t7NotBmName  BYTE "T7  not 'BM' rejected with error 2",0
t7SmallName  BYTE "T7  file under 54 bytes rejected with error 2",0
t7HdrName    BYTE "T7  info header size 12 rejected with error 2",0
t7ZeroWName  BYTE "T7  width 0 rejected with error 2",0
t7ZeroHName  BYTE "T7  height 0 rejected with error 2",0
t7Bits8Name  BYTE "T7  8-bit picture rejected with error 3",0
t7ComprName  BYTE "T7  compressed picture rejected with error 3",0
t7TopName    BYTE "T7  negative height (top-down) rejected with error 3",0
t7TruncName  BYTE "T7  truncated picture (1 byte short) rejected with error 2",0
stride1Name  BYTE "    GetStride(1) = 4",0
stride5Name  BYTE "    GetStride(5) = 16",0
stride7Name  BYTE "    GetStride(7) = 24",0
stride8Name  BYTE "    GetStride(8) = 24",0
carr5Name    BYTE "    carriers of 5 x 3 picture = 45",0
carr8Name    BYTE "    carriers of 8 x 3 picture = 72",0
cap45Name    BYTE "    GetCapacity(45) = 0",0
cap448Name   BYTE "    GetCapacity(448) = 0",0
cap456Name   BYTE "    GetCapacity(456) = 1",0
cap9216Name  BYTE "    GetCapacity(9216) = 1096 (64 x 48 picture)",0

; ----- S2.3: carrier offsets and output copy -----
; Test pictures start their pixels at bfOffBits = 54.
w5c0Name     BYTE "    width 5: carrier 0  -> offset 54 (bfOffBits+0)",0
w5c14Name    BYTE "    width 5: carrier 14 -> offset 68 (bfOffBits+14)",0
w5c15Name    BYTE "    width 5: carrier 15 -> offset 70 (bfOffBits+16)",0
w5c44Name    BYTE "    width 5: carrier 44 (last) -> offset 100 (bfOffBits+46)",0
w7c20Name    BYTE "    width 7: carrier 20 -> offset 74 (bfOffBits+20)",0
w7c21Name    BYTE "    width 7: carrier 21 -> offset 78 (bfOffBits+24)",0
w7c62Name    BYTE "    width 7: carrier 62 (last) -> offset 122 (bfOffBits+68)",0
w8c24Name    BYTE "    width 8: carrier 24 -> offset 78 (no padding)",0
copyOkName   BYTE "    MakeOutputCopy returns OK",0
copyNewName  BYTE "    the copy is a different buffer",0
copySameName BYTE "    the copy equals the original (126 bytes)",0
copyPtr      DWORD 0

; ----- S2.2: AES tables and key expansion (T2) -----
EXTERN sbox:BYTE                              ; PUBLIC in aes.asm
aesKey       BYTE 02Bh,07Eh,015h,016h,028h,0AEh,0D2h,0A6h  ; FIPS-197 / NIST key
             BYTE 0ABh,0F7h,015h,088h,009h,0CFh,04Fh,03Ch
sboxRow0     BYTE 063h,07Ch,077h,07Bh,0F2h,06Bh,06Fh,0C5h  ; S-box first row (typed
             BYTE 030h,001h,067h,02Bh,0FEh,0D7h,0ABh,076h  ; from FIPS-197 Figure 7)
words4to7    BYTE 0A0h,0FAh,0FEh,017h, 088h,054h,02Ch,0B1h ; FIPS-197 Appendix A.1
             BYTE 023h,0A3h,039h,039h, 02Ah,06Ch,076h,005h
words40to43  BYTE 0D0h,014h,0F9h,0A8h, 0C9h,0EEh,025h,089h
             BYTE 0E1h,03Fh,00Ch,0C8h, 0B6h,063h,00Ch,0A6h
roundKeys    BYTE 176 DUP(0)                  ; 11 round keys of 16 bytes
t2Sbox00Name BYTE "T2  S-box[00] = 63",0
t2Sbox53Name BYTE "T2  S-box[53] = ED",0
t2Row0Name   BYTE "T2  S-box first row = 63 7c 77 7b ... ab 76",0
t2Key0Name   BYTE "T2  round key words 0..3 = the key",0
t2Key4Name   BYTE "T2  words 4..7 = a0fafe17 88542cb1 23a33939 2a6c7605",0
t2Key40Name  BYTE "T2  words 40..43 = d014f9a8 c9ee2589 e13f0cc8 b6630ca6",0

; ----- S3.1: AES block (T1) -----
; FIPS-197 Appendix B. Each line of hex below is 16 bytes in memory order.
t1Plain      BYTE 032h,043h,0F6h,0A8h,088h,05Ah,030h,08Dh,031h,031h,098h,0A2h,0E0h,037h,007h,034h
t1Cipher     BYTE 039h,025h,084h,01Dh,002h,0DCh,009h,0FBh,0DCh,011h,085h,097h,019h,06Ah,00Bh,032h
r1Start      BYTE 019h,03Dh,0E3h,0BEh,0A0h,0F4h,0E2h,02Bh,09Ah,0C6h,08Dh,02Ah,0E9h,0F8h,048h,008h
r1AfterSub   BYTE 0D4h,027h,011h,0AEh,0E0h,0BFh,098h,0F1h,0B8h,0B4h,05Dh,0E5h,01Eh,041h,052h,030h
r1AfterShift BYTE 0D4h,0BFh,05Dh,030h,0E0h,0B4h,052h,0AEh,0B8h,041h,011h,0F1h,01Eh,027h,098h,0E5h
r1AfterMix   BYTE 004h,066h,081h,0E5h,0E0h,0CBh,019h,09Ah,048h,0F8h,0D3h,07Ah,028h,006h,026h,04Ch
r2Start      BYTE 0A4h,09Ch,07Fh,0F2h,068h,09Fh,035h,02Bh,06Bh,05Bh,0EAh,043h,002h,06Ah,050h,049h
aesWork      BYTE 16 DUP(0)                   ; state used by the step tests
aesOut       BYTE 16 DUP(0)
subName      BYTE "    SubBytes   (round 1 of FIPS-197 Appendix B)",0
shiftName    BYTE "    ShiftRows  (round 1 of FIPS-197 Appendix B)",0
mixName      BYTE "    MixColumns (round 1 of FIPS-197 Appendix B)",0
arkName      BYTE "    AddRoundKey(round 1 of FIPS-197 Appendix B)",0
t1Name       BYTE "T1  AES-128(3243f6a8...) = 3925841d02dc09fbdc118597196a0b32",0
t1InPlName   BYTE "    AesEncryptBlock with in = out (same buffer)",0
traceMsg     BYTE "    T1 failed: state after every round (compare with FIPS-197 Appendix B):",0

; ----- S4.1: AES-CTR (T3, T4) -----
; NIST SP 800-38A F.5.1 (CTR-AES128), first two blocks
ctrStart     BYTE 0F0h,0F1h,0F2h,0F3h,0F4h,0F5h,0F6h,0F7h,0F8h,0F9h,0FAh,0FBh,0FCh,0FDh,0FEh,0FFh
ctrSecond    BYTE 0F0h,0F1h,0F2h,0F3h,0F4h,0F5h,0F6h,0F7h,0F8h,0F9h,0FAh,0FBh,0FCh,0FDh,0FFh,000h
t3KeyStream  BYTE 0ECh,08Ch,0DFh,073h,098h,060h,07Ch,0B0h,0F2h,0D2h,016h,075h,0EAh,09Eh,0A1h,0E4h
t3Plain      BYTE 06Bh,0C1h,0BEh,0E2h,02Eh,040h,09Fh,096h,0E9h,03Dh,07Eh,011h,073h,093h,017h,02Ah
             BYTE 0AEh,02Dh,08Ah,057h,01Eh,003h,0ACh,09Ch,09Eh,0B7h,06Fh,0ACh,045h,0AFh,08Eh,051h
t3Cipher     BYTE 087h,04Dh,061h,091h,0B6h,020h,0E3h,026h,01Bh,0EFh,068h,064h,099h,00Dh,0B6h,0CEh
             BYTE 098h,006h,0F6h,06Bh,079h,070h,0FDh,0FFh,086h,017h,018h,07Bh,0B9h,0FFh,0FDh,0FFh
ctrWork      BYTE 32 DUP(0)
ctrCopy      BYTE 16 DUP(0)
incIn1       BYTE 15 DUP(0), 0FFh                 ; 00..00 FF
incOut1      BYTE 14 DUP(0), 001h, 000h           ; 00..01 00
incIn2       BYTE 16 DUP(0FFh)                    ; FF..FF
incOut2      BYTE 16 DUP(0)                       ; wraps to 00..00
incIn3       BYTE 000h, 15 DUP(0FFh)              ; 00 FF..FF
incOut3      BYTE 001h, 15 DUP(000h)              ; 01 00..00
t3KsName     BYTE "T3  keystream AES(f0f1...feff) = ec8cdf7398607cb0f2d21675ea9ea1e4",0
t3CtName     BYTE "T3  AesCtr 16 bytes = 874d6191b620e3261bef6864990db6ce",0
t3Ct2Name    BYTE "T3  AesCtr 32 bytes (counter ...feff -> ...ff00) = 874d...b6ce 9806...fdff",0
t3SameName   BYTE "    AesCtr leaves the caller's counter block unchanged",0
inc1Name     BYTE "    IncCounter128(00..00FF) = 00..0100",0
inc2Name     BYTE "    IncCounter128(FF..FF) = 00..00 (wraps)",0
inc3Name     BYTE "    IncCounter128(00FF..FF) = 0100..00",0
T4_MAX = 1000
t4Orig       BYTE T4_MAX DUP(0)                   ; pattern, never changed
t4Buf        BYTE T4_MAX DUP(0)                   ; encrypted and decrypted
t4Len0Name   BYTE "T4  CTR twice gives the original, length 0",0
t4Len1Name   BYTE "T4  CTR twice gives the original, length 1",0
t4Len15Name  BYTE "T4  CTR twice gives the original, length 15",0
t4Len16Name  BYTE "T4  CTR twice gives the original, length 16",0
t4Len17Name  BYTE "T4  CTR twice gives the original, length 17",0
t4Len1000Name BYTE "T4  CTR twice gives the original, length 1000",0

; ----- S3.2: embed and extract (T8) -----
t8Text       BYTE "Ghost-Vault test!"              ; 17 bytes = 136 carriers
T8_LEN = LENGTHOF t8Text
t8Back       BYTE 32 DUP(0)
t8Two        BYTE "AB"
beforePtr    DWORD 0                              ; copy of the picture before hiding
t8OkName     BYTE "    EmbedBytes of 17 bytes into a 7 x 10 picture returns OK",0
t8Name       BYTE "T8  hidden text read back is identical",0
t8LowName    BYTE "T8  only the lowest bit of changed bytes differs",0
t8SomeName   BYTE "    some carrier bytes really changed",0
t8StartName  BYTE "    hide ",22h,"AB",22h," from carrier 150, read back from 150",0
bit1Name     BYTE "    EmbedBit(5, 1) then ExtractBit(5) = 1",0
bit0Name     BYTE "    EmbedBit(5, 0) then ExtractBit(5) = 0",0
roomName     BYTE "    EmbedBytes past the last carrier returns ERR_TOO_BIG (4)",0

; ----- S3.3: hide in a copy, headers and padding safe (T12) -----
; The S-box (256 bytes that look random) is used as the secret data.
outPtr       DWORD 0                              ; picture made by HideInCopy
t12Back      BYTE 256 DUP(0)
t12OkName5   BYTE "    width 5 x 100: hide 131 bytes (= capacity) returns OK",0
t12HdrName5  BYTE "T12 width 5: header bytes 0..53 unchanged",0
t12PadName5  BYTE "T12 width 5: all 100 padding bytes unchanged",0
t12CovName5  BYTE "    width 5: the cover buffer itself is unchanged",0
t12BackName5 BYTE "    width 5: data read back from carrier 448 is identical",0
t12LowName5  BYTE "    width 5: only bit 0 differs between cover and output",0
t12BigName5  BYTE "T12 width 5: hiding 132 bytes is refused with error 4",0
t12NoOutName BYTE "    no output buffer is made when hiding is refused",0
t12OkName7   BYTE "    width 7 x 100: hide 206 bytes (= capacity) returns OK",0
t12HdrName7  BYTE "T12 width 7: header bytes 0..53 unchanged",0
t12PadName7  BYTE "T12 width 7: all 300 padding bytes unchanged",0
t12CovName7  BYTE "    width 7: the cover buffer itself is unchanged",0
t12BackName7 BYTE "    width 7: data read back from carrier 448 is identical",0
t12LowName7  BYTE "    width 7: only bit 0 differs between cover and output",0
t12BigName7  BYTE "T12 width 7: hiding 207 bytes is refused with error 4",0

; ----- S4.2: changed bytes, MSE, PSNR (T11) -----
mseValue     REAL8 0.0
psnrValue    REAL8 0.0
t11SameCnt   BYTE "    identical: CountChanged = 0",0
t11SameName  BYTE "T11 identical pictures are reported as identical (MSE = 0)",0
t11PadName   BYTE "    a changed padding byte is not counted (still identical)",0
t11HalfCnt   BYTE "    half differ by 1: CountChanged = 75 of 150",0
t11HalfMse   BYTE "T11 half differ by 1: MSE * 10000 = 5000 (MSE 0.5)",0
t11HalfPsnr  BYTE "T11 half differ by 1: PSNR * 100 = 5114 (51.14 dB)",0
t11AllCnt    BYTE "    all differ by 1: CountChanged = 150",0
t11AllMse    BYTE "T11 all differ by 1: MSE * 10000 = 10000 (MSE 1.0)",0
t11AllPsnr   BYTE "T11 all differ by 1: PSNR * 100 = 4813 (48.13 dB)",0
t11OneMse    BYTE "    one byte differs by 12: MSE * 10000 = 9600 (144 / 150)",0
t11OnePsnr   BYTE "    one byte differs by 12: PSNR * 100 = 4831 (48.31 dB)",0
t11NotSame   BYTE "    ComputePsnr says ",22h,"not identical",22h," when MSE > 0",0

; ----- S4.3: random salt and nonce -----
salt1        BYTE 16 DUP(0)
nonce1       BYTE 8 DUP(0)
salt2        BYTE 16 DUP(0)
nonce2       BYTE 8 DUP(0)
saltText     BYTE "    salt  = ",0
nonceText    BYTE "    nonce = ",0
saltDiffName BYTE "    two calls of MakeSaltNonce give different salts",0
nonceDiffName BYTE "    two calls of MakeSaltNonce give different nonces",0

; ----- S5.1: KDF v1 and position seed -----
; Expected values come from a throwaway Python version of the same
; spec (its AES was first checked against the FIPS-197 vector).
kdfPass1     BYTE "correct horse"
kdfPass2     BYTE "correct horsf"                 ; last letter changed
KDF_PASS_LEN = LENGTHOF kdfPass1
kdfSaltA     BYTE 000h,001h,002h,003h,004h,005h,006h,007h,008h,009h,00Ah,00Bh,00Ch,00Dh,00Eh,00Fh
kdfSaltB     BYTE 000h,001h,002h,003h,004h,005h,006h,007h,008h,009h,00Ah,00Bh,00Ch,00Dh,00Eh,010h
kdfExpected  BYTE 0B7h,089h,0B4h,016h,0B6h,03Ch,083h,050h,079h,06Eh,0AAh,0A3h,048h,04Fh,093h,0F1h
kdfEmptyExp  BYTE 0B7h,00Ah,0AAh,0D4h,03Fh,0F9h,0C3h,091h,014h,04Ah,0E9h,063h,075h,0B1h,03Ah,064h
key1         BYTE 16 DUP(0)
key1Again    BYTE 16 DUP(0)
key2         BYTE 16 DUP(0)
key3         BYTE 16 DUP(0)
kdfValName   BYTE "    KdfDerive(",22h,"correct horse",22h,", 00..0F) = b789b416b63c8350796eaaa3484f93f1",0
kdfSameName  BYTE "    same password and salt give the same key",0
kdfSaltName  BYTE "    different salt (last byte 10) gives a different key",0
kdfPassName  BYTE "    different password (",22h,"correct horsf",22h,") gives a different key",0
kdfEmptyName BYTE "    empty password, salt 00..0F = b70aaad43ff9c391144ae96375b13a64",0
seedName     BYTE "    DerivePositionSeed(key above) = 57CB3F4F",0
keyText      BYTE "    key   = ",0

; ----- S5.2: full pipeline (T9, T10, T12, T13) -----
T9_SECRET_MAX = 10500
.data?
t9Secret     BYTE T9_SECRET_MAX DUP(?)            ; filled with a pattern in TestVault
.data
t9FileName   BYTE "secret.bin",0
T9_NAME_LEN  = 10
t9Pass       BYTE "pass word 1",0
t9Wrong      BYTE "pass word 2",0
T9_PASS_LEN  = 11
filePtr      DWORD 0                              ; file from ExtractCore
fileLenBack  DWORD 0
crcBack      DWORD 0
nameBack     BYTE 256 DUP(0)
out2Ptr      DWORD 0
exactLen     DWORD 0                              ; file size that fills the capacity
t9Tag        BYTE "T9 ",0
t13Tag       BYTE "T13",0
widthText    BYTE " width ",0
commaText    BYTE ", ",0
roundText2   BYTE " bytes: hide, extract, same bytes and name, headers+padding same (T12)",0
refuseText   BYTE " bytes (capacity + 1): refused with error 4, no output",0
stepText     BYTE "      failed at step ",0
codeText     BYTE ", code ",0
wrongMemName BYTE "T10 wrong password (in memory) gives error 6 and no file data",0
plainName    BYTE "    a plain picture with no vault gives error 5",0
hdrBadName   BYTE "    one header bit changed gives error 5",0
payBadName   BYTE "    payload carriers changed gives error 6",0
saltName     BYTE "    hiding the same file twice gives different pictures (new salt)",0
dotsName     BYTE "    stored name ",22h,"..",22h," is rejected with error 6",0
slashName    BYTE "    stored name ",22h,"sub\",22h," (empty after stripping) is rejected with error 6",0
evilName     BYTE "    stored name ",22h,"..\evil.txt",22h," is saved as ",22h,"evil.txt",22h,0
nameDots     BYTE "..",0
nameSlash    BYTE "sub\",0
nameEvil     BYTE "..\evil.txt",0
nameEvilOut  BYTE "evil.txt",0
fnPath1      BYTE "C:\docs\a\secret.txt",0
fnPath2      BYTE "a/b.txt",0
fnPath3      BYTE "plain.txt",0
fnPath4      BYTE "dir\",0
fn1Name      BYTE "    FileNamePart(",22h,"C:\docs\a\secret.txt",22h,") = ",22h,"secret.txt",22h,0
fn2Name      BYTE "    FileNamePart(",22h,"a/b.txt",22h,") = ",22h,"b.txt",22h,0
fn3Name      BYTE "    FileNamePart(",22h,"plain.txt",22h,") = ",22h,"plain.txt",22h,0
fn4Name      BYTE "    FileNamePart(",22h,"dir\",22h,") = ",22h,22h,0
; T10 with real files in the current folder (all deleted at the end)
t10Cover     BYTE "gv_t10_cover.bmp",0
t10Secret    BYTE "gv_t10_secret.txt",0
t10Out       BYTE "gv_t10_out.bmp",0
emptyFolder  BYTE 0
t10SameName  BYTE "    HideFile with output = cover is refused with error 11",0
t10HideName  BYTE "    HideFile to a new file returns OK",0
t10WrongName BYTE "T10 ExtractFile with a wrong password gives error 6",0
t10NoneName  BYTE "T10 ... and no output file was created",0
t10PlainName BYTE "    ExtractFile on the plain cover gives error 5",0
t10RightName BYTE "    ExtractFile with the right password returns OK",0
t10BackName  BYTE "    the extracted file equals the original",0

; ----- menu helper: IsSafeExtension -----
se1Path BYTE "notes.txt",0
se1Name BYTE "    IsSafeExtension(",22h,"notes.txt",22h,") = yes (safe)",0
se2Path BYTE "NOTES.TXT",0
se2Name BYTE "    IsSafeExtension(",22h,"NOTES.TXT",22h,") = yes (safe)",0
se3Path BYTE "photo.JpEg",0
se3Name BYTE "    IsSafeExtension(",22h,"photo.JpEg",22h,") = yes (safe)",0
se4Path BYTE "C:\docs\read.me.md",0
se4Name BYTE "    IsSafeExtension(",22h,"C:\docs\read.me.md",22h,") = yes (safe)",0
se5Path BYTE "prog.exe",0
se5Name BYTE "    IsSafeExtension(",22h,"prog.exe",22h,") = no",0
se6Path BYTE "a.txt.exe",0
se6Name BYTE "    IsSafeExtension(",22h,"a.txt.exe",22h,") = no",0
se7Path BYTE "README",0
se7Name BYTE "    IsSafeExtension(",22h,"README",22h,") = no",0
se8Path BYTE 0
se8Name BYTE "    IsSafeExtension(",22h,22h,") = no (empty path)",0
se9Path BYTE "C:\my.docs\readme",0
se9Name BYTE "    IsSafeExtension(",22h,"C:\my.docs\readme",22h,") = no",0
se10Path BYTE "evil.txt.",0
se10Name BYTE "    IsSafeExtension(",22h,"evil.txt.",22h,") = no",0
se11Path BYTE "run.bat",0
se11Name BYTE "    IsSafeExtension(",22h,"run.bat",22h,") = no",0
se12Path BYTE "link.lnk",0
se12Name BYTE "    IsSafeExtension(",22h,"link.lnk",22h,") = no",0

; ----- S8.1: ESC cancel (T15) -----
EXTERN testCancelAt:DWORD                     ; PUBLIC in report.asm
t15Cover     BYTE "gv_t15_cover.bmp",0
t15Secret    BYTE "gv_t15_secret.txt",0
t15Out       BYTE "gv_t15_out.bmp",0
t15SetupName BYTE "    T15 setup: HideFile without a cancel returns OK",0
t15ExtName   BYTE "T15 ExtractFile cancelled after 1 byte gives error 9",0
t15ExtNone   BYTE "T15 ... and no extracted file remains",0
t15HideName  BYTE "T15 HideFile cancelled after 1 byte gives error 9",0
t15HideNone  BYTE "T15 ... and no output picture remains",0
t15AgainName BYTE "    T15 flag cleared: HideFile works again",0

; ----- S6.1: LCG and scatter walker (T6) -----
walkT        WALKER <>
lcgState     DWORD 0
BITMAP_DWORDS = 400                           ; 12800 bits, enough for M = 12345
seenBits     DWORD BITMAP_DWORDS DUP(0)       ; bit v = 1 after position v was given
lcg1Name     BYTE "    LcgNext from 0 = 3C6EF35F",0
lcg2Name     BYTE "    LcgNext again  = 47502932",0
lcg3Name     BYTE "    LcgNext again  = D1CCF6E9",0
lcg4Name     BYTE "    LcgNext from 12345678 = 75432777",0
mask1Name    BYTE "    ScatterStart M = 1   -> mask 1 (k at least 1)",0
mask2Name    BYTE "    ScatterStart M = 2   -> mask 1",0
mask3Name    BYTE "    ScatterStart M = 3   -> mask 3",0
mask100Name  BYTE "    ScatterStart M = 100 -> mask 127",0
mask128Name  BYTE "    ScatterStart M = 128 -> mask 127",0
mask129Name  BYTE "    ScatterStart M = 129 -> mask 255",0
t6Text1      BYTE "T6  walker gives each of 0..M-1 exactly once, M = ",0
t6Text2      BYTE ", seed ",0
t6Empty      BYTE 0
t6BadText    BYTE "      repeated or out of range: ",0
spreadName   BYTE "T6  100-byte payload in a 100 x 280 picture changes carriers above 42000 (scattered)",0
lowName      BYTE "    ... and changes fewer than half of carriers 448..1247 (not plain order)",0

; ----- S6.2 / S7.x: catalog (T14) -----
EXTERN catEntries:CATENTRY, catOrder:DWORD, catCount:DWORD   ; PUBLIC in catalog.asm
catFileBack  DWORD 0                          ; LoadFile of the saved catalog
catFileLen   DWORD 0
hideLenBack  DWORD 0                          ; from HideFile (for the catalog)
hideCrcBack  DWORD 0
hideLenName  BYTE "    HideFile gives payload size 39 (1 + 17 name + 17 file + 4)",0
hideCrcName  BYTE "    HideFile gives the CRC32 of the file bytes",0
labDelta     BYTE "delta",0
labAlpha     BYTE "alpha",0
labCharlie   BYTE "charlie",0
labBravo     BYTE "bravo",0
labZulu      BYTE "zulu",0
labAlph      BYTE "alph",0
labLong      BYTE "abcdefghijklmnopqrstuvwxyz012345",0   ; 32 characters: too long
labMax       BYTE "abcdefghijklmnopqrstuvwxyz01234",0    ; 31 characters: fits
labNum       BYTE "e00",0                     ; changed to e00..e31 in the tests
labEmpty     BYTE 0
picD         BYTE "C:\pics\d.bmp",0
picA         BYTE "C:\pics\a.bmp",0
picC         BYTE "C:\pics\c.bmp",0
picB         BYTE "C:\pics\b.bmp",0
t14AddName   BYTE "T14 add 4 entries: all OK, count = 4",0
t14LabName   BYTE "    entry 1 label is ",22h,"alpha",22h,", path, size, CRC and date stored",0
t14EmptyName BYTE "    empty label is refused with error 11",0
t14LongName  BYTE "    32-character label is refused with error 11",0
t14MaxName   BYTE "    31-character label is accepted",0
t14RemName   BYTE "T14 remove entry 0 (delta): OK, count 5 -> 4, the rest move down",0
t14RemBad    BYTE "    remove a missing entry (index = count) gives error 11",0
t14FullName  BYTE "T14 32 entries fit, the 33rd add gives error 10",0
t14CountName BYTE "    count stays 32 after the refused add",0
t14ListText  BYTE "    (CatList output, for a visual check:)",0
; expected catOrder after sorting the four test entries
ordLabel     DWORD 1, 3, 2, 0                 ; alpha, bravo, charlie, delta
ordSize      DWORD 1, 2, 0, 3                 ; 100, 200, 300, 400
ordDate      DWORD 2, 0, 3, 1                 ; 11-10, 12-01, 12-05, 12-15
ordReverse   DWORD CAT_MAX DUP(0)             ; 31, 30, ..., 0 (filled by the test)
sortLabName  BYTE "T14 sort by label: alpha, bravo, charlie, delta",0
sortSizeName BYTE "T14 sort by size: 100, 200, 300, 400",0
sortDateName BYTE "T14 sort by date: 2026-11-10, 12-01, 12-05, 12-15",0
sortBadName  BYTE "    sort key 3 gives error 11",0
bsCharName   BYTE "T14 binary search ",22h,"charlie",22h," -> entry 2",0
bsBravoName  BYTE "    binary search ",22h,"bravo",22h," -> entry 3",0
bsAlphaName  BYTE "    binary search ",22h,"alpha",22h," (first) -> entry 1",0
bsDeltaName  BYTE "    binary search ",22h,"delta",22h," (last) -> entry 0",0
bsZuluName   BYTE "T14 binary search ",22h,"zulu",22h," (miss) -> -1",0
bsAlphName   BYTE "    binary search ",22h,"alph",22h," (miss, a prefix) -> -1",0
bsEmptyName  BYTE "    binary search of an empty label -> -1",0
bsLongName   BYTE "    binary search of a 32-character label -> -1",0
bsNoneName   BYTE "    binary search in an empty catalog -> -1",0
rev32LName   BYTE "T14 32 entries added e31..e00: sort by label gives e00..e31",0
rev32SName   BYTE "    ... and sort by size gives the same order",0
bsE17Name    BYTE "    binary search ",22h,"e17",22h," in 32 entries -> entry 14",0
sameKeyName  BYTE "    32 entries with the same date: the sort keeps every index once",0
labE17       BYTE "e17",0
; S7.2 persistence (temporary file, deleted at the end)
CAT4_SIZE    = 8 + 4 * SIZEOF CATENTRY        ; a saved catalog with 4 entries = 1224 bytes
t14CatFile   BYTE "gv_t14.cat",0
t14BadPath   BYTE "gv_no_such_folder\x.cat",0
catSaveName  BYTE "T14 CatSave of 4 entries returns OK",0
saveSizeName BYTE "    the file is 8 + 4*304 = 1224 bytes",0
saveHeadName BYTE "    it starts with ",22h,"GVCT",22h," and count 4",0
catLoadName  BYTE "T14 CatLoad after CatClear returns OK, count 4",0
loadSameName BYTE "    the loaded entries equal the saved ones (all 4*304 bytes)",0
loadSrchName BYTE "    after loading: sort by label, search ",22h,"charlie",22h," -> entry 2",0
emptyRtName  BYTE "T14 an empty catalog saves and loads back empty",0
missName     BYTE "T14 a missing file gives an empty catalog and OK",0
badPathName  BYTE "    CatSave into a missing folder gives error 7",0
dmgMagic     BYTE "T14 damaged: wrong magic -> error 13, empty catalog",0
dmgCount     BYTE "    damaged: count 33 -> error 13, empty catalog",0
dmgShort     BYTE "    damaged: one byte missing -> error 13, empty catalog",0
dmgLong      BYTE "    damaged: one byte too many -> error 13, empty catalog",0
dmgHead      BYTE "    damaged: only 3 bytes -> error 13, empty catalog",0
dmgZero      BYTE "    damaged: 0 bytes -> error 13, empty catalog",0
dmgLabel     BYTE "    damaged: label without its zero byte -> error 13, empty catalog",0
dmgNoLabel   BYTE "    damaged: empty label -> error 13, empty catalog",0
; S7.3: recording a hide in the catalog
labNote      BYTE "note",0
recPic       BYTE "gv_pic.bmp",0
recFull      BYTE PATH_SIZE DUP(0)            ; GetFullPathName of recPic
recOkName    BYTE "T14 CatRecordHide returns OK and adds 1 entry",0
recPathName  BYTE "    it stores the FULL path of the picture",0
recDataName  BYTE "    label, payload size and CRC32 are stored",0
recDateName  BYTE "    the date is today (TodayStamp)",0
todayName    BYTE "    TodayStamp looks like a date: 2000..2999, month 1..12, day 1..31",0
recSavedName BYTE "    the catalog file was saved: CatLoad gives the entry back",0
recDupName   BYTE "    the same label again is refused with error 11",0
recFullName  BYTE "    CatRecordHide with 32 entries gives error 10",0

.code

; ------------------------------------------------------------
; CHECK macro (S8.2): the result in EAX must equal "expected"
; (usually an error code). Prints "<name>: PASS" or "<name>: FAIL"
; and, on FAIL, both values in hex. Example:
;   INVOKE HideFile, ...
;   CHECK t15HideName, ERR_CANCELLED
; expands to:
;   INVOKE CheckEqual32, ADDR t15HideName, eax, ERR_CANCELLED
; ------------------------------------------------------------
CHECK MACRO testName, expected
    INVOKE CheckEqual32, ADDR testName, eax, expected
ENDM

; ------------------------------------------------------------
; ReportResult: print "<name>: PASS" or "<name>: FAIL" and count it.
; Receives: pName = test name, passed = 1 if passed, 0 if failed
; ------------------------------------------------------------
ReportResult PROC, pName:PTR BYTE, passed:DWORD
    INVOKE PrintText, pName
    cmp  passed, 0
    je   Failed
    INVOKE PrintText, ADDR passText
    inc  passCount
    jmp  Done
Failed:
    INVOKE PrintText, ADDR failText
    inc  failCount
Done:
    INVOKE PrintCrlf
    ret
ReportResult ENDP

; ------------------------------------------------------------
; CheckEqual32: compare a 32-bit result with the expected value,
; report PASS/FAIL, and on FAIL also print both values in hex.
; Receives: pName, gotValue, expectedValue
; ------------------------------------------------------------
CheckEqual32 PROC USES eax, pName:PTR BYTE, gotValue:DWORD, expectedValue:DWORD
    mov  eax, gotValue
    cmp  eax, expectedValue
    jne  NotEqual
    INVOKE ReportResult, pName, 1
    ret
NotEqual:
    INVOKE ReportResult, pName, 0
    INVOKE PrintText, ADDR expectText
    INVOKE PrintHex32, expectedValue
    INVOKE PrintText, ADDR gotText
    INVOKE PrintHex32, gotValue
    INVOKE PrintCrlf
    ret
CheckEqual32 ENDP

; ------------------------------------------------------------
; CheckBytes: compare len bytes at pGot with pExpected and report
; PASS/FAIL. On FAIL also print both in hex.
; Receives: pName, pGot, pExpected, len
; Returns:  EAX = 1 if equal (PASS), 0 if not (FAIL)
; ------------------------------------------------------------
CheckBytes PROC USES ecx esi edi, pName:PTR BYTE, pGot:PTR BYTE, pExpected:PTR BYTE, len:DWORD
    mov  esi, pGot
    mov  edi, pExpected
    mov  ecx, len
    cld
    repe cmpsb                          ; stops at the first different byte
    jne  NotEqual                       ; (with len 0 the flags say "equal")
    INVOKE ReportResult, pName, 1
    mov  eax, 1
    ret
NotEqual:
    INVOKE ReportResult, pName, 0
    INVOKE PrintText, ADDR expectText
    INVOKE PrintHexBytes, pExpected, len
    INVOKE PrintCrlf
    INVOKE PrintText, ADDR gotText2
    INVOKE PrintHexBytes, pGot, len
    INVOKE PrintCrlf
    mov  eax, 0
    ret
CheckBytes ENDP

; ------------------------------------------------------------
; TestCrc (S1.2): CRC32 known answers.
; ------------------------------------------------------------
TestCrc PROC
    INVOKE CalcCrc32, ADDR crcInput, LENGTHOF crcInput
    CHECK t5Name, 0CBF43926h

    INVOKE CalcCrc32, ADDR crcA, LENGTHOF crcA
    CHECK crcAName, 0E8B7BE43h

    INVOKE CalcCrc32, ADDR crcInput, 0
    CHECK crcEmptyName, 0
    ret
TestCrc ENDP

; ------------------------------------------------------------
; TestFiles (S1.3): save a 256-byte pattern, load it back and
; compare; also an empty file and a missing file.
; The temporary file is deleted at the end.
; ------------------------------------------------------------
TestFiles PROC USES ecx esi edi
    ; fill testData with 0,1,2,...,255
    mov  ecx, 0
FillLoop:
    mov  testData[ecx], cl
    inc  ecx
    cmp  ecx, 256
    jb   FillLoop

    ; save and load back
    INVOKE SaveFile, ADDR tmpFileName, ADDR testData, 256
    CHECK saveName, ERR_OK
    INVOKE LoadFile, ADDR tmpFileName, ADDR loadedPtr, ADDR loadedSize
    CHECK loadName, ERR_OK
    INVOKE CheckEqual32, ADDR sizeName, loadedSize, 256

    ; compare the bytes (only if the size is right)
    cmp  loadedSize, 256
    jne  NotSame
    mov  esi, loadedPtr
    mov  edi, OFFSET testData
    mov  ecx, 256
    cld                                 ; compare forwards
    repe cmpsb                          ; stop at the first different byte
    jne  NotSame                        ; ZF = 0: a byte was different
    INVOKE ReportResult, ADDR sameName, 1
    jmp  CompareDone
NotSame:
    INVOKE ReportResult, ADDR sameName, 0
CompareDone:
    INVOKE FreeBuf, loadedPtr

    ; empty file: save 0 bytes, load back, size must be 0
    INVOKE SaveFile, ADDR tmpFileName, ADDR testData, 0
    INVOKE LoadFile, ADDR tmpFileName, ADDR loadedPtr, ADDR loadedSize
    mov  ecx, 0                         ; ECX = 1 if both OK and size 0
    cmp  eax, ERR_OK
    jne  EmptyDone
    cmp  loadedSize, 0
    jne  EmptyDone
    mov  ecx, 1
EmptyDone:
    INVOKE ReportResult, ADDR emptyName, ecx
    INVOKE FreeBuf, loadedPtr
    INVOKE DeleteFile, ADDR tmpFileName

    ; a file that does not exist
    INVOKE LoadFile, ADDR missingName, ADDR loadedPtr, ADDR loadedSize
    CHECK missingTest, ERR_FILE
    ret
TestFiles ENDP

; ------------------------------------------------------------
; TestErrors (S1.4): check the 2D error message table.
; ------------------------------------------------------------
TestErrors PROC USES ebx ecx edi
    ; every code 0..ERR_LAST must give a real, non-empty message
    INVOKE GetErrorText, 99             ; address of "Unknown error"
    mov  edi, eax
    mov  ecx, 1                         ; ECX = 1 while all rows are fine
    mov  ebx, 0                         ; EBX = error code
RowLoop:
    INVOKE GetErrorText, ebx
    cmp  eax, edi
    je   RowBad                         ; gave "Unknown error"
    cmp  BYTE PTR [eax], 0
    jne  RowNext                        ; message is not empty
RowBad:
    mov  ecx, 0
RowNext:
    inc  ebx
    cmp  ebx, ERR_LAST
    jbe  RowLoop
    INVOKE ReportResult, ADDR allRowsName, ecx

    ; row 1 and the last row hold the right text (checks errTable + code*64)
    INVOKE GetErrorText, ERR_FILE
    INVOKE Str_compare, eax, ADDR err1Text
    call ZeroFlagToEcx
    INVOKE ReportResult, ADDR row1Name, ecx

    INVOKE GetErrorText, ERR_INPUT
    INVOKE Str_compare, eax, ADDR err11Text
    call ZeroFlagToEcx
    INVOKE ReportResult, ADDR row11Name, ecx

    ; codes outside the table
    mov  ebx, 1                         ; EBX = 1 while both are right
    INVOKE GetErrorText, ERR_LAST + 1
    INVOKE Str_compare, eax, ADDR unknownText
    je   FirstOk
    mov  ebx, 0
FirstOk:
    INVOKE GetErrorText, 0FFFFFFFFh
    INVOKE Str_compare, eax, ADDR unknownText
    je   SecondOk
    mov  ebx, 0
SecondOk:
    INVOKE ReportResult, ADDR unknownName, ebx
    ret
TestErrors ENDP

; ------------------------------------------------------------
; ZeroFlagToEcx: ECX = 1 if the zero flag is set (strings equal),
; otherwise ECX = 0. Used after Str_compare.
; SETZ CL writes 1 into CL if ZF = 1, else 0 (no jump needed);
; MOVZX then widens CL to all of ECX.
; ------------------------------------------------------------
ZeroFlagToEcx PROC
    setz  cl                            ; CL = 1 if equal, 0 if not
    movzx ecx, cl                       ; ECX = 0 or 1
    ret
ZeroFlagToEcx ENDP

; ------------------------------------------------------------
; TestChoice (S1.4): menu input checking with good and bad input.
; -1 (FFFFFFFF) means "invalid".
; ------------------------------------------------------------
TestChoice PROC
    INVOKE ParseChoice, ADDR in0, 1, 7
    CHECK pc0Name, 0
    INVOKE ParseChoice, ADDR in7, 1, 7
    CHECK pc7Name, 7
    INVOKE ParseChoice, ADDR in8, 1, 7
    CHECK pc8Name, -1
    INVOKE ParseChoice, ADDR inA, 1, 7
    CHECK pcAName, -1
    INVOKE ParseChoice, ADDR in12, 2, 7
    CHECK pc12Name, -1
    INVOKE ParseChoice, ADDR in0, 0, 7          ; length 0 = just Enter
    CHECK pcEmptyName, -1
    INVOKE ParseChoice, ADDR inSp1, 2, 7
    CHECK pcSp1Name, -1
    INVOKE ParseChoice, ADDR inMinus, 2, 7
    CHECK pcMinusName, -1
    INVOKE ParseChoice, ADDR inSlash, 1, 7
    CHECK pcSlashName, -1
    INVOKE ParseChoice, ADDR inColon, 1, 7
    CHECK pcColonName, -1
    ret
TestChoice ENDP

; ------------------------------------------------------------
; MakeTestBmp (S2.1): build a small BMP file in testBmp.
; Pixel bytes are 0,1,2,... (the low byte of the file offset).
; Receives: imgWidth, imgHeight (negative = top-down),
;           bitCount (24 for a good picture), compr (0 = none)
; Returns:  EAX = file size = 54 + stride * |height|
;           (also stored in testBmpSize)
; ------------------------------------------------------------
MakeTestBmp PROC USES ebx ecx edx edi, imgWidth:DWORD, imgHeight:SDWORD, bitCount:DWORD, compr:DWORD
    ; fill the whole buffer with 0,1,2,...
    mov  ecx, 0
FillLoop:
    mov  testBmp[ecx], cl
    inc  ecx
    cmp  ecx, TEST_BMP_MAX
    jb   FillLoop

    ; EBX = pixel bytes = stride * |height|
    INVOKE GetStride, imgWidth
    mov  ebx, eax
    mov  eax, imgHeight
    cmp  eax, 0
    jge  HeightOk
    neg  eax                            ; |height|
HeightOk:
    mul  ebx                            ; EAX = stride * |height|
    mov  ebx, eax

    ; file header (offset 0)
    mov  edi, OFFSET testBmp
    mov  (BMPFILEHDR PTR [edi]).bfType, BMP_SIGNATURE   ; 'BM'
    mov  eax, ebx
    add  eax, BMP_MIN_SIZE
    mov  (BMPFILEHDR PTR [edi]).bfSize, eax
    mov  (BMPFILEHDR PTR [edi]).bfReserved1, 0
    mov  (BMPFILEHDR PTR [edi]).bfReserved2, 0
    mov  (BMPFILEHDR PTR [edi]).bfOffBits, BMP_MIN_SIZE ; pixels right after the headers

    ; info header (offset 14)
    add  edi, BMP_INFO_START
    mov  (BMPINFOHDR PTR [edi]).biSize, 40
    mov  eax, imgWidth
    mov  (BMPINFOHDR PTR [edi]).biWidth, eax
    mov  eax, imgHeight
    mov  (BMPINFOHDR PTR [edi]).biHeight, eax
    mov  (BMPINFOHDR PTR [edi]).biPlanes, 1
    mov  eax, bitCount
    mov  (BMPINFOHDR PTR [edi]).biBitCount, ax
    mov  eax, compr
    mov  (BMPINFOHDR PTR [edi]).biCompression, eax
    mov  (BMPINFOHDR PTR [edi]).biSizeImage, ebx
    mov  (BMPINFOHDR PTR [edi]).biXPelsPerMeter, 0
    mov  (BMPINFOHDR PTR [edi]).biYPelsPerMeter, 0
    mov  (BMPINFOHDR PTR [edi]).biClrUsed, 0
    mov  (BMPINFOHDR PTR [edi]).biClrImportant, 0

    mov  eax, ebx
    add  eax, BMP_MIN_SIZE              ; file size
    mov  testBmpSize, eax
    ret
MakeTestBmp ENDP

; ------------------------------------------------------------
; TestBmpRules (S2.1, T7): good pictures are accepted, bad ones are
; rejected with the right error code. Also stride, carriers
; and capacity values.
; ------------------------------------------------------------
TestBmpRules PROC USES edi
    ; ---- good pictures: widths 1, 5, 7, 8, height 3 ----
    INVOKE MakeTestBmp, 1, 3, 24, 0
    INVOKE ValidateBmp, ADDR testBmp, testBmpSize
    CHECK t7w1Name, ERR_OK
    INVOKE MakeTestBmp, 5, 3, 24, 0
    INVOKE ValidateBmp, ADDR testBmp, testBmpSize
    CHECK t7w5Name, ERR_OK
    INVOKE GetCarrierCount, ADDR testBmp
    CHECK carr5Name, 45
    INVOKE MakeTestBmp, 7, 3, 24, 0
    INVOKE ValidateBmp, ADDR testBmp, testBmpSize
    CHECK t7w7Name, ERR_OK
    INVOKE MakeTestBmp, 8, 3, 24, 0
    INVOKE ValidateBmp, ADDR testBmp, testBmpSize
    CHECK t7w8Name, ERR_OK
    INVOKE GetCarrierCount, ADDR testBmp
    CHECK carr8Name, 72

    ; ---- not a BMP: error 2 ----
    INVOKE MakeTestBmp, 5, 3, 24, 0
    mov  testBmp[1], 'X'                ; "BX" instead of "BM"
    INVOKE ValidateBmp, ADDR testBmp, testBmpSize
    CHECK t7NotBmName, ERR_NOT_BMP

    INVOKE MakeTestBmp, 5, 3, 24, 0
    INVOKE ValidateBmp, ADDR testBmp, 53 ; smaller than the two headers
    CHECK t7SmallName, ERR_NOT_BMP

    INVOKE MakeTestBmp, 5, 3, 24, 0
    mov  edi, OFFSET testBmp + BMP_INFO_START
    mov  (BMPINFOHDR PTR [edi]).biSize, 12  ; old OS/2 header size
    INVOKE ValidateBmp, ADDR testBmp, testBmpSize
    CHECK t7HdrName, ERR_NOT_BMP

    INVOKE MakeTestBmp, 0, 3, 24, 0
    INVOKE ValidateBmp, ADDR testBmp, testBmpSize
    CHECK t7ZeroWName, ERR_NOT_BMP

    INVOKE MakeTestBmp, 5, 0, 24, 0
    INVOKE ValidateBmp, ADDR testBmp, testBmpSize
    CHECK t7ZeroHName, ERR_NOT_BMP

    ; ---- a BMP we do not support: error 3 ----
    INVOKE MakeTestBmp, 5, 3, 8, 0
    INVOKE ValidateBmp, ADDR testBmp, testBmpSize
    CHECK t7Bits8Name, ERR_UNSUPPORTED

    INVOKE MakeTestBmp, 5, 3, 24, 1
    INVOKE ValidateBmp, ADDR testBmp, testBmpSize
    CHECK t7ComprName, ERR_UNSUPPORTED

    INVOKE MakeTestBmp, 5, -3, 24, 0
    INVOKE ValidateBmp, ADDR testBmp, testBmpSize
    CHECK t7TopName, ERR_UNSUPPORTED

    ; ---- truncated: the last pixel byte is missing: error 2 ----
    INVOKE MakeTestBmp, 5, 3, 24, 0
    dec  eax                            ; pretend the file is 1 byte shorter
    INVOKE ValidateBmp, ADDR testBmp, eax
    CHECK t7TruncName, ERR_NOT_BMP

    ; ---- stride and capacity values ----
    INVOKE GetStride, 1
    CHECK stride1Name, 4
    INVOKE GetStride, 5
    CHECK stride5Name, 16
    INVOKE GetStride, 7
    CHECK stride7Name, 24
    INVOKE GetStride, 8
    CHECK stride8Name, 24
    INVOKE GetCapacity, 45
    CHECK cap45Name, 0
    INVOKE GetCapacity, 448
    CHECK cap448Name, 0
    INVOKE GetCapacity, 456
    CHECK cap456Name, 1
    INVOKE GetCapacity, 9216
    CHECK cap9216Name, 1096
    ret
TestBmpRules ENDP

; ------------------------------------------------------------
; TestCarriers (S2.3): CarrierOffset on width 5, 7 and 8
; pictures, and MakeOutputCopy.
; ------------------------------------------------------------
TestCarriers PROC USES ecx
    INVOKE MakeTestBmp, 5, 3, 24, 0     ; stride 16: 1 padding byte per row
    INVOKE CarrierOffset, ADDR testBmp, 0
    CHECK w5c0Name, 54
    INVOKE CarrierOffset, ADDR testBmp, 14
    CHECK w5c14Name, 68
    INVOKE CarrierOffset, ADDR testBmp, 15
    CHECK w5c15Name, 70
    INVOKE CarrierOffset, ADDR testBmp, 44
    CHECK w5c44Name, 100

    INVOKE MakeTestBmp, 7, 3, 24, 0     ; stride 24: 3 padding bytes per row
    INVOKE CarrierOffset, ADDR testBmp, 20
    CHECK w7c20Name, 74
    INVOKE CarrierOffset, ADDR testBmp, 21
    CHECK w7c21Name, 78
    INVOKE CarrierOffset, ADDR testBmp, 62
    CHECK w7c62Name, 122

    INVOKE MakeTestBmp, 8, 3, 24, 0     ; stride 24 = 8*3: no padding
    INVOKE CarrierOffset, ADDR testBmp, 24
    CHECK w8c24Name, 78

    ; copy the 8 x 3 picture (126 bytes) and compare
    INVOKE MakeOutputCopy, ADDR testBmp, testBmpSize, ADDR copyPtr
    CHECK copyOkName, ERR_OK
    mov  ecx, 0
    cmp  copyPtr, 0
    je   NotNew                         ; no buffer at all
    cmp  copyPtr, OFFSET testBmp
    je   NotNew                         ; same buffer: not a copy
    mov  ecx, 1
NotNew:
    INVOKE ReportResult, ADDR copyNewName, ecx
    INVOKE CheckBytes, ADDR copySameName, copyPtr, ADDR testBmp, testBmpSize
    INVOKE FreeBuf, copyPtr
    ret
TestCarriers ENDP

; ------------------------------------------------------------
; TestAesTables (S2.2, T2): S-box values and the key schedule.
; ------------------------------------------------------------
TestAesTables PROC
    movzx eax, sbox[0]
    CHECK t2Sbox00Name, 63h
    movzx eax, sbox[53h]
    CHECK t2Sbox53Name, 0EDh
    INVOKE CheckBytes, ADDR t2Row0Name, ADDR sbox, ADDR sboxRow0, 16

    INVOKE KeyExpansion128, ADDR aesKey, ADDR roundKeys
    INVOKE CheckBytes, ADDR t2Key0Name, ADDR roundKeys, ADDR aesKey, 16
    INVOKE CheckBytes, ADDR t2Key4Name, ADDR roundKeys + 4*4, ADDR words4to7, 16
    INVOKE CheckBytes, ADDR t2Key40Name, ADDR roundKeys + 40*4, ADDR words40to43, 16
    ret
TestAesTables ENDP

; ------------------------------------------------------------
; CopyBlock16: copy 16 bytes from pSrc to pDst (test helper).
; ------------------------------------------------------------
CopyBlock16 PROC USES ecx esi edi, pSrc:PTR BYTE, pDst:PTR BYTE
    mov  esi, pSrc
    mov  edi, pDst
    mov  ecx, 16
    cld
    rep  movsb
    ret
CopyBlock16 ENDP

; ------------------------------------------------------------
; TestAesBlock (S3.1, T1): each round step on the Appendix B
; round 1 values, then the whole block. If T1 fails, run it again
; with tracing on so the state after every round is printed.
; Needs roundKeys from TestAesTables (key 2b7e1516...).
; ------------------------------------------------------------
TestAesBlock PROC
    INVOKE CopyBlock16, ADDR r1Start, ADDR aesWork
    INVOKE SubBytes, ADDR aesWork
    INVOKE CheckBytes, ADDR subName, ADDR aesWork, ADDR r1AfterSub, 16

    INVOKE CopyBlock16, ADDR r1AfterSub, ADDR aesWork
    INVOKE ShiftRows, ADDR aesWork
    INVOKE CheckBytes, ADDR shiftName, ADDR aesWork, ADDR r1AfterShift, 16

    INVOKE CopyBlock16, ADDR r1AfterShift, ADDR aesWork
    INVOKE MixColumns, ADDR aesWork
    INVOKE CheckBytes, ADDR mixName, ADDR aesWork, ADDR r1AfterMix, 16

    INVOKE CopyBlock16, ADDR r1AfterMix, ADDR aesWork
    INVOKE AddRoundKey, ADDR aesWork, ADDR roundKeys + 16   ; round key 1
    INVOKE CheckBytes, ADDR arkName, ADDR aesWork, ADDR r2Start, 16

    ; the whole block
    INVOKE KeyExpansion128, ADDR aesKey, ADDR roundKeys
    INVOKE AesEncryptBlock, ADDR roundKeys, ADDR t1Plain, ADDR aesOut
    INVOKE CheckBytes, ADDR t1Name, ADDR aesOut, ADDR t1Cipher, 16
IF DEBUG
    cmp  eax, 1
    je   T1Passed
    INVOKE PrintText, ADDR traceMsg     ; failed: show every round
    INVOKE PrintCrlf
    INVOKE AesSetTrace, 1
    INVOKE AesEncryptBlock, ADDR roundKeys, ADDR t1Plain, ADDR aesOut
    INVOKE AesSetTrace, 0
T1Passed:
ELSE
    ; release build: AesSetTrace does not exist, so only give a hint
    cmp  eax, 1
    je   T1Passed
    PRINTLN "    T1 failed: set DEBUG EQU 1 in ghost.inc to see every AES round"
T1Passed:
ENDIF

    ; in and out may be the same buffer
    INVOKE CopyBlock16, ADDR t1Plain, ADDR aesWork
    INVOKE AesEncryptBlock, ADDR roundKeys, ADDR aesWork, ADDR aesWork
    INVOKE CheckBytes, ADDR t1InPlName, ADDR aesWork, ADDR t1Cipher, 16
    ret
TestAesBlock ENDP

; ------------------------------------------------------------
; TestCtr (S4.1, T3): counter increment and the NIST CTR vector.
; ------------------------------------------------------------
TestCtr PROC
    ; IncCounter128 with carries
    INVOKE CopyBlock16, ADDR incIn1, ADDR ctrCopy
    INVOKE IncCounter128, ADDR ctrCopy
    INVOKE CheckBytes, ADDR inc1Name, ADDR ctrCopy, ADDR incOut1, 16
    INVOKE CopyBlock16, ADDR incIn2, ADDR ctrCopy
    INVOKE IncCounter128, ADDR ctrCopy
    INVOKE CheckBytes, ADDR inc2Name, ADDR ctrCopy, ADDR incOut2, 16
    INVOKE CopyBlock16, ADDR incIn3, ADDR ctrCopy
    INVOKE IncCounter128, ADDR ctrCopy
    INVOKE CheckBytes, ADDR inc3Name, ADDR ctrCopy, ADDR incOut3, 16

    ; keystream block = AES(key, counter)
    INVOKE KeyExpansion128, ADDR aesKey, ADDR roundKeys
    INVOKE AesEncryptBlock, ADDR roundKeys, ADDR ctrStart, ADDR aesOut
    INVOKE CheckBytes, ADDR t3KsName, ADDR aesOut, ADDR t3KeyStream, 16

    ; one block through AesCtr
    INVOKE CopyBlock16, ADDR t3Plain, ADDR ctrWork
    INVOKE AesCtr, ADDR aesKey, ADDR ctrStart, ADDR ctrWork, 16
    INVOKE CheckBytes, ADDR t3CtName, ADDR ctrWork, ADDR t3Cipher, 16

    ; two blocks: the counter must go from ...FEFF to ...FF00
    INVOKE CopyBlock16, ADDR t3Plain, ADDR ctrWork
    INVOKE CopyBlock16, ADDR t3Plain + 16, ADDR ctrWork + 16
    INVOKE CopyBlock16, ADDR ctrStart, ADDR ctrCopy
    INVOKE AesCtr, ADDR aesKey, ADDR ctrCopy, ADDR ctrWork, 32
    INVOKE CheckBytes, ADDR t3Ct2Name, ADDR ctrWork, ADDR t3Cipher, 32
    INVOKE CheckBytes, ADDR t3SameName, ADDR ctrCopy, ADDR ctrStart, 16
    ret
TestCtr ENDP

; ------------------------------------------------------------
; CtrTwice (S4.1, T4 helper): encrypt the first len bytes of t4Buf
; twice and check:
;   - after the first pass the bytes changed (if len > 0)
;   - after the second pass all 1000 bytes equal the original
;     (so bytes after len were never touched)
; Receives: len, pName
; ------------------------------------------------------------
CtrTwice PROC USES ecx esi edi, len:DWORD, pName:PTR BYTE
    ; t4Buf = t4Orig
    mov  esi, OFFSET t4Orig
    mov  edi, OFFSET t4Buf
    mov  ecx, T4_MAX
    cld
    rep  movsb

    INVOKE AesCtr, ADDR aesKey, ADDR ctrStart, ADDR t4Buf, len

    ; first pass must change the data (a 1-byte or longer block)
    cmp  len, 0
    je   SecondPass
    mov  esi, OFFSET t4Orig
    mov  edi, OFFSET t4Buf
    mov  ecx, len
    repe cmpsb
    jne  SecondPass                     ; some byte differs: good
    INVOKE ReportResult, pName, 0       ; nothing changed: encryption did nothing
    ret

SecondPass:
    INVOKE AesCtr, ADDR aesKey, ADDR ctrStart, ADDR t4Buf, len
    INVOKE CheckBytes, pName, ADDR t4Buf, ADDR t4Orig, T4_MAX
    ret
CtrTwice ENDP

; ------------------------------------------------------------
; TestCtrTwice (S4.1, T4): lengths 0, 1, 15, 16, 17 and 1000.
; ------------------------------------------------------------
TestCtrTwice PROC USES eax ecx
    ; t4Orig = 0, 7, 14, ... (i * 7, low byte)
    mov  ecx, 0
    mov  al, 0
FillLoop:
    mov  t4Orig[ecx], al
    add  al, 7
    inc  ecx
    cmp  ecx, T4_MAX
    jb   FillLoop

    INVOKE CtrTwice, 0, ADDR t4Len0Name
    INVOKE CtrTwice, 1, ADDR t4Len1Name
    INVOKE CtrTwice, 15, ADDR t4Len15Name
    INVOKE CtrTwice, 16, ADDR t4Len16Name
    INVOKE CtrTwice, 17, ADDR t4Len17Name
    INVOKE CtrTwice, 1000, ADDR t4Len1000Name
    ret
TestCtrTwice ENDP

; ------------------------------------------------------------
; LowBitsOnly: compare two buffers of len bytes.
; Returns: EAX = 1 if every difference is in bit 0 only
;          ((a XOR b) AND 0FEh = 0 for every byte), else 0.
;          ECX = how many bytes differ.
; ------------------------------------------------------------
LowBitsOnly PROC USES ebx edx esi edi, pA:PTR BYTE, pB:PTR BYTE, len:DWORD
    mov  esi, pA
    mov  edi, pB
    mov  ebx, 0                         ; EBX = index
    mov  ecx, 0                         ; ECX = bytes that differ
    mov  edx, 1                         ; EDX = 1 while all is fine
CompareLoop:
    cmp  ebx, len
    jae  Finished
    mov  al, [esi + ebx]
    xor  al, [edi + ebx]                ; bits that differ
    jz   NextByte                       ; no difference
    inc  ecx
    test al, 0FEh                       ; any bit other than bit 0?
    jz   NextByte
    mov  edx, 0
NextByte:
    inc  ebx
    jmp  CompareLoop
Finished:
    mov  eax, edx
    ret
LowBitsOnly ENDP

; ------------------------------------------------------------
; TestEmbed (S3.2, T8): hide a short text in a 7 x 10 picture
; (in memory), read it back, and check only bit 0 changed.
; ------------------------------------------------------------
TestEmbed PROC USES ecx
    INVOKE MakeTestBmp, 7, 10, 24, 0    ; N = 210 carriers, 3 padding bytes per row
    INVOKE MakeOutputCopy, ADDR testBmp, testBmpSize, ADDR beforePtr

    ; single bits
    INVOKE EmbedBit, ADDR testBmp, 5, 1
    INVOKE ExtractBit, ADDR testBmp, 5
    CHECK bit1Name, 1
    INVOKE EmbedBit, ADDR testBmp, 5, 0
    INVOKE ExtractBit, ADDR testBmp, 5
    CHECK bit0Name, 0

    ; the text, from carrier 0
    INVOKE EmbedBytes, ADDR testBmp, 0, ADDR t8Text, T8_LEN
    CHECK t8OkName, ERR_OK
    INVOKE ExtractBytes, ADDR testBmp, 0, ADDR t8Back, T8_LEN
    INVOKE CheckBytes, ADDR t8Name, ADDR t8Back, ADDR t8Text, T8_LEN

    ; "AB" from carrier 150 (needs carriers 150..165)
    INVOKE EmbedBytes, ADDR testBmp, 150, ADDR t8Two, 2
    INVOKE ExtractBytes, ADDR testBmp, 150, ADDR t8Back, 2
    INVOKE CheckBytes, ADDR t8StartName, ADDR t8Back, ADDR t8Two, 2

    ; compare the whole file with the copy made before hiding
    INVOKE LowBitsOnly, beforePtr, ADDR testBmp, testBmpSize
    INVOKE ReportResult, ADDR t8LowName, eax
    mov  eax, 0
    cmp  ecx, 0
    je   NoneChanged
    mov  eax, 1
NoneChanged:
    INVOKE ReportResult, ADDR t8SomeName, eax

    ; 27 bytes = 216 carriers, but the picture has only 210
    INVOKE EmbedBytes, ADDR testBmp, 0, ADDR t8Back, 27
    CHECK roomName, ERR_TOO_BIG

    INVOKE FreeBuf, beforePtr
    ret
TestEmbed ENDP

; ------------------------------------------------------------
; PaddingSame: are the row padding bytes of two pictures with the
; same width and height identical?  Padding of a row = the bytes
; from width*3 up to stride-1.
; Receives: pA, pB (width, height and bfOffBits are read from pA)
; Returns:  EAX = 1 if all padding bytes are equal, else 0
; ------------------------------------------------------------
PaddingSame PROC USES ebx ecx edx esi edi, pA:PTR BYTE, pB:PTR BYTE
    LOCAL rowBytes:DWORD, stride:DWORD, rowsLeft:DWORD
    mov  esi, pA
    add  esi, BMP_INFO_START
    mov  eax, (BMPINFOHDR PTR [esi]).biWidth
    INVOKE GetStride, eax
    mov  stride, eax
    mov  eax, (BMPINFOHDR PTR [esi]).biWidth
    imul eax, eax, 3
    mov  rowBytes, eax
    mov  eax, (BMPINFOHDR PTR [esi]).biHeight
    mov  rowsLeft, eax

    mov  esi, pA
    mov  ebx, (BMPFILEHDR PTR [esi]).bfOffBits  ; EBX = offset of the row start
RowLoop:
    cmp  rowsLeft, 0
    je   AllSame
    mov  ecx, rowBytes                  ; ECX = first padding byte in the row
PadLoop:
    cmp  ecx, stride
    jae  NextRow
    mov  edx, ebx
    add  edx, ecx                       ; EDX = file offset of this padding byte
    mov  esi, pA
    mov  edi, pB
    mov  al, [esi + edx]
    cmp  al, [edi + edx]
    jne  Different
    inc  ecx
    jmp  PadLoop
NextRow:
    add  ebx, stride
    dec  rowsLeft
    jmp  RowLoop
AllSame:
    mov  eax, 1
    ret
Different:
    mov  eax, 0
    ret
PaddingSame ENDP

; ------------------------------------------------------------
; HideCheck (T12 helper): make a width x 100 picture, hide len
; bytes with HideInCopy, and check headers, padding, cover and
; the data read back. Then check that len+1 bytes is refused.
; Receives: imgWidth, len (= capacity), and the 7 test names
; ------------------------------------------------------------
HideCheck PROC USES ecx, imgWidth:DWORD, len:DWORD, pOkName:PTR BYTE, pHdrName:PTR BYTE,
               pPadName:PTR BYTE, pCovName:PTR BYTE, pBackName:PTR BYTE, pLowName:PTR BYTE, pBigName:PTR BYTE
    INVOKE MakeTestBmp, imgWidth, 100, 24, 0
    INVOKE MakeOutputCopy, ADDR testBmp, testBmpSize, ADDR beforePtr

    INVOKE HideInCopy, ADDR testBmp, testBmpSize, ADDR sbox, len, ADDR outPtr
    INVOKE CheckEqual32, pOkName, eax, ERR_OK
    cmp  outPtr, 0
    je   NoOutput                       ; nothing to compare

    INVOKE CheckBytes, pHdrName, outPtr, ADDR testBmp, BMP_MIN_SIZE
    INVOKE PaddingSame, outPtr, ADDR testBmp
    INVOKE ReportResult, pPadName, eax
    INVOKE CheckBytes, pCovName, ADDR testBmp, beforePtr, testBmpSize
    INVOKE ExtractBytes, outPtr, HEADER_BITS, ADDR t12Back, len
    INVOKE CheckBytes, pBackName, ADDR t12Back, ADDR sbox, len
    INVOKE LowBitsOnly, ADDR testBmp, outPtr, testBmpSize
    INVOKE ReportResult, pLowName, eax
    INVOKE FreeBuf, outPtr
NoOutput:

    ; one byte more than the capacity
    mov  ecx, len
    inc  ecx
    INVOKE HideInCopy, ADDR testBmp, testBmpSize, ADDR sbox, ecx, ADDR outPtr
    INVOKE CheckEqual32, pBigName, eax, ERR_TOO_BIG
    INVOKE CheckEqual32, ADDR t12NoOutName, outPtr, 0
    INVOKE FreeBuf, beforePtr
    ret
HideCheck ENDP

; ------------------------------------------------------------
; TestHideCopy (S3.3, T12): width 5 (1 padding byte per row) and
; width 7 (3 padding bytes per row), 100 rows each.
;   width 5: N = 1500, capacity (1500-448)/8 = 131
;   width 7: N = 2100, capacity (2100-448)/8 = 206
; ------------------------------------------------------------
TestHideCopy PROC
    INVOKE HideCheck, 5, 131, ADDR t12OkName5, ADDR t12HdrName5, ADDR t12PadName5,
           ADDR t12CovName5, ADDR t12BackName5, ADDR t12LowName5, ADDR t12BigName5
    INVOKE HideCheck, 7, 206, ADDR t12OkName7, ADDR t12HdrName7, ADDR t12PadName7,
           ADDR t12CovName7, ADDR t12BackName7, ADDR t12LowName7, ADDR t12BigName7
    ret
TestHideCopy ENDP

; ------------------------------------------------------------
; FlipCarriers: XOR bit 0 of carriers first, first+2, first+4, ...
; (step 2) or every carrier (step 1) in the picture at pBmp.
; Each flipped byte then differs from the original by exactly 1.
; Receives: pBmp, first, stepSize
; ------------------------------------------------------------
FlipCarriers PROC USES eax ebx ecx esi, pBmp:PTR BYTE, first:DWORD, stepSize:DWORD
    INVOKE GetCarrierCount, pBmp
    mov  ecx, eax                       ; ECX = N
    mov  ebx, first                     ; EBX = carrier number
FlipLoop:
    cmp  ebx, ecx
    jae  Done
    INVOKE CarrierOffset, pBmp, ebx
    mov  esi, pBmp
    xor  BYTE PTR [esi + eax], 1        ; change by exactly 1
    add  ebx, stepSize
    jmp  FlipLoop
Done:
    ret
FlipCarriers ENDP

; ------------------------------------------------------------
; TestReport (S4.2, T11): picture A = 5 x 10 test picture
; (N = 150, 1 padding byte per row), picture B = a copy we change.
; ------------------------------------------------------------
TestReport PROC USES esi
    INVOKE MakeTestBmp, 5, 10, 24, 0
    INVOKE MakeOutputCopy, ADDR testBmp, testBmpSize, ADDR beforePtr
    mov  esi, beforePtr                 ; ESI = picture B

    ; identical
    INVOKE CountChanged, ADDR testBmp, esi
    CHECK t11SameCnt, 0
    INVOKE ComputeMse, ADDR testBmp, esi, ADDR mseValue
    INVOKE ComputePsnr, ADDR mseValue, ADDR psnrValue
    CHECK t11SameName, 1

    ; change a padding byte (row 0, byte 15): must not count
    xor  BYTE PTR [esi + BMP_MIN_SIZE + 15], 0FFh
    INVOKE ComputeMse, ADDR testBmp, esi, ADDR mseValue
    INVOKE ComputePsnr, ADDR mseValue, ADDR psnrValue
    CHECK t11PadName, 1

    ; half of the carriers differ by 1 (carriers 0, 2, 4, ...)
    INVOKE FlipCarriers, esi, 0, 2
    INVOKE CountChanged, ADDR testBmp, esi
    CHECK t11HalfCnt, 75
    INVOKE ComputeMse, ADDR testBmp, esi, ADDR mseValue
    INVOKE RoundScaled, ADDR mseValue, 10000
    CHECK t11HalfMse, 5000
    INVOKE ComputePsnr, ADDR mseValue, ADDR psnrValue
    CHECK t11NotSame, 0
    INVOKE RoundScaled, ADDR psnrValue, 100
    CHECK t11HalfPsnr, 5114

    ; now the other half too: all carriers differ by 1
    INVOKE FlipCarriers, esi, 1, 2
    INVOKE CountChanged, ADDR testBmp, esi
    CHECK t11AllCnt, 150
    INVOKE ComputeMse, ADDR testBmp, esi, ADDR mseValue
    INVOKE RoundScaled, ADDR mseValue, 10000
    CHECK t11AllMse, 10000
    INVOKE ComputePsnr, ADDR mseValue, ADDR psnrValue
    INVOKE RoundScaled, ADDR psnrValue, 100
    CHECK t11AllPsnr, 4813

    ; undo all flips, then make carrier 0 bigger by 12 (squared: 144)
    INVOKE FlipCarriers, esi, 0, 1
    add  BYTE PTR [esi + BMP_MIN_SIZE], 12   ; carrier 0 is the first pixel byte
    INVOKE ComputeMse, ADDR testBmp, esi, ADDR mseValue
    INVOKE RoundScaled, ADDR mseValue, 10000
    CHECK t11OneMse, 9600
    INVOKE ComputePsnr, ADDR mseValue, ADDR psnrValue
    INVOKE RoundScaled, ADDR psnrValue, 100
    CHECK t11OnePsnr, 4831

    INVOKE FreeBuf, beforePtr
    ret
TestReport ENDP

; ------------------------------------------------------------
; BytesDiffer: EAX = 1 if the two buffers differ somewhere, else 0.
; REPE CMPSB stops at the first different byte and leaves ZF = 0
; there; SETNZ turns that flag into the 0/1 answer.
; Receives: pA, pB, len
; ------------------------------------------------------------
BytesDiffer PROC USES ecx esi edi, pA:PTR BYTE, pB:PTR BYTE, len:DWORD
    mov  esi, pA
    mov  edi, pB
    mov  ecx, len
    cld
    repe cmpsb
    setnz al                            ; AL = 1 if a byte differs, 0 if all equal
    movzx eax, al                       ; EAX = 0 or 1
    ret
BytesDiffer ENDP

; ------------------------------------------------------------
; TestRandom (S4.3): two calls must give different bytes.
; The first salt and nonce are printed so you can see they change
; from one run to the next.
; ------------------------------------------------------------
TestRandom PROC
    INVOKE MakeSaltNonce, ADDR salt1, ADDR nonce1
    INVOKE MakeSaltNonce, ADDR salt2, ADDR nonce2
    INVOKE PrintText, ADDR saltText
    INVOKE PrintHexBytes, ADDR salt1, 16
    INVOKE PrintCrlf
    INVOKE PrintText, ADDR nonceText
    INVOKE PrintHexBytes, ADDR nonce1, 8
    INVOKE PrintCrlf
    INVOKE BytesDiffer, ADDR salt1, ADDR salt2, 16
    INVOKE ReportResult, ADDR saltDiffName, eax
    INVOKE BytesDiffer, ADDR nonce1, ADDR nonce2, 8
    INVOKE ReportResult, ADDR nonceDiffName, eax
    ret
TestRandom ENDP

; ------------------------------------------------------------
; TestKdf (S5.1): KDF v1 and the position seed.
; ------------------------------------------------------------
TestKdf PROC
    INVOKE KdfDerive, ADDR kdfPass1, KDF_PASS_LEN, ADDR kdfSaltA, ADDR key1
    INVOKE CheckBytes, ADDR kdfValName, ADDR key1, ADDR kdfExpected, 16
IF DEBUG
    INVOKE PrintText, ADDR keyText      ; show the derived key (debug builds only)
    INVOKE PrintHexBytes, ADDR key1, 16
    INVOKE PrintCrlf
ENDIF

    INVOKE KdfDerive, ADDR kdfPass1, KDF_PASS_LEN, ADDR kdfSaltA, ADDR key1Again
    INVOKE CheckBytes, ADDR kdfSameName, ADDR key1Again, ADDR key1, 16

    INVOKE KdfDerive, ADDR kdfPass1, KDF_PASS_LEN, ADDR kdfSaltB, ADDR key2
    INVOKE BytesDiffer, ADDR key1, ADDR key2, 16
    INVOKE ReportResult, ADDR kdfSaltName, eax

    INVOKE KdfDerive, ADDR kdfPass2, KDF_PASS_LEN, ADDR kdfSaltA, ADDR key3
    INVOKE BytesDiffer, ADDR key1, ADDR key3, 16
    INVOKE ReportResult, ADDR kdfPassName, eax

    INVOKE KdfDerive, ADDR kdfPass1, 0, ADDR kdfSaltA, ADDR key3
    INVOKE CheckBytes, ADDR kdfEmptyName, ADDR key3, ADDR kdfEmptyExp, 16

    INVOKE DerivePositionSeed, ADDR kdfExpected
    CHECK seedName, 57CB3F4Fh
    ret
TestKdf ENDP

; ------------------------------------------------------------
; RoundTrip (S5.2, T9/T12/T13): hide fileLen bytes of t9Secret in
; a width x rows test picture with HideCore, then:
;   expectHide = ERR_TOO_BIG: hiding must be refused, no output
;   expectHide = ERR_OK:      header bytes and padding unchanged,
;                             only bit 0 changed (T12), and
;                             ExtractCore gives back the same bytes
;                             and the same name
; Prints one PASS/FAIL line; on FAIL also the step and the code.
; Receives: pTag ("T9 " or "T13"), imgWidth, rows, fileLen, expectHide
; ------------------------------------------------------------
RoundTrip PROC USES ebx, pTag:PTR BYTE, imgWidth:DWORD, rows:DWORD, fileLen:DWORD, expectHide:DWORD
    LOCAL step:DWORD, code:DWORD
    mov  outPtr, 0
    mov  filePtr, 0
    INVOKE MakeTestBmp, imgWidth, rows, 24, 0

    ; "T9  width 100, 10240"
    INVOKE PrintText, pTag
    INVOKE PrintText, ADDR widthText
    INVOKE PrintDec32, imgWidth
    INVOKE PrintText, ADDR commaText
    INVOKE PrintDec32, fileLen

    mov  step, 1                        ; step 1: hide
    INVOKE HideCore, ADDR testBmp, testBmpSize, ADDR t9Secret, fileLen,
           ADDR t9FileName, ADDR t9Pass, T9_PASS_LEN, ADDR outPtr
    mov  code, eax
    cmp  eax, expectHide
    jne  Failed
    cmp  expectHide, ERR_OK
    je   HiddenOk
    mov  step, 2                        ; step 2: refused, so no output
    cmp  outPtr, 0
    jne  Failed
    mov  ebx, OFFSET refuseText
    jmp  Passed

HiddenOk:
    mov  step, 3                        ; step 3: T12 checks
    INVOKE BytesDiffer, outPtr, ADDR testBmp, BMP_MIN_SIZE
    cmp  eax, 1
    je   Failed                         ; a header byte changed
    INVOKE PaddingSame, outPtr, ADDR testBmp
    cmp  eax, 0
    je   Failed                         ; a padding byte changed
    INVOKE LowBitsOnly, ADDR testBmp, outPtr, testBmpSize
    cmp  eax, 0
    je   Failed                         ; more than bit 0 changed

    mov  step, 4                        ; step 4: extract
    INVOKE ExtractCore, outPtr, testBmpSize, ADDR t9Pass, T9_PASS_LEN,
           ADDR filePtr, ADDR fileLenBack, ADDR nameBack, ADDR crcBack
    mov  code, eax
    cmp  eax, ERR_OK
    jne  Failed

    mov  step, 5                        ; step 5: same size, bytes, name
    mov  eax, fileLenBack
    mov  code, eax
    cmp  eax, fileLen
    jne  Failed
    INVOKE BytesDiffer, filePtr, ADDR t9Secret, fileLen
    cmp  eax, 1
    je   Failed
    INVOKE Str_compare, ADDR nameBack, ADDR t9FileName
    jne  Failed
    mov  ebx, OFFSET roundText2

Passed:
    INVOKE ReportResult, ebx, 1
    jmp  FreeAll
Failed:
    INVOKE ReportResult, ADDR roundText2, 0
    INVOKE PrintText, ADDR stepText
    INVOKE PrintDec32, step
    INVOKE PrintText, ADDR codeText
    INVOKE PrintDec32, code
    INVOKE PrintCrlf
FreeAll:
    INVOKE FreeBuf, outPtr
    INVOKE FreeBuf, filePtr
    mov  outPtr, 0
    mov  filePtr, 0
    ret
RoundTrip ENDP

; ------------------------------------------------------------
; SizeSet: RoundTrip with 0, 1, 100 and 10240 bytes, exactly the
; capacity, and capacity + 1 (must be refused), for one picture size.
; ------------------------------------------------------------
SizeSet PROC, pTag:PTR BYTE, imgWidth:DWORD, rows:DWORD
    INVOKE RoundTrip, pTag, imgWidth, rows, 0, ERR_OK
    INVOKE RoundTrip, pTag, imgWidth, rows, 1, ERR_OK
    INVOKE RoundTrip, pTag, imgWidth, rows, 100, ERR_OK
    INVOKE RoundTrip, pTag, imgWidth, rows, 10240, ERR_OK

    ; file size that makes payloadLen = capacity exactly
    INVOKE MakeTestBmp, imgWidth, rows, 24, 0
    INVOKE GetCarrierCount, ADDR testBmp
    INVOKE GetCapacity, eax
    sub  eax, T9_NAME_LEN + PAYLOAD_EXTRA
    mov  exactLen, eax
    INVOKE RoundTrip, pTag, imgWidth, rows, exactLen, ERR_OK
    mov  eax, exactLen
    inc  eax
    INVOKE RoundTrip, pTag, imgWidth, rows, eax, ERR_TOO_BIG
    ret
SizeSet ENDP

; ------------------------------------------------------------
; NameCheck: hide 5 bytes under a strange stored name, extract,
; and compare the result code (and the name if OK).
; Receives: pStored = name given to HideCore, expected = result,
;           pExpName = expected name after extraction (if OK), pTestName
; ------------------------------------------------------------
NameCheck PROC, pStored:PTR BYTE, expected:DWORD, pExpName:PTR BYTE, pTestName:PTR BYTE
    INVOKE MakeTestBmp, 100, 30, 24, 0
    INVOKE HideCore, ADDR testBmp, testBmpSize, ADDR t9Secret, 5,
           pStored, ADDR t9Pass, T9_PASS_LEN, ADDR outPtr
    INVOKE ExtractCore, outPtr, testBmpSize, ADDR t9Pass, T9_PASS_LEN,
           ADDR filePtr, ADDR fileLenBack, ADDR nameBack, ADDR crcBack
    cmp  eax, expected
    jne  Failed
    cmp  eax, ERR_OK
    jne  Passed
    INVOKE Str_compare, ADDR nameBack, pExpName
    jne  Failed
Passed:
    INVOKE ReportResult, pTestName, 1
    jmp  Done
Failed:
    INVOKE ReportResult, pTestName, 0
Done:
    INVOKE FreeBuf, outPtr
    INVOKE FreeBuf, filePtr
    mov  outPtr, 0
    mov  filePtr, 0
    ret
NameCheck ENDP

; ------------------------------------------------------------
; TestVault (S5.2): the whole pipeline.
;   T9  round trips in a 100 x 280 picture (no padding)
;   T13 the same with widths 5 and 7 (real padding)
;   T10 wrong password: error 6 and no file
;   plus: error 5 on a plain picture, damaged header/payload,
;   unsafe stored names, FileNamePart
; ------------------------------------------------------------
TestVault PROC USES ecx
    ; secret data: 0, 13, 26, ... (i * 13, low byte)
    mov  ecx, 0
    mov  al, 0
FillLoop:
    mov  t9Secret[ecx], al
    add  al, 13
    inc  ecx
    cmp  ecx, T9_SECRET_MAX
    jb   FillLoop

    ; ---- FileNamePart ----
    INVOKE FileNamePart, ADDR fnPath1
    CHECK fn1Name, OFFSET fnPath1 + 10
    INVOKE FileNamePart, ADDR fnPath2
    CHECK fn2Name, OFFSET fnPath2 + 2
    INVOKE FileNamePart, ADDR fnPath3
    CHECK fn3Name, OFFSET fnPath3
    INVOKE FileNamePart, ADDR fnPath4
    CHECK fn4Name, OFFSET fnPath4 + 4

    ; ---- T9 and T13 (with T12 inside every round trip) ----
    INVOKE SizeSet, ADDR t9Tag, 100, 280     ; N = 84000
    INVOKE SizeSet, ADDR t13Tag, 5, 5500     ; N = 82500, 1 padding byte per row
    INVOKE SizeSet, ADDR t13Tag, 7, 3930     ; N = 82530, 3 padding bytes per row

    ; ---- wrong password, in memory (T10) ----
    INVOKE MakeTestBmp, 100, 30, 24, 0       ; N = 9000
    INVOKE HideCore, ADDR testBmp, testBmpSize, ADDR t9Secret, 100,
           ADDR t9FileName, ADDR t9Pass, T9_PASS_LEN, ADDR outPtr
    INVOKE ExtractCore, outPtr, testBmpSize, ADDR t9Wrong, T9_PASS_LEN,
           ADDR filePtr, ADDR fileLenBack, ADDR nameBack, ADDR crcBack
    mov  ecx, 0
    cmp  eax, ERR_BAD_PASSWORD
    jne  WrongDone
    cmp  filePtr, 0
    jne  WrongDone
    mov  ecx, 1
WrongDone:
    INVOKE ReportResult, ADDR wrongMemName, ecx

    ; ---- same file hidden twice: different pictures ----
    INVOKE HideCore, ADDR testBmp, testBmpSize, ADDR t9Secret, 100,
           ADDR t9FileName, ADDR t9Pass, T9_PASS_LEN, ADDR out2Ptr
    INVOKE BytesDiffer, outPtr, out2Ptr, testBmpSize
    INVOKE ReportResult, ADDR saltName, eax
    INVOKE FreeBuf, out2Ptr

    ; ---- one header bit changed (carrier 100 is in the salt) ----
    INVOKE MakeOutputCopy, outPtr, testBmpSize, ADDR out2Ptr
    INVOKE ExtractBit, out2Ptr, 100
    xor  eax, 1
    INVOKE EmbedBit, out2Ptr, 100, eax
    INVOKE ExtractCore, out2Ptr, testBmpSize, ADDR t9Pass, T9_PASS_LEN,
           ADDR filePtr, ADDR fileLenBack, ADDR nameBack, ADDR crcBack
    CHECK hdrBadName, ERR_NO_VAULT
    INVOKE FreeBuf, out2Ptr

    ; ---- every payload carrier changed ----
    INVOKE FlipCarriers, outPtr, HEADER_BITS, 1
    INVOKE ExtractCore, outPtr, testBmpSize, ADDR t9Pass, T9_PASS_LEN,
           ADDR filePtr, ADDR fileLenBack, ADDR nameBack, ADDR crcBack
    CHECK payBadName, ERR_BAD_PASSWORD
    INVOKE FreeBuf, outPtr
    mov  outPtr, 0

    ; ---- plain picture ----
    INVOKE MakeTestBmp, 100, 30, 24, 0
    INVOKE ExtractCore, ADDR testBmp, testBmpSize, ADDR t9Pass, T9_PASS_LEN,
           ADDR filePtr, ADDR fileLenBack, ADDR nameBack, ADDR crcBack
    CHECK plainName, ERR_NO_VAULT

    ; ---- unsafe stored names ----
    INVOKE NameCheck, ADDR nameDots, ERR_BAD_PASSWORD, ADDR nameDots, ADDR dotsName
    INVOKE NameCheck, ADDR nameSlash, ERR_BAD_PASSWORD, ADDR nameSlash, ADDR slashName
    INVOKE NameCheck, ADDR nameEvil, ERR_OK, ADDR nameEvilOut, ADDR evilName
    ret
TestVault ENDP

; ------------------------------------------------------------
; TestVaultFiles (S5.2, T10): HideFile and ExtractFile with real
; files in the current folder. A wrong password must not create
; the output file. All test files are deleted at the end.
; ------------------------------------------------------------
TestVaultFiles PROC USES ecx
    INVOKE DeleteFile, ADDR t10Secret
    INVOKE DeleteFile, ADDR t10Out
    INVOKE MakeTestBmp, 100, 30, 24, 0
    INVOKE SaveFile, ADDR t10Cover, ADDR testBmp, testBmpSize
    INVOKE SaveFile, ADDR t10Secret, ADDR t8Text, T8_LEN

    INVOKE HideFile, ADDR t10Secret, ADDR t10Cover, ADDR t10Cover, ADDR t9Pass, 0, 0
    CHECK t10SameName, ERR_INPUT
    INVOKE HideFile, ADDR t10Secret, ADDR t10Cover, ADDR t10Out, ADDR t9Pass, ADDR hideLenBack, ADDR hideCrcBack
    CHECK t10HideName, ERR_OK
    INVOKE CheckEqual32, ADDR hideLenName, hideLenBack, 39
    INVOKE CalcCrc32, ADDR t8Text, T8_LEN
    INVOKE CheckEqual32, ADDR hideCrcName, hideCrcBack, eax
    INVOKE DeleteFile, ADDR t10Secret   ; extraction must make it again

    INVOKE ExtractFile, ADDR t10Out, ADDR emptyFolder, ADDR t9Wrong
    CHECK t10WrongName, ERR_BAD_PASSWORD
    INVOKE LoadFile, ADDR t10Secret, ADDR filePtr, ADDR fileLenBack
    CHECK t10NoneName, ERR_FILE
    INVOKE FreeBuf, filePtr

    INVOKE ExtractFile, ADDR t10Cover, ADDR emptyFolder, ADDR t9Pass
    CHECK t10PlainName, ERR_NO_VAULT

    INVOKE ExtractFile, ADDR t10Out, ADDR emptyFolder, ADDR t9Pass
    CHECK t10RightName, ERR_OK
    INVOKE LoadFile, ADDR t10Secret, ADDR filePtr, ADDR fileLenBack
    mov  ecx, 0
    cmp  eax, ERR_OK
    jne  BackDone
    cmp  fileLenBack, T8_LEN
    jne  BackDone
    INVOKE BytesDiffer, filePtr, ADDR t8Text, T8_LEN
    cmp  eax, 0
    jne  BackDone
    mov  ecx, 1
BackDone:
    INVOKE ReportResult, ADDR t10BackName, ecx
    INVOKE FreeBuf, filePtr
    mov  filePtr, 0

    INVOKE DeleteFile, ADDR t10Cover
    INVOKE DeleteFile, ADDR t10Secret
    INVOKE DeleteFile, ADDR t10Out
    ret
TestVaultFiles ENDP

; ------------------------------------------------------------
; TestSafeExt: the safe-extension check used before a file is opened
; automatically after Extract (menu only). Case does not matter, only
; the LAST extension counts, and no extension or "" is unsafe.
; ------------------------------------------------------------
TestSafeExt PROC
    INVOKE IsSafeExtension, ADDR se1Path
    CHECK se1Name, 1
    INVOKE IsSafeExtension, ADDR se2Path
    CHECK se2Name, 1
    INVOKE IsSafeExtension, ADDR se3Path
    CHECK se3Name, 1
    INVOKE IsSafeExtension, ADDR se4Path
    CHECK se4Name, 1
    INVOKE IsSafeExtension, ADDR se5Path
    CHECK se5Name, 0
    INVOKE IsSafeExtension, ADDR se6Path
    CHECK se6Name, 0
    INVOKE IsSafeExtension, ADDR se7Path
    CHECK se7Name, 0
    INVOKE IsSafeExtension, ADDR se8Path
    CHECK se8Name, 0
    INVOKE IsSafeExtension, ADDR se9Path
    CHECK se9Name, 0
    INVOKE IsSafeExtension, ADDR se10Path
    CHECK se10Name, 0
    INVOKE IsSafeExtension, ADDR se11Path
    CHECK se11Name, 0
    INVOKE IsSafeExtension, ADDR se12Path
    CHECK se12Name, 0
    ret
TestSafeExt ENDP

; ------------------------------------------------------------
; TestCancel (S8.1, T15): ESC cancel without a real key press.
; testCancelAt = 1 makes ProgressStep answer "cancelled" after the
; first payload byte, exactly like a real ESC press would.
;   1. hide normally (a picture to extract from)
;   2. extract with the flag: error 9, no extracted file
;   3. hide with the flag: error 9, no output picture
;   4. flag back to 0: hiding works again
; All test files are deleted at the end.
; ------------------------------------------------------------
TestCancel PROC
    INVOKE DeleteFile, ADDR t15Out
    INVOKE MakeTestBmp, 100, 30, 24, 0
    INVOKE SaveFile, ADDR t15Cover, ADDR testBmp, testBmpSize
    INVOKE SaveFile, ADDR t15Secret, ADDR t8Text, T8_LEN

    ; ---- 1. a picture with hidden data ----
    INVOKE HideFile, ADDR t15Secret, ADDR t15Cover, ADDR t15Out, ADDR t9Pass, 0, 0
    CHECK t15SetupName, ERR_OK

    ; ---- 2. cancelled extract ----
    INVOKE DeleteFile, ADDR t15Secret   ; extraction would make it again
    mov  testCancelAt, 1                ; "ESC" after 1 payload byte
    INVOKE ExtractFile, ADDR t15Out, ADDR emptyFolder, ADDR t9Pass
    CHECK t15ExtName, ERR_CANCELLED
    INVOKE LoadFile, ADDR t15Secret, ADDR filePtr, ADDR fileLenBack
    CHECK t15ExtNone, ERR_FILE
    INVOKE FreeBuf, filePtr

    ; ---- 3. cancelled hide ----
    INVOKE SaveFile, ADDR t15Secret, ADDR t8Text, T8_LEN
    INVOKE DeleteFile, ADDR t15Out
    INVOKE HideFile, ADDR t15Secret, ADDR t15Cover, ADDR t15Out, ADDR t9Pass, 0, 0
    CHECK t15HideName, ERR_CANCELLED
    INVOKE LoadFile, ADDR t15Out, ADDR filePtr, ADDR fileLenBack
    CHECK t15HideNone, ERR_FILE
    INVOKE FreeBuf, filePtr
    mov  filePtr, 0

    ; ---- 4. no flag: works again ----
    mov  testCancelAt, 0
    INVOKE HideFile, ADDR t15Secret, ADDR t15Cover, ADDR t15Out, ADDR t9Pass, 0, 0
    CHECK t15AgainName, ERR_OK

    INVOKE DeleteFile, ADDR t15Cover
    INVOKE DeleteFile, ADDR t15Secret
    INVOKE DeleteFile, ADDR t15Out
    ret
TestCancel ENDP

; ------------------------------------------------------------
; MaskOf: ScatterStart for M positions, return the walker's mask.
; ------------------------------------------------------------
MaskOf PROC, positions:DWORD
    INVOKE ScatterStart, ADDR walkT, 1, positions
    mov  eax, walkT.bitMask
    ret
MaskOf ENDP

; ------------------------------------------------------------
; WalkCheck (S6.1, T6): take M positions from the walker and mark
; each one in the seenBits bitmap. BT first tests the bit (copies it
; into the carry flag): CF = 1 means "seen before" = a repeat.
; Otherwise BTS sets the bit to mark the position as seen.
; M distinct values all below M means every value came once.
; Receives: positions = M, seed
; ------------------------------------------------------------
WalkCheck PROC USES ebx ecx, positions:DWORD, seed:DWORD
    INVOKE PrintText, ADDR t6Text1      ; "T6 ... M = 1000, seed 12345678"
    INVOKE PrintDec32, positions
    INVOKE PrintText, ADDR t6Text2
    INVOKE PrintHex32, seed

    INVOKE WipeBytes, ADDR seenBits, BITMAP_DWORDS * 4
    INVOKE ScatterStart, ADDR walkT, seed, positions
    mov  ecx, positions
NextPos:
    INVOKE ScatterNext, ADDR walkT      ; EAX = v
    cmp  eax, positions
    jae  Bad                            ; out of range
    mov  ebx, eax
    shr  ebx, 5                         ; DWORD number = v / 32
    push eax
    and  eax, 31                        ; bit number inside it = v MOD 32
    bt   seenBits[ebx*4], eax           ; BT: copy the bit into CF (no change)
    jc   AlreadySeen                    ; CF = 1: seen before
    bts  seenBits[ebx*4], eax           ; BTS: set the bit (CF = old bit = 0)
AlreadySeen:
    pop  eax                            ; (POP does not change the flags)
    jc   Bad                            ; it was already set: repeat
    dec  ecx
    jnz  NextPos
    INVOKE ReportResult, ADDR t6Empty, 1
    ret
Bad:
    INVOKE ReportResult, ADDR t6Empty, 0
    INVOKE PrintText, ADDR t6BadText
    INVOKE PrintDec32, eax
    INVOKE PrintCrlf
    ret
WalkCheck ENDP

; ------------------------------------------------------------
; ChangedCarriers: how many carriers first..last-1 differ between
; two pictures of the same size.
; Returns: EAX = count
; ------------------------------------------------------------
ChangedCarriers PROC USES ebx ecx edx esi edi, pA:PTR BYTE, pB:PTR BYTE, first:DWORD, last:DWORD
    mov  ebx, first
    mov  ecx, 0
CarrLoop:
    cmp  ebx, last
    jae  Done
    INVOKE CarrierOffset, pA, ebx
    mov  esi, pA
    mov  edi, pB
    mov  dl, [esi + eax]
    cmp  dl, [edi + eax]
    je   Same
    inc  ecx
Same:
    inc  ebx
    jmp  CarrLoop
Done:
    mov  eax, ecx
    ret
ChangedCarriers ENDP

; ------------------------------------------------------------
; TestScatter (S6.1, T6): LCG known values, masks, the walker
; permutation test, and that a real payload is spread out.
; ------------------------------------------------------------
TestScatter PROC USES ecx
    mov  lcgState, 0
    INVOKE LcgNext, ADDR lcgState
    CHECK lcg1Name, 3C6EF35Fh
    INVOKE LcgNext, ADDR lcgState
    CHECK lcg2Name, 47502932h
    INVOKE LcgNext, ADDR lcgState
    CHECK lcg3Name, 0D1CCF6E9h
    mov  lcgState, 12345678h
    INVOKE LcgNext, ADDR lcgState
    CHECK lcg4Name, 75432777h

    INVOKE MaskOf, 1
    CHECK mask1Name, 1
    INVOKE MaskOf, 2
    CHECK mask2Name, 1
    INVOKE MaskOf, 3
    CHECK mask3Name, 3
    INVOKE MaskOf, 100
    CHECK mask100Name, 127
    INVOKE MaskOf, 128
    CHECK mask128Name, 127
    INVOKE MaskOf, 129
    CHECK mask129Name, 255

    INVOKE WalkCheck, 1, 12345678h
    INVOKE WalkCheck, 2, 12345678h
    INVOKE WalkCheck, 3, 12345678h
    INVOKE WalkCheck, 100, 12345678h
    INVOKE WalkCheck, 1000, 12345678h
    INVOKE WalkCheck, 12345, 12345678h
    INVOKE WalkCheck, 12345, 0          ; a second seed
    INVOKE WalkCheck, 12345, 57CB3F4Fh  ; the seed from the KDF test

    ; a real payload: 100 bytes = 800 bits in N = 84000 carriers.
    ; In plain order only carriers 448..1247 could change.
    INVOKE MakeTestBmp, 100, 280, 24, 0
    INVOKE HideCore, ADDR testBmp, testBmpSize, ADDR t9Secret, 100 - T9_NAME_LEN - PAYLOAD_EXTRA,
           ADDR t9FileName, ADDR t9Pass, T9_PASS_LEN, ADDR outPtr
    INVOKE ChangedCarriers, ADDR testBmp, outPtr, 42000, 84000
    mov  ecx, 0
    cmp  eax, 0
    je   SpreadDone
    mov  ecx, 1
SpreadDone:
    INVOKE ReportResult, ADDR spreadName, ecx
    INVOKE ChangedCarriers, ADDR testBmp, outPtr, HEADER_BITS, HEADER_BITS + 800
    mov  ecx, 0
    cmp  eax, 200                       ; plain order would change about 400 here
    jae  LowDone
    mov  ecx, 1
LowDone:
    INVOKE ReportResult, ADDR lowName, ecx
    INVOKE FreeBuf, outPtr
    mov  outPtr, 0
    ret
TestScatter ENDP

; ------------------------------------------------------------
; SetNumLabel: make labNum = "eNN" for NN = 00..99.
; ------------------------------------------------------------
SetNumLabel PROC USES eax ebx edx, number:DWORD
    mov  eax, number
    mov  edx, 0
    mov  ebx, 10
    div  ebx                            ; EAX = tens, EDX = ones
    add  al, '0'
    mov  labNum[1], al
    add  dl, '0'
    mov  labNum[2], dl
    ret
SetNumLabel ENDP

; ------------------------------------------------------------
; AddFour: empty the catalog and add the 4 test entries:
;   0 delta   300 bytes  2026-12-01
;   1 alpha   100 bytes  2026-12-15
;   2 charlie 200 bytes  2026-11-10
;   3 bravo   400 bytes  2026-12-05
; Returns: ECX = 1 if all 4 adds returned ERR_OK, else 0
; ------------------------------------------------------------
AddFour PROC
    INVOKE CatClear
    mov  ecx, 1
    INVOKE CatAddDated, ADDR labDelta, ADDR picD, 300, 0DDDDh, 20261201
    cmp  eax, ERR_OK
    je   Ok1
    mov  ecx, 0
Ok1:
    INVOKE CatAddDated, ADDR labAlpha, ADDR picA, 100, 0AAAAh, 20261215
    cmp  eax, ERR_OK
    je   Ok2
    mov  ecx, 0
Ok2:
    INVOKE CatAddDated, ADDR labCharlie, ADDR picC, 200, 0CCCCh, 20261110
    cmp  eax, ERR_OK
    je   Ok3
    mov  ecx, 0
Ok3:
    INVOKE CatAddDated, ADDR labBravo, ADDR picB, 400, 0BBBBh, 20261205
    cmp  eax, ERR_OK
    je   Ok4
    mov  ecx, 0
Ok4:
    ret
AddFour ENDP

; ------------------------------------------------------------
; TestCatalogBasic (S6.2, T14): add, list, remove, full.
; ------------------------------------------------------------
TestCatalogBasic PROC USES ebx ecx esi
    INVOKE AddFour
    cmp  catCount, 4
    je   CountOk
    mov  ecx, 0
CountOk:
    INVOKE ReportResult, ADDR t14AddName, ecx

    ; entry 1 = alpha, with all its fields
    mov  esi, OFFSET catEntries + SIZEOF CATENTRY
    mov  ecx, 0
    INVOKE Str_compare, esi, ADDR labAlpha
    jne  FieldsDone
    lea  eax, (CATENTRY PTR [esi]).imagePath
    INVOKE Str_compare, eax, ADDR picA
    jne  FieldsDone
    cmp  (CATENTRY PTR [esi]).payloadBytes, 100
    jne  FieldsDone
    cmp  (CATENTRY PTR [esi]).fileCrc, 0AAAAh
    jne  FieldsDone
    cmp  (CATENTRY PTR [esi]).dateStamp, 20261215
    jne  FieldsDone
    mov  ecx, 1
FieldsDone:
    INVOKE ReportResult, ADDR t14LabName, ecx

    INVOKE PrintText, ADDR t14ListText
    INVOKE PrintCrlf
    INVOKE CatList

    ; label checks (the catalog has 4 entries, so it is not full)
    INVOKE CatAddDated, ADDR labEmpty, ADDR picA, 1, 1, 20261212
    CHECK t14EmptyName, ERR_INPUT
    INVOKE CatAddDated, ADDR labLong, ADDR picA, 1, 1, 20261212
    CHECK t14LongName, ERR_INPUT
    INVOKE CatAddDated, ADDR labMax, ADDR picA, 1, 1, 20261212
    CHECK t14MaxName, ERR_OK

    ; remove entry 0 (delta): alpha, charlie, bravo, max move down
    INVOKE CatRemove, 0
    mov  ecx, 0
    cmp  eax, ERR_OK
    jne  RemDone
    cmp  catCount, 4
    jne  RemDone
    INVOKE Str_compare, ADDR catEntries, ADDR labAlpha
    jne  RemDone
    INVOKE Str_compare, ADDR catEntries + 2 * SIZEOF CATENTRY, ADDR labBravo
    jne  RemDone
    mov  ecx, 1
RemDone:
    INVOKE ReportResult, ADDR t14RemName, ecx
    INVOKE CatRemove, catCount          ; one past the last entry
    CHECK t14RemBad, ERR_INPUT

    ; full: 32 entries fit, the 33rd does not
    INVOKE CatClear
    mov  ebx, 0
    mov  ecx, 1
FillLoop:
    INVOKE SetNumLabel, ebx
    INVOKE CatAddDated, ADDR labNum, ADDR picA, ebx, ebx, 20261212
    cmp  eax, ERR_OK
    je   FillNext
    mov  ecx, 0
FillNext:
    inc  ebx
    cmp  ebx, CAT_MAX
    jb   FillLoop
    INVOKE CatAddDated, ADDR labZulu, ADDR picA, 1, 1, 20261212
    cmp  eax, ERR_CATALOG_FULL
    je   FullOk
    mov  ecx, 0
FullOk:
    INVOKE ReportResult, ADDR t14FullName, ecx
    INVOKE CheckEqual32, ADDR t14CountName, catCount, CAT_MAX
    ret
TestCatalogBasic ENDP

; ------------------------------------------------------------
; TestCatalogSort (S7.1, T14): QuickSort by each key and
; BinarySearch hits and misses.
; ------------------------------------------------------------
TestCatalogSort PROC USES ebx ecx
    INVOKE AddFour
    INVOKE CatSortBy, SORT_LABEL
    INVOKE CheckBytes, ADDR sortLabName, ADDR catOrder, ADDR ordLabel, 16
    INVOKE CatSortBy, SORT_SIZE
    INVOKE CheckBytes, ADDR sortSizeName, ADDR catOrder, ADDR ordSize, 16
    INVOKE CatSortBy, SORT_DATE
    INVOKE CheckBytes, ADDR sortDateName, ADDR catOrder, ADDR ordDate, 16
    INVOKE CatSortBy, 3
    CHECK sortBadName, ERR_INPUT

    INVOKE CatSortBy, SORT_LABEL
    INVOKE BinarySearch, ADDR labCharlie
    CHECK bsCharName, 2
    INVOKE BinarySearch, ADDR labBravo
    CHECK bsBravoName, 3
    INVOKE BinarySearch, ADDR labAlpha
    CHECK bsAlphaName, 1
    INVOKE BinarySearch, ADDR labDelta
    CHECK bsDeltaName, 0
    INVOKE BinarySearch, ADDR labZulu
    CHECK bsZuluName, -1
    INVOKE BinarySearch, ADDR labAlph
    CHECK bsAlphName, -1
    INVOKE BinarySearch, ADDR labEmpty
    CHECK bsEmptyName, -1
    INVOKE BinarySearch, ADDR labLong
    CHECK bsLongName, -1

    INVOKE CatClear
    INVOKE CatSortBy, SORT_LABEL
    INVOKE BinarySearch, ADDR labAlpha
    CHECK bsNoneName, -1

    ; 32 entries added in reverse: entry k has label e(31-k), size 31-k
    mov  ebx, CAT_MAX - 1
RevLoop:
    INVOKE SetNumLabel, ebx
    INVOKE CatAddDated, ADDR labNum, ADDR picA, ebx, 0, 20261212
    mov  ecx, CAT_MAX - 1
    sub  ecx, ebx                       ; ECX = k (this entry's index)
    mov  ordReverse[ebx*4], ecx         ; place ebx in sorted order holds entry k
    dec  ebx
    jns  RevLoop                        ; until EBX goes below 0
    INVOKE CatSortBy, SORT_LABEL
    INVOKE CheckBytes, ADDR rev32LName, ADDR catOrder, ADDR ordReverse, CAT_MAX * 4
    INVOKE BinarySearch, ADDR labE17
    CHECK bsE17Name, 14
    INVOKE CatSortBy, SORT_SIZE
    INVOKE CheckBytes, ADDR rev32SName, ADDR catOrder, ADDR ordReverse, CAT_MAX * 4

    ; all the same date: the result must still hold each index once
    INVOKE CatSortBy, SORT_DATE
    INVOKE WipeBytes, ADDR seenBits, 4
    mov  ecx, 0
    mov  ebx, 1                         ; EBX = 1 while all is fine
SameLoop:
    mov  eax, catOrder[ecx*4]
    cmp  eax, CAT_MAX
    jae  SameBad
    bts  seenBits, eax                  ; old bit -> CF
    jnc  SameNext
SameBad:
    mov  ebx, 0                         ; out of range or seen twice
SameNext:
    inc  ecx
    cmp  ecx, CAT_MAX
    jb   SameLoop
    INVOKE ReportResult, ADDR sameKeyName, ebx
    ret
TestCatalogSort ENDP

; ------------------------------------------------------------
; LoadDamaged: write the first fileLen bytes of catWork to the
; temporary catalog file, fill the catalog (AddFour), then CatLoad.
; PASS if CatLoad gives ERR_CATALOG_BAD and the catalog is empty.
; Afterwards catWork is a fresh copy of the good file again.
; ------------------------------------------------------------
LoadDamaged PROC USES ecx esi edi, pName:PTR BYTE, fileLen:DWORD
    INVOKE SaveFile, ADDR t14CatFile, ADDR catWork, fileLen
    INVOKE AddFour
    INVOKE CatLoad, ADDR t14CatFile
    mov  ecx, 0
    cmp  eax, ERR_CATALOG_BAD
    jne  Report
    cmp  catCount, 0
    jne  Report
    mov  ecx, 1
Report:
    INVOKE ReportResult, pName, ecx
    mov  esi, OFFSET catGood            ; undo the damage for the next test
    mov  edi, OFFSET catWork
    mov  ecx, CAT4_SIZE
    cld
    rep  movsb
    ret
LoadDamaged ENDP

; ------------------------------------------------------------
; TestCatalogFile (S7.2, T14): CatSave / CatLoad with a temporary
; file gv_t14.cat (never vault.cat), deleted at the end.
; ------------------------------------------------------------
TestCatalogFile PROC USES ebx ecx esi edi
    INVOKE DeleteFile, ADDR t14CatFile

    ; save 4 entries and keep a copy of them
    INVOKE AddFour
    mov  esi, OFFSET catEntries
    mov  edi, OFFSET catSnap
    mov  ecx, 4 * SIZEOF CATENTRY
    cld
    rep  movsb
    INVOKE CatSave, ADDR t14CatFile
    CHECK catSaveName, ERR_OK

    ; look at the file itself
    mov  catFileBack, 0
    mov  catFileLen, 0
    INVOKE LoadFile, ADDR t14CatFile, ADDR catFileBack, ADDR catFileLen
    INVOKE CheckEqual32, ADDR saveSizeName, catFileLen, CAT4_SIZE
    mov  ebx, 0                         ; EBX = 1 if the head is right
    mov  esi, catFileBack
    cmp  esi, 0
    je   HeadDone                       ; the file could not be read
    cmp  catFileLen, CAT4_SIZE
    jne  HeadDone
    cmp  DWORD PTR [esi], CAT_MAGIC
    jne  HeadDone
    cmp  DWORD PTR [esi + 4], 4
    jne  HeadDone
    mov  ebx, 1
    mov  edi, OFFSET catGood            ; keep the good file for the damage tests
    mov  ecx, CAT4_SIZE
    cld
    rep  movsb
    mov  esi, OFFSET catGood            ; and a copy we can damage
    mov  edi, OFFSET catWork
    mov  ecx, CAT4_SIZE
    rep  movsb
HeadDone:
    INVOKE ReportResult, ADDR saveHeadName, ebx
    INVOKE FreeBuf, catFileBack

    ; load it back into an empty catalog
    INVOKE CatClear
    INVOKE CatLoad, ADDR t14CatFile
    mov  ecx, 0
    cmp  eax, ERR_OK
    jne  LoadDone
    cmp  catCount, 4
    jne  LoadDone
    mov  ecx, 1
LoadDone:
    INVOKE ReportResult, ADDR catLoadName, ecx
    INVOKE CheckBytes, ADDR loadSameName, ADDR catEntries, ADDR catSnap, 4 * SIZEOF CATENTRY
    INVOKE CatSortBy, SORT_LABEL
    INVOKE BinarySearch, ADDR labCharlie
    CHECK loadSrchName, 2

    ; an empty catalog
    INVOKE CatClear
    INVOKE CatSave, ADDR t14CatFile
    mov  ebx, eax
    INVOKE AddFour
    INVOKE CatLoad, ADDR t14CatFile
    mov  ecx, 0
    cmp  ebx, ERR_OK
    jne  EmptyDone
    cmp  eax, ERR_OK
    jne  EmptyDone
    cmp  catCount, 0
    jne  EmptyDone
    mov  ecx, 1
EmptyDone:
    INVOKE ReportResult, ADDR emptyRtName, ecx

    ; damaged files (catWork starts as a copy of the good 4-entry file)
    mov  catWork[0], 'X'                ; "XVCT"
    INVOKE LoadDamaged, ADDR dmgMagic, CAT4_SIZE
    mov  DWORD PTR catWork[4], CAT_MAX + 1
    INVOKE LoadDamaged, ADDR dmgCount, CAT4_SIZE
    INVOKE LoadDamaged, ADDR dmgShort, CAT4_SIZE - 1
    INVOKE LoadDamaged, ADDR dmgLong, CAT4_SIZE + 1
    INVOKE LoadDamaged, ADDR dmgHead, 3
    INVOKE LoadDamaged, ADDR dmgZero, 0
    mov  catWork[8 + LABEL_SIZE - 1], 'x'   ; last byte of entry 0's label
    INVOKE LoadDamaged, ADDR dmgLabel, CAT4_SIZE
    mov  catWork[8], 0                  ; entry 0's label is now ""
    INVOKE LoadDamaged, ADDR dmgNoLabel, CAT4_SIZE

    ; a missing file
    INVOKE DeleteFile, ADDR t14CatFile
    INVOKE AddFour
    INVOKE CatLoad, ADDR t14CatFile
    mov  ecx, 0
    cmp  eax, ERR_OK
    jne  MissDone
    cmp  catCount, 0
    jne  MissDone
    mov  ecx, 1
MissDone:
    INVOKE ReportResult, ADDR missName, ecx

    INVOKE CatSave, ADDR t14BadPath
    CHECK badPathName, ERR_WRITE
    INVOKE DeleteFile, ADDR t14CatFile  ; clean up
    ret
TestCatalogFile ENDP

; ------------------------------------------------------------
; TestCatalogRecord (S7.3, T14): CatRecordHide adds the entry that
; menu 1 adds after a hide, and saves it (to gv_t14.cat here).
; ------------------------------------------------------------
TestCatalogRecord PROC USES ebx ecx edx esi
    INVOKE DeleteFile, ADDR t14CatFile
    INVOKE CatClear
    INVOKE CatRecordHide, ADDR labNote, ADDR recPic, 60, 12345678h, ADDR t14CatFile
    mov  ecx, 0
    cmp  eax, ERR_OK
    jne  OkDone
    cmp  catCount, 1
    jne  OkDone
    mov  ecx, 1
OkDone:
    INVOKE ReportResult, ADDR recOkName, ecx

    mov  esi, OFFSET catEntries         ; ESI = entry 0
    INVOKE GetFullPathName, ADDR recPic, PATH_SIZE, ADDR recFull, 0
    lea  eax, (CATENTRY PTR [esi]).imagePath
    mov  ecx, 0
    INVOKE Str_compare, eax, ADDR recFull
    jne  PathDone
    mov  ecx, 1
PathDone:
    INVOKE ReportResult, ADDR recPathName, ecx

    mov  ecx, 0
    INVOKE Str_compare, esi, ADDR labNote
    jne  DataDone
    cmp  (CATENTRY PTR [esi]).payloadBytes, 60
    jne  DataDone
    cmp  (CATENTRY PTR [esi]).fileCrc, 12345678h
    jne  DataDone
    mov  ecx, 1
DataDone:
    INVOKE ReportResult, ADDR recDataName, ecx
    INVOKE TodayStamp
    INVOKE CheckEqual32, ADDR recDateName, (CATENTRY PTR [esi]).dateStamp, eax

    ; TodayStamp: year 2000..2999, month 1..12, day 1..31
    INVOKE TodayStamp
    mov  ecx, 0
    cmp  eax, 20000101
    jb   TodayDone
    cmp  eax, 29991231
    ja   TodayDone
    mov  edx, 0
    mov  ebx, 100
    div  ebx                            ; EAX = YYYYMM, EDX = day
    cmp  edx, 1
    jb   TodayDone
    cmp  edx, 31
    ja   TodayDone
    mov  edx, 0
    div  ebx                            ; EDX = month
    cmp  edx, 1
    jb   TodayDone
    cmp  edx, 12
    ja   TodayDone
    mov  ecx, 1
TodayDone:
    INVOKE ReportResult, ADDR todayName, ecx

    ; it was saved: load the file into an emptied catalog
    INVOKE CatClear
    INVOKE CatLoad, ADDR t14CatFile
    mov  ecx, 0
    cmp  eax, ERR_OK
    jne  SavedDone
    cmp  catCount, 1
    jne  SavedDone
    INVOKE Str_compare, ADDR catEntries, ADDR labNote
    jne  SavedDone
    mov  ecx, 1
SavedDone:
    INVOKE ReportResult, ADDR recSavedName, ecx

    INVOKE CatRecordHide, ADDR labNote, ADDR recPic, 1, 1, ADDR t14CatFile
    mov  ecx, 0
    cmp  eax, ERR_INPUT
    jne  DupDone
    cmp  catCount, 1
    jne  DupDone
    mov  ecx, 1
DupDone:
    INVOKE ReportResult, ADDR recDupName, ecx

    ; fill up to 32 entries, then one more
    mov  ebx, 1
FillLoop:
    INVOKE SetNumLabel, ebx
    INVOKE CatAddDated, ADDR labNum, ADDR picA, 1, 1, 20261212
    inc  ebx
    cmp  ebx, CAT_MAX
    jb   FillLoop
    INVOKE CatRecordHide, ADDR labZulu, ADDR recPic, 1, 1, ADDR t14CatFile
    CHECK recFullName, ERR_CATALOG_FULL
    INVOKE DeleteFile, ADDR t14CatFile  ; clean up
    ret
TestCatalogRecord ENDP

; ------------------------------------------------------------
; RunAllTests (S8.2): run every test T1 to T15 and print ONE
; summary line. Menu choice 6 and /selftest both call it.
; Returns: EAX = number of failed tests (0 = all passed)
; ------------------------------------------------------------
RunAllTests PROC
    mov  passCount, 0
    mov  failCount, 0
    PRINTLN "===== Ghost-Vault self-tests (T1 to T15) ====="
IF DEBUG
    PRINTLN "(DEBUG build: the derived key is printed, a failed T1 prints every AES round)"
ELSE
    PRINTLN "(release build: DEBUG = 0, no debug output)"
ENDIF

    INVOKE TestCrc                      ; S1.2
    INVOKE TestFiles                    ; S1.3
    INVOKE TestErrors                   ; S1.4
    INVOKE TestChoice                   ; S1.4
    INVOKE TestBmpRules                    ; S2.1 (T7)
    INVOKE TestCarriers                 ; S2.3
    INVOKE TestAesTables                ; S2.2 (T2)
    INVOKE TestAesBlock                 ; S3.1 (T1)
    INVOKE TestCtr                      ; S4.1 (T3)
    INVOKE TestCtrTwice                 ; S4.1 (T4)
    INVOKE TestEmbed                    ; S3.2 (T8)
    INVOKE TestHideCopy                 ; S3.3 (T12)
    INVOKE TestReport                   ; S4.2 (T11)
    INVOKE TestRandom                   ; S4.3
    INVOKE TestKdf                      ; S5.1
    INVOKE TestVault                    ; S5.2 (T9, T10, T12, T13)
    INVOKE TestVaultFiles               ; S5.2 (T10 with real files)
    INVOKE TestScatter                  ; S6.1 (T6)
    INVOKE TestCancel                   ; S8.1 (T15)
    INVOKE TestSafeExt                  ; menu: safe file types for auto-open
    INVOKE CatBackup                    ; keep the user's catalog safe
    INVOKE TestCatalogBasic             ; S6.2 (T14)
    INVOKE TestCatalogSort              ; S7.1 (T14)
    INVOKE TestCatalogFile              ; S7.2 (T14)
    INVOKE TestCatalogRecord            ; S7.3 (T14)
    INVOKE CatRestore

    ; one summary line, e.g.
    ; "SUMMARY T1-T15: 242 passed, 0 failed: ALL TESTS PASSED"
    PRINT "SUMMARY T1-T15: "
    INVOKE PrintDec32, passCount
    PRINT " passed, "
    INVOKE PrintDec32, failCount
    PRINT " failed: "
    cmp  failCount, 0
    jne  SomeFailed
    PRINTLN "ALL TESTS PASSED"
    jmp  SummaryDone
SomeFailed:
    PRINTLN "SOME TESTS FAILED"
SummaryDone:
    mov  eax, failCount
    ret
RunAllTests ENDP

END
