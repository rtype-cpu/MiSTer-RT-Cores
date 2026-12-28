# ROMs needed for Chicken Farm

- **ROM set version:** MAME 0.289. Another version works too if the CRCs are the same, because MiSTer finds each file by its CRC.
- **Folder on the SD card:** `games/mame`
- **BIOS:** none needed
- **ROMs are not included and can't be requested here.**

## Which zip files

The last three columns say which zips you need, depending on the kind of ROM set you have.

| Game file (`.mra`) | MAME set | The game file looks in | Merged set | Split set | Non-merged set |
| --- | --- | --- | --- | --- | --- |
| Chicken Farm | `cfarm` | `cfarm.zip` | `cfarm.zip` | `cfarm.zip` | `cfarm.zip` |

*Merged*: the versions of a game share one zip, named after the main version. *Split*: each version has its own zip with only the files that differ, so the main version's zip is needed as well. *Non-merged*: each zip is complete.

## Files for Chicken Farm (Version 2.0) (`cfarm`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| cf-v2-vc8.bin | 524,288 | `93bcf145` |
| cf-v2-vc9.bin | 524,288 | `954421f9` |
| cf-gr1.bin | 1,048,576 | `2241a06e` |
| cf-gr2.bin | 1,048,576 | `31182263` |
| cf-gr4.bin | 1,048,576 | `0883a6f2` |
| cf-gr3.bin | 1,048,576 | `572f45d6` |
| cf-gr6.bin | 1,048,576 | `8709a62c` |
| cf-gr5.bin | 1,048,576 | `6de18621` |
| cf-s-u20.bin | 524,288 | `715a12dd` |
| cf-s-u21.bin | 524,288 | `bc27e3d5` |
| cf-s-u18.bin | 524,288 | `63984658` |

## Notes

- Chicken Farm (Version 2.0): in the MAME zip but not used by the core: `vc-12.jed`, `vc-16.jed`, `vc-22.jed`, `vc-23.jed`, `vc-24.jed`.
