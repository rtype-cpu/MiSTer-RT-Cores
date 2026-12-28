# ROMs needed for Lady Frog / Touche Me

- **ROM set version:** MAME 0.289. Another version works too if the CRCs are the same, because MiSTer finds each file by its CRC.
- **Folder on the SD card:** `games/mame`
- **BIOS:** none needed
- **ROMs are not included and can't be requested here.**

## Which zip files

The last three columns say which zips you need, depending on the kind of ROM set you have.

| Game file (`.mra`) | MAME set | The game file looks in | Merged set | Split set | Non-merged set |
| --- | --- | --- | --- | --- | --- |
| Lady Frog | `ladyfrog` | `ladyfrog.zip` | `ladyfrog.zip` | `ladyfrog.zip` | `ladyfrog.zip` |
| Touche Me (set 1) | `toucheme` | `toucheme.zip` | `toucheme.zip` | `toucheme.zip` | `toucheme.zip` |
| Touche Me (set 2, harder) | `touchemea` | `touchemea.zip`, `toucheme.zip` | `toucheme.zip` | `touchemea.zip` and `toucheme.zip` | `touchemea.zip` |

*Merged*: the versions of a game share one zip, named after the main version. *Split*: each version has its own zip with only the files that differ, so the main version's zip is needed as well. *Non-merged*: each zip is complete.

## Files for Lady Frog (`ladyfrog`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 2.107 | 65,536 | `fa4466e6` |
| 1.115 | 32,768 | `b0932498` |
| 3.32 | 65,536 | `8a27fc0a` |
| 4.33 | 65,536 | `e1a137d3` |
| 5.34 | 65,536 | `7816925f` |
| 6.8 | 65,536 | `61b3baaa` |
| 7.9 | 65,536 | `88aaff58` |
| 8.10 | 65,536 | `8c73baa1` |

## Files for Touche Me (set 1) (`toucheme`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 2.ic107 | 65,536 | `26f4580b` |
| 1.ic115 | 32,768 | `902589aa` |
| 3.ic32 | 65,536 | `223b4435` |
| 4.ic33 | 65,536 | `96dcc2f3` |
| 5.ic34 | 65,536 | `b8667a6b` |
| 6.ic8 | 65,536 | `d257382f` |
| 7.ic9 | 65,536 | `feb1b974` |
| 8.ic10 | 65,536 | `fc6808bf` |

## Files for Touche Me (set 2, harder) (`touchemea`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| 2.ic107 | 65,536 | `4e72312d` | `touchemea.zip` |
| 1.ic115 | 32,768 | `902589aa` | `toucheme.zip` |
| 3.ic32 | 65,536 | `223b4435` | `toucheme.zip` |
| 4.ic33 | 65,536 | `96dcc2f3` | `toucheme.zip` |
| 5.ic34 | 65,536 | `b8667a6b` | `toucheme.zip` |
| 6.ic8 | 65,536 | `d257382f` | `toucheme.zip` |
| 7.ic9 | 65,536 | `feb1b974` | `toucheme.zip` |
| 8.ic10 | 65,536 | `fc6808bf` | `toucheme.zip` |
