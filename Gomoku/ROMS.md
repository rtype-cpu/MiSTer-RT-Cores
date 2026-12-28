# ROMs needed for Gomoku Narabe Renju

- **ROM set version:** MAME 0.289. Another version works too if the CRCs are the same, because MiSTer finds each file by its CRC.
- **Folder on the SD card:** `games/mame`
- **BIOS:** none needed
- **ROMs are not included and can't be requested here.**

## Which zip files

The last three columns say which zips you need, depending on the kind of ROM set you have.

| Game file (`.mra`) | MAME set | The game file looks in | Merged set | Split set | Non-merged set |
| --- | --- | --- | --- | --- | --- |
| Gomoku Narabe Renju | `gomoku` | `gomoku.zip` | `gomoku.zip` | `gomoku.zip` | `gomoku.zip` |

*Merged*: the versions of a game share one zip, named after the main version. *Split*: each version has its own zip with only the files that differ, so the main version's zip is needed as well. *Non-merged*: each zip is complete.

## Files for Gomoku Narabe Renju (`gomoku`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| rj_1.7a | 4,096 | `ed20d539` |
| rj_2.7c | 4,096 | `26a28516` |
| rj_3.7d | 4,096 | `d05db072` |
| rj_4.7f | 4,096 | `6e3d1c18` |
| rj_5.4e | 2,048 | `eaf541b4` |
| rj_6.4r | 4,096 | `ed26ae36` |
| rj_7.3c | 4,096 | `d1ed1365` |
| rj_prom.1m | 32 | `5da2f2bd` |
| rj_prom.1l | 32 | `fe4ef393` |
| rj_prom.8n | 256 | `9ba43222` |
| rj_prom.7p | 256 | `5b5464f8` |
| rj_prom.7r | 256 | `3004585a` |

## Notes

- Gomoku Narabe Renju: in the MAME zip but not used by the core: `rj_prom.9k`.
