# ROMs needed for 3-D Bowling

- **ROM set version:** MAME 0.289. Another version works too if the CRCs are the same, because MiSTer finds each file by its CRC.
- **Folder on the SD card:** `games/mame`
- **BIOS:** none needed
- **ROMs are not included and can't be requested here.**

## Which zip files

The last three columns say which zips you need, depending on the kind of ROM set you have.

| Game file (`.mra`) | MAME set | The game file looks in | Merged set | Split set | Non-merged set |
| --- | --- | --- | --- | --- | --- |
| 3-D Bowling | `bowl3d` | `bowl3d.zip` | `bowl3d.zip` | `bowl3d.zip` | `bowl3d.zip` |

*Merged*: the versions of a game share one zip, named after the main version. *Split*: each version has its own zip with only the files that differ, so the main version's zip is needed as well. *Non-merged*: each zip is complete.

## Files for 3-D Bowling (`bowl3d`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| b3d.h8 | 1,024 | `be38feeb` |
| b3d.h9 | 1,024 | `4e8acead` |
| b3d.h10 | 1,024 | `16677267` |
| b3d.h11 | 1,024 | `c0f9ac37` |
| b3d.h12 | 1,024 | `80a149d6` |
| b3d.e15 | 1,024 | `4414e24f` |
| b3d.a5 | 1,024 | `4b657f8a` |
| b3d.a13 | 1,024 | `ca7f33b9` |

## Notes

- 3-D Bowling: never dumped: `82s115.a6`, `82s115.c6`, `82s123.r8`.
