# ROMs needed for Fast Invaders

- **ROM set version:** MAME 0.289. Another version works too if the CRCs are the same, because MiSTer finds each file by its CRC.
- **Folder on the SD card:** `games/mame`
- **BIOS:** none needed
- **ROMs are not included and can't be requested here.**

## Which zip files

The last three columns say which zips you need, depending on the kind of ROM set you have.

| Game file (`.mra`) | MAME set | The game file looks in | Merged set | Split set | Non-merged set |
| --- | --- | --- | --- | --- | --- |
| Fast Invaders (6845 version) | `fi6845` | `fi6845.zip` | `fi6845.zip` | `fi6845.zip` | `fi6845.zip` |
| Fast Invaders (8275 version) | `fi8275` | `fi8275.zip`, `fi6845.zip` | `fi6845.zip` | `fi8275.zip` and `fi6845.zip` | `fi8275.zip` |

*Merged*: the versions of a game share one zip, named after the main version. *Split*: each version has its own zip with only the files that differ, so the main version's zip is needed as well. *Non-merged*: each zip is complete.

## Files for Fast Invaders (6845 version) (`fi6845`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| r1.1a | 512 | `fef96dfe` |
| r1.1b | 512 | `c48c6ebc` |
| r1.2a | 512 | `626a740c` |
| r1.2b | 512 | `fbe9782e` |
| r1.3a | 512 | `6e10de0d` |
| r1.3b | 512 | `ee1bac50` |
| r1.4a | 512 | `7faff8f1` |
| r1.4b | 512 | `205ca0c1` |
| r1.5a | 512 | `9ada6666` |
| r1.5b | 512 | `0f617215` |
| r1.6a | 512 | `75ea69ae` |
| r1.7a | 512 | `6e12538f` |
| r1.7b | 512 | `7270d194` |
| c1.1b | 512 | `9feca88a` |
| c1.2b | 512 | `79fc3963` |
| c1.3b | 512 | `936171e4` |
| c1.1a | 512 | `3bb16f55` |
| c1.2a | 512 | `19828c47` |
| c1.3a | 512 | `284ae4eb` |
| 93427.bin | 256 | `f59c8573` |

## Files for Fast Invaders (8275 version) (`fi8275`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| r2.1a | 512 | `6180d652` | `fi8275.zip` |
| r2.1b | 512 | `f10baf3e` | `fi8275.zip` |
| r2.2a | 512 | `f446ef0d` | `fi8275.zip` |
| r2.2b | 512 | `b97e35a3` | `fi8275.zip` |
| r2.3a | 512 | `988f36da` | `fi8275.zip` |
| r2.3b | 512 | `be7dc34d` | `fi8275.zip` |
| r2.4a | 512 | `199cb227` | `fi8275.zip` |
| r2.4b | 512 | `ca41218a` | `fi8275.zip` |
| r2.5a | 512 | `e8ecf0da` | `fi8275.zip` |
| r2.5b | 512 | `cb2d8029` | `fi8275.zip` |
| r2.6a | 512 | `e4d4cc96` | `fi8275.zip` |
| r2.6b | 512 | `0c96ba4a` | `fi8275.zip` |
| r2.7a | 512 | `c9207fbd` | `fi8275.zip` |
| c2.1f | 512 | `9feca88a` | `fi6845.zip` |
| c2.1g | 512 | `79fc3963` | `fi6845.zip` |
| c2.1h | 512 | `936171e4` | `fi6845.zip` |
| c2.2f | 512 | `3bb16f55` | `fi6845.zip` |
| c2.2g | 512 | `19828c47` | `fi6845.zip` |
| c2.2h | 512 | `284ae4eb` | `fi6845.zip` |
| 93427.bin | 256 | `f59c8573` | `fi6845.zip` |
