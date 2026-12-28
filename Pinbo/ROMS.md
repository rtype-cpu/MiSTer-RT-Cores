# ROMs needed for Pinbo / Lasso

- **ROM set version:** MAME 0.289. Another version works too if the CRCs are the same, because MiSTer finds each file by its CRC.
- **Folder on the SD card:** `games/mame`
- **BIOS:** none needed
- **ROMs are not included and can't be requested here.**

## Which zip files

The last three columns say which zips you need, depending on the kind of ROM set you have.

| Game file (`.mra`) | MAME set | The game file looks in | Merged set | Split set | Non-merged set |
| --- | --- | --- | --- | --- | --- |
| Lasso | `lasso` | `lasso.zip` | `lasso.zip` | `lasso.zip` | `lasso.zip` |
| Pinbo (bootleg) | `pinbos` | `pinbos.zip`, `pinboa.zip`, `pinbo.zip` | `pinbo.zip` | `pinbos.zip` and `pinbo.zip` | `pinbos.zip` |
| Pinbo (set 1) | `pinbo` | `pinbo.zip` | `pinbo.zip` | `pinbo.zip` | `pinbo.zip` |
| Pinbo (set 2) | `pinboa` | `pinboa.zip`, `pinbo.zip` | `pinbo.zip` | `pinboa.zip` and `pinbo.zip` | `pinboa.zip` |

*Merged*: the versions of a game share one zip, named after the main version. *Split*: each version has its own zip with only the files that differ, so the main version's zip is needed as well. *Non-merged*: each zip is complete.

## Files for Lasso (`lasso`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| wm3 | 8,192 | `f93addd6` |
| wm4 | 8,192 | `77719859` |
| wmc | 4,096 | `8b4eb242` |
| wmb | 4,096 | `4658bcb9` |
| wma | 4,096 | `2e7de3e9` |
| wm5 | 4,096 | `7dc3ff07` |
| wm1 | 8,192 | `7db77256` |
| wm2 | 8,192 | `9e7d0b6f` |
| 82s123.69 | 32 | `1eabb04d` |
| 82s123.70 | 32 | `09060f8c` |

## Files for Pinbo (bootleg) (`pinbos`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| b4.bin | 8,192 | `d9452d4f` | `pinbos.zip` |
| b5.bin | 8,192 | `f80b204c` | `pinbos.zip` |
| b6.bin | 8,192 | `ae967d83` | `pinbos.zip` |
| b7.bin | 8,192 | `7a584b4e` | `pinbos.zip` |
| b8.bin | 8,192 | `32d1df14` | `pinbos.zip` |
| rom6.a1 | 16,384 | `74fe8e98` | `pinbo.zip` |
| rom8.c1 | 16,384 | `5a800fe7` | `pinbo.zip` |
| rom7.d1 | 16,384 | `327a3c21` | `pinbo.zip` |
| red.l10 | 256 | `e6c9ba52` | `pinbo.zip` |
| green.k10 | 256 | `1bf2d335` | `pinbo.zip` |
| blue.n10 | 256 | `e41250ad` | `pinbo.zip` |

## Files for Pinbo (set 1) (`pinbo`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| rom2.b7 | 8,192 | `9a185338` |
| rom3.e7 | 8,192 | `1cd1b3bd` |
| rom4.h7 | 8,192 | `ba043fa7` |
| rom5.j7 | 8,192 | `e71046c4` |
| rom1.s8 | 8,192 | `ca45a1be` |
| rom6.a1 | 16,384 | `74fe8e98` |
| rom8.c1 | 16,384 | `5a800fe7` |
| rom7.d1 | 16,384 | `327a3c21` |
| red.l10 | 256 | `e6c9ba52` |
| green.k10 | 256 | `1bf2d335` |
| blue.n10 | 256 | `e41250ad` |

## Files for Pinbo (set 2) (`pinboa`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| rom2.b7 | 8,192 | `9a185338` | `pinbo.zip` |
| 6.bin | 8,192 | `f80b204c` | `pinboa.zip` |
| 5.bin | 8,192 | `c57fe503` | `pinboa.zip` |
| 4.bin | 8,192 | `d632b598` | `pinboa.zip` |
| 8.bin | 8,192 | `32d1df14` | `pinboa.zip` |
| rom6.a1 | 16,384 | `74fe8e98` | `pinbo.zip` |
| rom8.c1 | 16,384 | `5a800fe7` | `pinbo.zip` |
| 2.bin | 16,384 | `33cac92e` | `pinboa.zip` |
| red.l10 | 256 | `e6c9ba52` | `pinbo.zip` |
| green.k10 | 256 | `1bf2d335` | `pinbo.zip` |
| blue.n10 | 256 | `e41250ad` | `pinbo.zip` |
