# ROMs needed for Bandit

- **ROM set version:** MAME 0.289. Another version works too if the CRCs are the same, because MiSTer finds each file by its CRC.
- **Folder on the SD card:** `games/mame`
- **BIOS:** none needed
- **ROMs are not included and can't be requested here.**

## Which zip files

The last three columns say which zips you need, depending on the kind of ROM set you have.

| Game file (`.mra`) | MAME set | The game file looks in | Merged set | Split set | Non-merged set |
| --- | --- | --- | --- | --- | --- |
| Bandit (US prototype) | `bandit` | `bandit.zip` | `bandit.zip` | `bandit.zip` | `bandit.zip` |

*Merged*: the versions of a game share one zip, named after the main version. *Split*: each version has its own zip with only the files that differ, so the main version's zip is needed as well. *Non-merged*: each zip is complete.

## Files for Bandit (US prototype) (`bandit`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 4.4 | 65,536 | `01a29133` |
| 1.1 | 65,536 | `dc61b11f` |
| 5.5 | 65,536 | `7dbfa088` |
| 2.2 | 65,536 | `3e81e138` |
| 6.6 | 65,536 | `b12e33cc` |
| 3.3 | 65,536 | `30bf52cf` |
| 7.7 | 32,768 | `69259ca4` |
| 25.25 | 65,536 | `4047ff81` |
| 26.26 | 65,536 | `3a0a2f1e` |
| 18.18 | 65,536 | `ac38e585` |
| 20.20 | 65,536 | `2194f737` |
| 22.22 | 65,536 | `fcc6cb4d` |
| 24.24 | 65,536 | `aa3c33b6` |
| 29.29 | 65,536 | `32218c8a` |
| 30.30 | 65,536 | `6a5fe9a9` |
| 27.27 | 65,536 | `62970304` |
| 28.28 | 65,536 | `e018459f` |
| 15.15 | 65,536 | `84c03235` |
| 16.16 | 65,536 | `eaa35477` |
| 11.11 | 65,536 | `c9e6b57f` |
| 12.12 | 65,536 | `317f7e4a` |
| 13.13 | 65,536 | `0c063bec` |
| 14.14 | 65,536 | `2ebf06d3` |
| 9.9 | 65,536 | `046f9d58` |
| 10.10 | 65,536 | `3d2d704e` |
| 8.8 | 65,536 | `b0e79b9f` |
| mb7122e_a-2.17e | 1,024 | `a5cda23e` |

## Notes

- Bandit (US prototype): in the MAME zip but not used by the core: `hb31.9a`, `mb7116e_a-1.12c`.
