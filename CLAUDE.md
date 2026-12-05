# Ghost-Vault (COAL Lab CEL324 semester project, Bahria University Islamabad)

Two students, working in turns on whichever step is free. 32-bit x86 assembly, MASM32 + Irvine32,
Visual Studio, console app. Viva on 15 Dec 2026. Both students must be able to explain every line.
The step-by-step plan is in PLAN.md. Test answers and formats are below.
Irvine32 is at C:\asmbook-main\asmbook-main\Irvine (not C:\Irvine); build from the command line with build.bat.

## What it does
Hides an AES-128-CTR encrypted file inside a 24-bit uncompressed BMP using LSB steganography.
Bits are scattered over the picture with our own full-period LCG (cycle-walking). A 56-byte vault
header is stored in plain order in the first 448 carrier bytes. CRC32 of the secret is inside the
encrypted payload. Reports MSE/PSNR with the FPU. Catalog (vault.cat) with recursive quicksort and
binary search. Self-test menu with known-answer tests.

## Rules for you (Claude Code)
- Work on ONE step ID at a time from PLAN.md. Give a short plan first and wait for my OK.
- Write simple, student-style code: plain names, plain comments, no unexplained tricks.
- Never use AES-NI or an external crypto library. AES, CTR, CRC32, LCG are written from scratch.
- After writing code, explain every procedure in simple words and list register usage.
- Give the test for the step and the expected output. Do not move on until it passes.
- Keep modules separate with PUBLIC/EXTERN, PROTO in ghost.inc, INVOKE for calls (STDCALL).
- Use JA/JB (unsigned) for sizes and byte values; clear EDX before DIV; remember little-endian.
- Never modify BMP headers or row padding. Output is always a new file.
- Return 0 in EAX for success, an error code from ghost.inc otherwise.
- Do not edit a .asm file that another step marked [~] in PLAN.md is using.
- When a step is done: tick it in PLAN.md and suggest a one-line commit message.

## Fixed formats
- Stride = (width*3 + 3) AND 0FFFFFFFCh; carriers N = width*3*height; carrier i offset =
  bfOffBits + (i DIV (width*3))*stride + (i MOD (width*3)).
- Bit order: lowest bit of each byte first, same for header and payload.
- Header: magic GVLT(4), version(1), flags(1), reserved(2), payloadLen(4), salt(16), nonce(8),
  tag(16), headerCrc(4) = 56 bytes.
- Payload plaintext: [nameLen(1)][name][file bytes][CRC32(4) of name+file]. Encrypted whole.
- LCG: state = state*1664525 + 1013904223 (32-bit); use low k bits; skip values >= M.
- CTR counter block: nonce(8) + counter(8), incremented as a big-endian 128-bit number.
- KDF v1: fold password+salt into 16 bytes with ROL 3, then 4096 rounds of H = AES(key=H, H) XOR H.

## Known answers
- AES-128 key 2b7e151628aed2a6abf7158809cf4f3c, pt 3243f6a8885a308d313198a2e0370734
  -> ct 3925841d02dc09fbdc118597196a0b32
- S-box[00]=63, S-box[53]=ED. Key schedule words 4..7 = a0fafe17 88542cb1 23a33939 2a6c7605;
  words 40..43 = d014f9a8 c9ee2589 e13f0cc8 b6630ca6
- CRC32("123456789") = CBF43926
- CTR: counter f0f1f2f3f4f5f6f7f8f9fafbfcfdfeff, pt 6bc1bee22e409f96e93d7e117393172a
  -> keystream ec8cdf7398607cb0f2d21675ea9ea1e4, ct 874d6191b620e3261bef6864990db6ce
- PSNR after 1-bit LSB hiding is never below 48.13 dB (about 51 dB when nearly full).
