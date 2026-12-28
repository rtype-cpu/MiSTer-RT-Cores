# ROMs needed for Cosmic Chasm

- **ROM set version:** MAME 0.289. Another version works too if the CRCs are the same, because MiSTer finds each file by its CRC.
- **Folder on the SD card:** `games/mame`
- **BIOS:** none needed
- **ROMs are not included and can't be requested here.**

## Which zip files

The last three columns say which zips you need, depending on the kind of ROM set you have.

| Game file (`.mra`) | MAME set | The game file looks in | Merged set | Split set | Non-merged set |
| --- | --- | --- | --- | --- | --- |
| Cosmic Chasm (set 1) | `cchasm` | `cchasm.zip` | `cchasm.zip` | `cchasm.zip` | `cchasm.zip` |
| Cosmic Chasm (set 2) | `cchasm1` | `cchasm1.zip`, `cchasm.zip` | `cchasm.zip` | `cchasm1.zip` and `cchasm.zip` | `cchasm1.zip` |

*Merged*: the versions of a game share one zip, named after the main version. *Split*: each version has its own zip with only the files that differ, so the main version's zip is needed as well. *Non-merged*: each zip is complete.

## Files for Cosmic Chasm (set 1) (`cchasm`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| chasm.u4 | 4,096 | `19244f25` |
| chasm.u12 | 4,096 | `5d702c7d` |
| chasm.u8 | 4,096 | `56a7ce8a` |
| chasm.u16 | 4,096 | `2e192db0` |
| chasm.u3 | 4,096 | `9c71c600` |
| chasm.u11 | 4,096 | `a4eb59a5` |
| chasm.u7 | 4,096 | `8308dd6e` |
| chasm.u15 | 4,096 | `9d3abf97` |
| u2 | 4,096 | `4e076ae7` |
| u10 | 4,096 | `cc9e19ca` |
| chasm.u6 | 4,096 | `a96525d2` |
| chasm.u14 | 4,096 | `8e426628` |
| u1 | 4,096 | `88b71027` |
| chasm.u9 | 4,096 | `d90c9773` |
| chasm.u5 | 4,096 | `e4a58b7d` |
| chasm.u13 | 4,096 | `877e849c` |
| 2732.bin | 4,096 | `715adc4a` |

## Files for Cosmic Chasm (set 2) (`cchasm1`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| chasm.u4 | 4,096 | `19244f25` | `cchasm.zip` |
| chasm.u12 | 4,096 | `5d702c7d` | `cchasm.zip` |
| chasm.u8 | 4,096 | `56a7ce8a` | `cchasm.zip` |
| chasm.u16 | 4,096 | `2e192db0` | `cchasm.zip` |
| chasm.u3 | 4,096 | `9c71c600` | `cchasm.zip` |
| chasm.u11 | 4,096 | `a4eb59a5` | `cchasm.zip` |
| chasm.u7 | 4,096 | `8308dd6e` | `cchasm.zip` |
| chasm.u15 | 4,096 | `9d3abf97` | `cchasm.zip` |
| chasm.u2 | 4,096 | `008b26ef` | `cchasm1.zip` |
| chasm.u10 | 4,096 | `c2c532a3` | `cchasm1.zip` |
| chasm.u6 | 4,096 | `a96525d2` | `cchasm.zip` |
| chasm.u14 | 4,096 | `8e426628` | `cchasm.zip` |
| chasm.u1 | 4,096 | `e02293f8` | `cchasm1.zip` |
| chasm.u9 | 4,096 | `d90c9773` | `cchasm.zip` |
| chasm.u5 | 4,096 | `e4a58b7d` | `cchasm.zip` |
| chasm.u13 | 4,096 | `877e849c` | `cchasm.zip` |
| 2732.bin | 4,096 | `715adc4a` | `cchasm.zip` |

## Notes

- Cosmic Chasm (set 1): in the MAME zip but not used by the core: `pal12l6.u76`, `pal12l6.u77`.
