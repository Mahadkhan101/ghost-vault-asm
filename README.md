# Ghost-Vault

Ghost-Vault hides a secret file inside a normal-looking BMP picture.
It is our semester project for the **COAL Lab (CEL324)** at **Bahria University Islamabad**,
written in **32-bit x86 assembly** (MASM + Irvine32) as a Windows console program.

Team: Mahad (01-134251-059) and Huzaifa (01-134251-025)
Repository: <https://github.com/Mahadkhan101/ghost-vault-asm>

## What it does, in simple words

1. You choose a secret file (any type) and a password, or type a short message in Notepad.
2. Ghost-Vault **encrypts** the file with AES-128 in CTR mode. The key comes from your password.
3. It **hides** the encrypted bytes in the lowest bit of the colour bytes of a 24-bit BMP picture.
   Changing only the lowest bit changes a colour by at most 1 out of 255, so the eye cannot see it.
4. The bits are **scattered** over the whole picture in an order that depends on the password,
   so they are not all at the start of the picture.
5. The result is saved as a **new** picture. The original picture is never changed.
6. Later, with the same password, Ghost-Vault finds the bits again, decrypts them, checks the
   CRC32 and saves the original file with its original name.

## Features

- AES-128 written from scratch: S-box, key expansion, SubBytes, ShiftRows, MixColumns
  (no AES-NI, no crypto library), checked against the FIPS-197 test vector.
- CTR mode (big-endian 128-bit counter), checked against the NIST SP 800-38A vector.
- Password to key: our own KDF (fold password and salt with ROL 3, then 4096 AES rounds).
- A random salt and nonce for every hide, so the same file and password give different pictures.
- LSB steganography with a password-seeded LCG (full period, cycle-walking) that scatters the bits.
- A 56-byte vault header (magic GVLT, version, sizes, salt, nonce, tag, header CRC).
- CRC32 of the name and file inside the encrypted data, so a wrong password or damaged
  picture is detected and no wrong file is written.
- Picture quality report: changed bytes, MSE and PSNR in dB, worked out with the FPU.
- A catalog (`vault.cat`) of the pictures you made: list, recursive quicksort by label, size or date,
  binary search by label, remove one entry, clear all entries.
- A progress bar with the time taken, and **ESC** to cancel. A cancel never leaves a half-written file.
- Self-tests with known answers (AES, key schedule, CRC32, CTR, BMP checks, LCG, hide and extract
  round trips, cancel, safe file types). They are run from menu 6 or `/selftest`.
- **Windows dialogs (menu only):** Open and Save dialogs for files, a folder dialog for the output
  folder, Notepad for writing a message, and opening pictures or safe file types after a hide or
  extract. The dialogs only make things easier: **typed or pasted paths still work at every prompt.**

## The menu

```
1. Hide a file in a picture
2. Extract a file from a picture
3. Picture info
4. Compare two pictures
5. Catalog
6. Self-tests
7. Help
0. Exit
```

- **1 Hide:** the prompts are the secret file, the cover BMP, the output BMP and the password (twice).
  At every path prompt, press **Enter** to open a dialog, or type or paste a path.
  At the secret prompt, **N** opens Notepad so you can write a message. It is hidden as `message.txt`
  and the temporary file is deleted afterwards. After hiding, you choose a catalog label and can open
  both pictures to compare them.
- **2 Extract:** the prompts are the picture, the password and the output folder.
  The file is saved under its stored name. It is opened automatically only if its type is
  txt, md, png, jpg, jpeg, bmp, gif, pdf or csv. Any other type (exe, bat, ...) is never opened;
  only its path is shown.
- **3 Picture info:** size, stride, number of carrier bytes and how much can be hidden.
- **4 Compare:** changed bytes, MSE and PSNR between the original and the new picture.
- **5 Catalog:** 1 list, 2 sort by label, 3 sort by size, 4 sort by date, 5 search by label,
  6 remove an entry, 7 clear all entries (asks y/n first; pictures are not deleted), 0 back.
- **6 Self-tests:** runs every test and prints PASS or FAIL for each, then one summary line.
- **7 Help:** only a placeholder for now.

Command-line options (used for testing, no dialogs and no waiting):

```
GhostVault.exe /selftest
GhostVault.exe /info <bmp>
GhostVault.exe /compare <bmp1> <bmp2>
GhostVault.exe /hide <secret> <cover> <out> <password> [label]
GhostVault.exe /extract <stego> <outFolder> <password>
GhostVault.exe /copy <source> <dest>
```

The exit code is 0 for success, otherwise an error code from `ghost.inc`.
Only use `/hide` and `/extract` for testing: a password on the command line can be seen by other programs.

## How to build

You need:

- **Visual Studio** (2022 or newer) with the *Desktop development with C++* workload, which includes MASM (`ml.exe`).
- **Irvine32** (`Irvine32.inc`, `Irvine32.lib` and the files next to them).

Ghost-Vault looks for Irvine32 in this order:

1. the folder in the **`IRVINE_DIR`** environment variable, if it is set
2. `C:\Irvine`
3. `C:\asmbook-main\asmbook-main\Irvine`

If your Irvine32 is somewhere else, set `IRVINE_DIR` once, then open a new terminal or restart Visual Studio:

```
setx IRVINE_DIR "D:\path\to\Irvine"
```

**In Visual Studio:** open `Ghost Vault\Ghost Vault.slnx`. Choose **Debug** and **x86**
(the x64 platform does not work, because this is 32-bit code). Then **Build > Build Solution**,
and **Debug > Start Without Debugging** (Ctrl+F5).

**From the command line:** run `build.bat` from the repo folder. It finds Visual Studio
(with `vswhere`) and Irvine32, assembles every `.asm` file and links `build\GhostVault.exe`.

## How to run the self-tests

- In the menu choose **6**, or
- run `build\GhostVault.exe /selftest`. It prints PASS or FAIL for every check and a
  `SUMMARY T1-T15: N passed, M failed` line. The exit code is 0 only if every test passed.

The tests need no extra files: they build their own small pictures in the current folder and
delete them afterwards. The BMPs in `testdata\` (made by `tools\make_test_bmps.py`) are for trying
the picture checks by hand, for example `GhostVault.exe /info testdata\topdown.bmp`.

## Project layout

```
Ghost Vault\Ghost Vault.slnx          Visual Studio solution
Ghost Vault\Ghost Vault\              all source code and the project file
  ghost.inc     shared constants, error codes, structures, macros and every PROTO
  main.asm      the menu, the command-line options and the prompts (the only "END main")
  util.asm      printing, number output, file load/save, password input, path helpers
  bmp.asm       checks a 24-bit BMP, stride, carrier count, capacity, picture info
  aes.asm       AES-128 from scratch: tables, key expansion, block encryption
  kdf.asm       random salt and nonce, password-to-key (KDF v1), position seed
  crc.asm       CRC32 table and checksum
  stego.asm     LSB hide and read bits, the LCG scatter order, header and payload
  vault.asm     the full hide and extract pipeline (encrypt, CRC, header, save)
  report.asm    changed bytes, MSE, PSNR (FPU), progress bar and ESC cancel
  catalog.asm   vault.cat: add, list, quicksort, binary search, remove, clear, save
  dialogs.asm   Windows Open/Save/folder dialogs, Notepad message, safe auto-open (menu only)
  selftest.asm  all known-answer tests and the summary (menu 6 and /selftest)
build.bat                             command-line build (output in build\)
testdata\                             small good and bad test BMPs for trying by hand
tools\                                Python scripts that made the AES tables and the test BMPs
PLAN.md, REQUIREMENTS.md, CLAUDE.md   our step plan, the course requirements map, fixed formats
```

## Limitations

- **BMP only:** only uncompressed 24-bit bottom-up BMP pictures can be used.
- **Lossless transfer only:** the hidden data is in the lowest bits. If the picture is converted,
  resized, compressed or sent through an app that recompresses images (for example WhatsApp or
  Facebook), the hidden file is lost. Send it as a file, a zip or by USB.
- **Learning-grade security:** AES is written by hand for learning and is not hardened
  (no protection against timing attacks). The KDF is our own, much weaker than PBKDF2 or Argon2.
  The random numbers (salt, nonce) and the LCG are not cryptographically secure, and there is no
  real authentication tag (the CRC32 only detects mistakes). Do not use it for real secrets.
- **The catalog is not encrypted:** `vault.cat` stores labels, sizes, dates, CRCs and picture paths
  in plain form, so anyone who can read it sees which pictures hold data.
- **Same-name files are overwritten:** Extract saves the file under its stored name in the output
  folder, and an existing file with that name is replaced.
- **Not used:** BFS/DFS graph search and the RCL instruction are not part of this project
  (see REQUIREMENTS.md for the reasons).
- **Help (menu 7)** is only a placeholder.
