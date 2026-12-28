# ROMs needed for Joyful Road / Munch Mobile

- **ROM set version:** MAME 0.289. Another version works too if the CRCs are the same, because MiSTer finds each file by its CRC.
- **Folder on the SD card:** `games/mame`
- **BIOS:** none needed
- **ROMs are not included and can't be requested here.**

## Which zip files

The last three columns say which zips you need, depending on the kind of ROM set you have.

| Game file (`.mra`) | MAME set | The game file looks in | Merged set | Split set | Non-merged set |
| --- | --- | --- | --- | --- | --- |
| Joyful Road (Japan) | `joyfulr` | `joyfulr.zip` | `joyfulr.zip` | `joyfulr.zip` | `joyfulr.zip` |
| Munch Mobile (US) | `mnchmobl` | `mnchmobl.zip`, `joyfulr.zip` | `joyfulr.zip` | `mnchmobl.zip` and `joyfulr.zip` | `mnchmobl.zip` |

*Merged*: the versions of a game share one zip, named after the main version. *Split*: each version has its own zip with only the files that differ, so the main version's zip is needed as well. *Non-merged*: each zip is complete.

## Files for Joyful Road (Japan) (`joyfulr`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| m1j.10e | 8,192 | `1fe86e25` |
| m2j.10d | 8,192 | `b144b9a6` |
| mu.2j | 8,192 | `420adbd4` |
| s1.10a | 4,096 | `c0bcc301` |
| s2.10b | 4,096 | `96aa11ca` |
| b1.2c | 4,096 | `8ce3a403` |
| b2.2b | 4,096 | `0df28913` |
| f1j.1g | 8,192 | `93c3c17e` |
| f2j.3g | 8,192 | `b3fb5bd2` |
| f3j.5g | 8,192 | `772a7527` |
| h | 8,192 | `332584de` |
| a2001.clr | 256 | `1b16b907` |

## Files for Munch Mobile (US) (`mnchmobl`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| m1.10e | 8,192 | `a4bebc6a` | `mnchmobl.zip` |
| m2.10d | 8,192 | `f502d466` | `mnchmobl.zip` |
| mu.2j | 8,192 | `420adbd4` | `joyfulr.zip` |
| s1.10a | 4,096 | `c0bcc301` | `joyfulr.zip` |
| s2.10b | 4,096 | `96aa11ca` | `joyfulr.zip` |
| b1.2c | 4,096 | `8ce3a403` | `joyfulr.zip` |
| b2.2b | 4,096 | `0df28913` | `joyfulr.zip` |
| f1.1g | 8,192 | `b75411d4` | `mnchmobl.zip` |
| f2.3g | 8,192 | `539a43ba` | `mnchmobl.zip` |
| f3.5g | 8,192 | `ec996706` | `mnchmobl.zip` |
| h | 8,192 | `332584de` | `joyfulr.zip` |
| a2001.clr | 256 | `1b16b907` | `joyfulr.zip` |
