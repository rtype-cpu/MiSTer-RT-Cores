# ROMs needed for Quiz Punch 1 and 2

- **ROM set version:** MAME 0.289. Another version works too if the CRCs are the same, because MiSTer finds each file by its CRC.
- **Folder on the SD card:** `games/mame`
- **BIOS:** none needed
- **ROMs are not included and can't be requested here.**

## Which zip files

The last three columns say which zips you need, depending on the kind of ROM set you have.

| Game file (`.mra`) | MAME set | The game file looks in | Merged set | Split set | Non-merged set |
| --- | --- | --- | --- | --- | --- |
| Quiz Punch (Korea) | `quizpun` | `quizpun.zip` | `quizpun.zip` | `quizpun.zip` | `quizpun.zip` |
| Quiz Punch 2 (Korea) | `quizpun2` | `quizpun2.zip` | `quizpun2.zip` | `quizpun2.zip` | `quizpun2.zip` |

*Merged*: the versions of a game share one zip, named after the main version. *Split*: each version has its own zip with only the files that differ, so the main version's zip is needed as well. *Non-merged*: each zip is complete.

## Files for Quiz Punch (`quizpun`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 15.u111 | 32,768 | `0ffe42d9` |
| 11.u117 | 65,536 | `13541476` |
| 12.u118 | 65,536 | `678b57c1` |
| 13.u119 | 65,536 | `9c0ee0de` |
| 14.u120 | 65,536 | `21c11262` |
| 05.u22 | 65,536 | `515f337e` |
| 68705p5.bin | 2,048 | `2e52bc67` |
| 04.u21 | 65,536 | `fa8d64f4` |
| 03.u20 | 65,536 | `8dda8167` |
| 09.u29 | 65,536 | `b9f28569` |
| 10.u30 | 65,536 | `db5762c0` |
| 06.u26 | 8,192 | `6d071b6d` |
| 07.u27 | 32,768 | `0f8b516e` |
| 08.u28 | 8,192 | `51c0c5cb` |
| 01.u1 | 65,536 | `58506040` |
| 02.u2 | 65,536 | `9294a19c` |

## Files for Quiz Punch II (`quizpun2`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| u111 | 32,768 | `14bdaffc` |
| u117 | 65,536 | `e9d1d05e` |
| u118 (bad dump) | 65,536 | `1f232707` |
| u119 | 65,536 | `c73b82f7` |
| u120 | 65,536 | `700648b8` |
| u22 | 65,536 | `f40768b5` |
| u2a | 8,192 | `13afc2bd` |
| u21 | 65,536 | `8ac86759` |
| u20 | 65,536 | `67640a46` |
| u29 | 65,536 | `cd8ff05b` |
| u30 | 65,536 | `8612b443` |
| u26 | 8,192 | `151de8af` |
| u27 | 8,192 | `2afdafea` |
| u28 | 8,192 | `c8bd85ad` |
| u1 | 65,536 | `58506040` |
| u2 | 65,536 | `9294a19c` |

## Notes

- Quiz Punch II: marked in MAME as a bad dump: `u118`.
