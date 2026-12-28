# ROMs needed for Dynamic Trial 7

- **ROM set version:** MAME 0.289. Another version works too if the CRCs are the same, because MiSTer finds each file by its CRC.
- **Folder on the SD card:** `games/mame`
- **BIOS:** none needed
- **ROMs are not included and can't be requested here.**

## Which zip files

The last three columns say which zips you need, depending on the kind of ROM set you have.

| Game file (`.mra`) | MAME set | The game file looks in | Merged set | Split set | Non-merged set |
| --- | --- | --- | --- | --- | --- |
| Dynamic Trial 7 (alternate) | `dt7` | `dt7.zip` | `dt7.zip` | `dt7.zip` | `dt7.zip` |
| Dynamic Trial 7 | `dt7` | `dt7.zip` | `dt7.zip` | `dt7.zip` | `dt7.zip` |

*Merged*: the versions of a game share one zip, named after the main version. *Split*: each version has its own zip with only the files that differ, so the main version's zip is needed as well. *Non-merged*: each zip is complete.

## Files for DT7 (prototype) (`dt7`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| main.11 | 524,288 | `01646c22` |
| 2.21 | 524,288 | `a08e25ed` |
| 3a.49 | 524,288 | `ba8e378c` |
| 3b.50 | 524,288 | `a9e4c6c7` |
| 3c.51 | 524,288 | `ffc6fa95` |
| 3d.52 | 524,288 | `3faaa3e7` |
| 4a.30 | 524,288 | `53627ea6` |
| 4b.31 | 524,288 | `a7e20eb4` |
| 4c.32 | 524,288 | `ad0fc76a` |
| 4d.33 | 524,288 | `280f97af` |
| 7text.115 | 32,768 | `7fb47a44` |
| 3a.68 | 524,288 | `ba8e378c` |
| 3b.69 | 524,288 | `a9e4c6c7` |
| 3c.70 | 524,288 | `ffc6fa95` |
| 3d.71 | 524,288 | `3faaa3e7` |
| 4a.87 | 524,288 | `53627ea6` |
| 4b.88 | 524,288 | `a7e20eb4` |
| 4c.89 | 524,288 | `ad0fc76a` |
| 4d.90 | 524,288 | `280f97af` |
| 7text.152 | 32,768 | `7fb47a44` |
| 7adpcm.37 | 262,144 | `aefce555` |
| 7adpcm.43 | 262,144 | `aefce555` |

## Notes

- Dynamic Trial 7: the game file changes 17 bytes after loading, because without that the coins give no credit.
