# Ghost-Vault: step-by-step plan

How to use this file (both of us):
- No step belongs to a specific person. Whoever is free takes the next READY step (all steps in its Needs list are [x]).
- Before starting: git pull. Change the step from [ ] to [~] and add your initials, then commit and push that one line.
- Do not take a step that edits the same .asm file as a step marked [~]. ghost.inc is shared: tell each other before editing it.
- When the step passes its Done-when test: change it to [x], commit the code with the suggested message, push.
- Checkpoint on 9 Dec: if S5.2 is not finished by the end of that day, skip S6.1 and use our LCG for salt and nonce.
- Code freeze: end of Saturday 12 Dec 2026. Viva: Tuesday 15 Dec 2026.
- Test numbers (T1, T2, ...) are in the Ghost-Vault guide, section 7. Known answers are also in CLAUDE.md.

## Day 1: Saturday 5 December (today): setup and skeleton

- [ ] **S0.1**  (needs: -)
  - Do: Check that Visual Studio 2022, MASM32 and Irvine32 work. Unzip Irvine32 to C:\Irvine or C:\asmbook-main\asmbook-main\Irvine (or anywhere else, then set the IRVINE_DIR environment variable to that folder so build.bat finds it). Make an Empty C++ project, platform x86, turn on the masm build customization, then set: Include Paths = your Irvine folder, Additional Library Directories = your Irvine folder, Additional Dependencies = irvine32.lib, SubSystem = Console, Image Has Safe Exception Handlers = No. Build and run a hello-world that calls WriteString and WaitMsg.
  - Done when: Hello-world prints on both laptops
  - Commit message: No commit
- [ ] **S0.2**  (needs: -)
  - Do: The repository exists and the collaborator is added. Now both of you install GitHub Desktop and sign in. When it asks to configure Git, choose "Use my GitHub account name and email address" (or File > Options > Git), so your commits show your own account. Clone the repo (File > Clone repository). Each of you adds a line to README.md, then in GitHub Desktop commits to main and presses Push origin. The other presses Fetch origin and Pull.
  - Done when: GitHub history shows commits from both accounts
  - Commit message: Add team member name to README
- [ ] **S0.3**  (needs: -)
  - Do: Skim sections 1 to 4 of the guide. Each of you writes three sentences, in your own words, on how Ghost-Vault hides a file, then compare. If they do not match, reread section 3.
  - Done when: Both can explain the idea out loud
  - Commit message: No commit
- [ ] **S0.4**  (needs: S0.2)
  - Do: Set up Claude Code (section 9.1): install Git for Windows, install the Claude desktop app, sign in with the Pro account, open the Code tab, choose Local, open the repo folder, choose the model. Copy CLAUDE.md and PLAN.md into the repo root. Run the first prompts from section 9.3.
  - Done when: Claude Code answers a test question about the project, and build.bat exists
  - Commit message: Add CLAUDE.md, PLAN.md and build script
- [x] **S1.1**  (needs: S0.1, S0.4)
  - Do: Create the Visual Studio solution with main.asm, util.asm and ghost.inc inside the repo folder. In ghost.inc put the constants (HEADER_SIZE = 56), error codes, the DEBUG flag and PROTO lines for the procedures in section 5.1. Add the menu skeleton with a jump table: choices 1 to 7 print "not built yet".
  - Done when: Builds and runs, menu works, 0 exits
  - Commit message: Add project skeleton and ghost.inc
- [x] **S1.2**  (needs: S1.1)
  - Do: crc.asm: BuildCrcTable and CalcCrc32(pBuf, len). Add selftest.asm with a first test (T5) that prints PASS or FAIL. Option 6 in the menu calls RunAllTests.
  - Done when: T5 passes (CBF43926)
  - Commit message: Add CRC32 with self-test T5

## Day 2: Sunday 6 December: files, BMP and AES tables

- [x] **S1.3**  (needs: S1.1)
  - Do: util.asm: LoadFile(path) returns pointer and size using CreateFile, GetFileSize, HeapAlloc, ReadFile, CloseHandle. SaveFile(path, ptr, size). FreeBuf. Test by copying any file and comparing with the Windows command fc /b.
  - Done when: Copy is byte-identical
  - Commit message: Add file load and save helpers
- [x] **S1.4**  (needs: S1.1)
  - Do: Error message table (2D array of strings) and ShowError(code). ReadMenuChoice with validation that loops until the input is valid.
  - Done when: Bad input never crashes
  - Commit message: Add error table and input validation
- [ ] **S1.5**  (needs: S1.2)
  - Do: Sync check: pull each other's work, build from a clean clone on both laptops, and agree on the procedure signatures in ghost.inc.
  - Done when: Both builds work
  - Commit message: Merge fixes if any
- [x] **S2.1**  (needs: S1.3)
  - Do: bmp.asm: BMP file and info header STRUCTs, ValidateBmp following the rules in 5.2, GetStride, carrier count. Menu choice 3 shows width, height, bits, stride, carriers and capacity. Ask Claude Code to generate small test BMPs with Python, including widths 5 and 7.
  - Done when: T7 passes on the test BMPs
  - Commit message: Add BMP validation and info screen
- [x] **S2.2**  (needs: S1.1)
  - Do: aes.asm part 1: the S-box and Rcon tables (generate them with a Python script, do not type them), KeyExpansion128.
  - Done when: T2 passes (S-box values and round keys)
  - Commit message: Add AES tables and key expansion
- [x] **S2.3**  (needs: S2.1)
  - Do: bmp.asm: CarrierOffset(i) using DIV, and MakeOutputCopy (copy the cover file into a new buffer with REP MOVSB).
  - Done when: Offsets correct on width 5 and 7 images (hand-check three values)
  - Commit message: Add carrier offsets and output copy

## Day 3: Monday 7 December: AES block, first hiding, counter mode

- [x] **S3.1**  (needs: S2.2)
  - Do: aes.asm part 2: SubBytes, ShiftRows, MixColumns, AddRoundKey and AesEncryptBlock. If the result is wrong, print the state after every round and compare with the FIPS-197 Appendix B table.
  - Done when: T1 passes
  - Commit message: Add AES-128 block encryption
- [x] **S3.2**  (needs: S2.3)
  - Do: stego.asm: EmbedBit and ExtractBit using the carrier offset. EmbedBytes and ExtractBytes in plain order (no scatter yet).
  - Done when: T8 passes: a short text hidden and read back
  - Commit message: Add sequential LSB embed and extract
- [x] **S3.3**  (needs: S3.2)
  - Do: Make hiding write to a new file only. Never change BMP headers or padding.
  - Done when: T12 passes
  - Commit message: Write output as a copy; protect headers and padding
- [x] **S4.1**  (needs: S3.1)
  - Do: IncCounter128 (big-endian increment across 16 bytes) and AesCtr(key, counterBlock, buffer, len).
  - Done when: T3 and T4 pass
  - Commit message: Add AES-CTR

## Day 4: Tuesday 8 December: report, random bytes and key derivation

- [x] **S4.2**  (needs: S3.3)
  - Do: report.asm: CountChanged, ComputeMse and ComputePsnr with the FPU. Menu choice 4 compares two pictures.
  - Done when: T11 passes (identical shows "identical")
  - Commit message: Add MSE and PSNR report
- [x] **S4.3**  (needs: S1.1)
  - Do: kdf.asm: MakeSaltNonce using Randomize and RandomRange (seed with the clock). Print the bytes in hex to see that they change each run.
  - Done when: Salt and nonce differ on every run
  - Commit message: Add random salt and nonce
- [x] **S5.1**  (needs: S3.1)
  - Do: KdfDerive v1 as described in 5.3 F, plus the position-seed derivation. Print the key in hex (inside IF DEBUG only).
  - Done when: Same password and salt give the same key; a different salt gives a different key
  - Commit message: Add KDF v1

## Day 5: Wednesday 9 December: full pipeline and scatter

Note: Checkpoint at the end of today: if S5.2 is not finished, skip S6.1. Keep the payload in plain order and use our own LCG to make the salt and nonce instead (replace Randomize in S4.3). That still satisfies the LCG requirement.

- [x] **S5.2**  (needs: S3.3, S4.1, S5.1)
  - Do: Define the VAULTHDR STRUCT. Write the payload builder and parser, EmbedHeader and ExtractHeader with the header CRC. Build HideFile and ExtractFile (menu 1 and 2) using sequential positions for now.
  - Done when: T9 and T10 pass
  - Commit message: Add full hide and extract pipeline
- [ ] **S5.3**  (needs: S5.2)
  - Do: Demo the pipeline to each other. Each of you explains the part the other one built.
  - Done when: Each person explains the other's main procedure
  - Commit message: No commit (tag v0.5-pipeline)
- [x] **S6.1**  (needs: S5.2)
  - Do: LcgNext, ceil-log2 of M, BuildScatter or an on-the-fly walker with cycle-walking. Add the BTS bitmap test. Switch payload embed and extract to the scatter order.
  - Done when: T6, T9, T12, T13 pass
  - Commit message: Add LCG scatter with cycle-walking

## Day 6: Thursday 10 December: catalog

- [x] **S6.2**  (needs: S1.1)
  - Do: catalog.asm: the CATENTRY STRUCT, an array of 32, CatAdd, CatList, CatRemove in memory only.
  - Done when: Can add, list and remove entries
  - Commit message: Add in-memory catalog
- [x] **S7.1**  (needs: S6.2)
  - Do: Recursive QuickSort over entry indexes with XCHG, by label, size or date. BinarySearch by label.
  - Done when: T14 sort and search parts pass
  - Commit message: Add quicksort and binary search
- [x] **S7.2**  (needs: S7.1)
  - Do: CatSave and CatLoad for vault.cat with CreateFile, WriteFile and ReadFile. Load at program start.
  - Done when: T14 persistence part passes
  - Commit message: Save and load catalog file
- [x] **S7.3**  (needs: S5.2, S7.2)
  - Do: After a successful hide, ask for a label and add a catalog entry. Extraction works from any picture, with or without the catalog.
  - Done when: Hide adds an entry; extract works with an empty catalog
  - Commit message: Connect catalog to hide and extract

## Day 7: Friday 11 December: polish, tests and MVP freeze

- [x] **S8.1**  (needs: S5.2)
  - Do: Progress bar with GetStdHandle and SetConsoleCursorPosition. ESC to cancel with GetAsyncKeyState and deletion of the half-written output. Time taken with GetTickCount.
  - Done when: T15 passes
  - Commit message: Add progress bar and ESC cancel
- [x] **S8.2**  (needs: S5.2)
  - Do: Finish the self-test menu so RunAllTests runs T1 to T15 and prints a summary. Add the PRINT and CHECK macros and the DEBUG conditional assembly if not already done.
  - Done when: All tests print PASS
  - Commit message: Complete self-test menu and macros
- [x] **S8.3**  (needs: S7.3, S8.1, S8.2)
  - Do: Go through section 6 line by line. For each requirement, write the file and procedure where it is used. Fix every gap that is cheap to fix.
  - Done when: Every row ticked or marked as a known gap
  - Commit message: Requirements review fixes
- [ ] **S8.4**  (needs: S8.3)
  - Do: Tag the repository v1.0-mvp.
  - Done when: MVP tagged and pushed
  - Commit message: Tag v1.0-mvp

## Day 8: Saturday 12 December: code freeze and documents

Note: Extras (AES-CMAC, side-by-side preview) are dropped from the schedule. Mention them under "future work" in the documents. If you somehow finish early, they are optional.

- [ ] **S10.1**  (needs: S8.4)
  - Do: Final bug fixing only. Put the repo link as a comment at the top of main.asm. Final README. Tag v1.0-final. After this, no new code.
  - Done when: Tag v1.0-final pushed
  - Commit message: Final version and README
- [ ] **S10.2**  (needs: S8.4)
  - Do: Write the documentation: problem and objectives, detailed explanation, design, flow diagram of the whole program, data structures and registers, commented source, screenshots of every feature, testing and results, division of work, limitations and future work, links. Start the flow diagram and screenshots on 11 December evening if you can.
  - Done when: Document complete
  - Commit message: Add final documentation
- [ ] **S10.3**  (needs: S8.4)
  - Do: Write the LinkedIn posts (one each): what it does, GitHub link, screenshots or short demo, code and concepts explained, course and university.
  - Done when: Both drafts ready
  - Commit message: No commit

## Day 9: Sunday 13 December: print and practice

- [ ] **S11.1**  (needs: S10.2)
  - Do: Print and bind the documentation. Check every page.
  - Done when: Hard copies ready
  - Commit message: No commit
- [ ] **S11.2**  (needs: S10.1)
  - Do: Fresh-clone test: on a different computer with only Visual Studio, MASM32 and Irvine32, clone the repo, build and run the full demo.
  - Done when: Builds and runs
  - Commit message: Fix build issues if any
- [ ] **S11.3**  (needs: S10.1)
  - Do: Viva rehearsal with the questions in section 10. Swap parts: each person explains code the other person wrote or prompted. Time the demo (about five minutes).
  - Done when: Each question answered without notes
  - Commit message: No commit

## Day 10: Monday 14 December: submit

- [ ] **S12.1**  (needs: S11.1)
  - Do: Build the zip named GroupNumber_EnrollmentNumbers_COALProject.zip with all .asm files, the Visual Studio project, the documentation PDF, screenshots, and a text file with the GitHub and LinkedIn links. Upload to LMS.
  - Done when: Upload confirmed
  - Commit message: No commit
- [ ] **S12.2**  (needs: S10.3)
  - Do: Publish both LinkedIn posts and add the links to the text file and to the documentation.
  - Done when: Links work
  - Commit message: No commit

## Day 11: Tuesday 15 December: viva

- [ ] **S13.1**  (needs: S12.1)
  - Do: Bring both laptops with the project built, chargers, the printed documentation, the demo files (cover BMPs and a secret file), and the demo script from section 1.3.
  - Done when: Project runs in the lab
  - Commit message: No commit
