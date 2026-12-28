# ROMs needed for Super Tank

- **ROM set version:** MAME 0.289. Another version works too if the CRCs are the same, because MiSTer finds each file by its CRC.
- **Folder on the SD card:** `games/mame`
- **BIOS:** none needed
- **ROMs are not included and can't be requested here.**

## Which zip files

The last three columns say which zips you need, depending on the kind of ROM set you have.

| Game file (`.mra`) | MAME set | The game file looks in | Merged set | Split set | Non-merged set |
| --- | --- | --- | --- | --- | --- |
| Super Tank | `supertnk` | `supertnk.zip` | `supertnk.zip` | `supertnk.zip` | `supertnk.zip` |

*Merged*: the versions of a game share one zip, named after the main version. *Split*: each version has its own zip with only the files that differ, so the main version's zip is needed as well. *Non-merged*: each zip is complete.

## Files for Super Tank (`supertnk`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| supertan.2d | 2,048 | `1656a2c1` |
| supertnk.3d | 4,096 | `8b023a9a` |
| supertnk.4d | 4,096 | `b8249e5c` |
| supertnk.8d | 4,096 | `d8175a4f` |
| supertnk.9d | 4,096 | `a34a494a` |
| supertnk.clr | 32 | `9ae1faee` |

## Notes

- Super Tank: in the MAME zip but not used by the core: `supertnk.s`, `supertnk.t`.
