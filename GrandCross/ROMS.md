# ROMs needed for Grand Cross

- **ROM set version:** MAME 0.289. Another version works too if the CRCs are the same, because MiSTer finds each file by its CRC.
- **Folder on the SD card:** `games/mame`
- **BIOS:** none needed
- **ROMs are not included and can't be requested here.**

## Which zip files

The last three columns say which zips you need, depending on the kind of ROM set you have.

| Game file (`.mra`) | MAME set | The game file looks in | Merged set | Split set | Non-merged set |
| --- | --- | --- | --- | --- | --- |
| Grand Cross (v1.02F) | `gcpinbal` | `gcpinbal.zip`, `pwrflip.zip` | `gcpinbal.zip` | `gcpinbal.zip` | `gcpinbal.zip` |
| Power Flipper Pinball Shooting (v1.33) | `pwrflip` | `pwrflip.zip`, `gcpinbal.zip` | `pwrflip.zip` | `pwrflip.zip` | `pwrflip.zip` |

*Merged*: the versions of a game share one zip, named after the main version. *Split*: each version has its own zip with only the files that differ, so the main version's zip is needed as well. *Non-merged*: each zip is complete.

## Files for Grand Cross (v1.02F) (`gcpinbal`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 2_excellent.u43 | 524,288 | `d174bd7f` |
| 3_excellent.u45 | 524,288 | `0511ad56` |
| 4_excellent.u46 | 524,288 | `e0f3a1b4` |
| u1 | 1,048,576 | `afa459bb` |
| u6 | 1,048,576 | `c3f024e5` |
| 1_excellent.u10 | 131,072 | `79321550` |
| u13 | 2,097,152 | `62f3952f` |
| u55 | 524,288 | `b3063351` |
| u56 | 2,097,152 | `092b2c0f` |

## Files for Power Flipper Pinball Shooting (v1.33) (`pwrflip`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| p.f_1.33.u43 | 524,288 | `d760c987` |
| p.f.u45 | 524,288 | `6ad1a457` |
| p.f.u46 | 524,288 | `e0f3a1b4` |
| u1 | 1,048,576 | `afa459bb` |
| u6 | 1,048,576 | `c3f024e5` |
| p.f.u10 | 131,072 | `50e34549` |
| u13 | 2,097,152 | `62f3952f` |
| u55 | 524,288 | `b3063351` |
| u56 | 2,097,152 | `092b2c0f` |

## Notes

- Grand Cross (v1.02F); Power Flipper Pinball Shooting (v1.33): never dumped: `a.u72`, `b.u73`.
