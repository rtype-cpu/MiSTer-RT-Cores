# ROMs needed for Indy 800

- **ROM set version:** MAME 0.289. Another version works too if the CRCs are the same, because MiSTer finds each file by its CRC.
- **Folder on the SD card:** `games/mame`
- **BIOS:** none needed
- **ROMs are not included and can't be requested here.**

## Which zip files

The last three columns say which zips you need, depending on the kind of ROM set you have.

| Game file (`.mra`) | MAME set | The game file looks in | Merged set | Split set | Non-merged set |
| --- | --- | --- | --- | --- | --- |
| Indy 800 | `indy800` | `indy800.zip` | `indy800.zip` | `indy800.zip` | `indy800.zip` |

*Merged*: the versions of a game share one zip, named after the main version. *Split*: each version has its own zip with only the files that differ, so the main version's zip is needed as well. *Non-merged*: each zip is complete.

## Files for Indy 800 (`indy800`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 003186.p6 | 512 | `b3443354` |
| 003187.f7 | 32 | `01dca5b9` |

## Notes

- Indy 800: never dumped: `003188.e5`, `003189.f4`.
- Indy 800: 288 bytes come from the game file itself, not from a zip (two PROMs that were never dumped, recreated from the manual).
