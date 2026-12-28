# ROMs needed for Future Flash / Laser Base

- **ROM set version:** MAME 0.289. Another version works too if the CRCs are the same, because MiSTer finds each file by its CRC.
- **Folder on the SD card:** `games/mame`
- **BIOS:** none needed
- **ROMs are not included and can't be requested here.**

## Which zip files

The last three columns say which zips you need, depending on the kind of ROM set you have.

| Game file (`.mra`) | MAME set | The game file looks in | Merged set | Split set | Non-merged set |
| --- | --- | --- | --- | --- | --- |
| Future Flash | `futflash` | `futflash.zip` | `futflash.zip` | `futflash.zip` | `futflash.zip` |
| Future Flash (set 2) | `futflasha` | `futflasha.zip`, `futflash.zip` | `futflash.zip` | `futflasha.zip` and `futflash.zip` | `futflasha.zip` |
| Laser Base (set 2) | `laserbasa` | `laserbasa.zip`, `futflash.zip` | `futflash.zip` | `laserbasa.zip` and `futflash.zip` | `laserbasa.zip` |
| Laser Base | `laserbas` | `laserbas.zip`, `futflash.zip` | `futflash.zip` | `laserbas.zip` and `futflash.zip` | `laserbas.zip` |

*Merged*: the versions of a game share one zip, named after the main version. *Split*: each version has its own zip with only the files that differ, so the main version's zip is needed as well. *Non-merged*: each zip is complete.

## Files for Future Flash (set 1) (`futflash`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| ff.1 | 4,096 | `bcd6b998` |
| ff.2 | 4,096 | `1b1f6953` |
| ff.3 | 4,096 | `30008f04` |
| ff.4 | 4,096 | `e559aa12` |
| ff.5 | 4,096 | `6459073e` |
| ff.6 | 4,096 | `a8b17f49` |
| ff.7 | 4,096 | `9d2148d7` |
| ff.8 | 2,048 | `623f558f` |

## Files for Future Flash (set 2) (`futflasha`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| 1.a8 | 4,096 | `c41fcd92` | `futflasha.zip` |
| 2.a9 | 4,096 | `4375ecb4` | `futflasha.zip` |
| 3.a10 | 4,096 | `da415ea9` | `futflasha.zip` |
| 4.a11 | 4,096 | `16c8fd53` | `futflasha.zip` |
| 5.a12 | 4,096 | `6459073e` | `futflash.zip` |
| 6.b8 | 4,096 | `ddf623ee` | `futflasha.zip` |
| 7.b9 | 4,096 | `9d2148d7` | `futflash.zip` |
| 8.b10 | 2,048 | `a539dd18` | `futflasha.zip` |

## Files for Laser Base (set 2) (`laserbasa`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| 2732.u1 | 4,096 | `f3ab00dc` | `laserbasa.zip` |
| 2732.u2 | 4,096 | `0ba2236c` | `laserbasa.zip` |
| mb8532.u3 | 4,096 | `c58a7745` | `laserbasa.zip` |
| mbm2732.u4 | 4,096 | `00f9d909` | `laserbasa.zip` |
| 2732.u5 | 4,096 | `6459073e` | `futflash.zip` |
| 2732.u6 | 4,096 | `a2dc1e7e` | `laserbasa.zip` |
| 2732.u7 | 4,096 | `9d2148d7` | `futflash.zip` |
| mb8516.u8 | 2,048 | `623f558f` | `futflash.zip` |

## Files for Laser Base (set 1) (`laserbas`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| mb8532.1 | 4,096 | `ef85e0c5` | `laserbas.zip` |
| mb8532.2 | 4,096 | `0ba2236c` | `laserbas.zip` |
| mb8532.3 | 4,096 | `83998e0b` | `laserbas.zip` |
| mb8532.4 | 4,096 | `00f9d909` | `laserbas.zip` |
| lb2532.5 | 4,096 | `6459073e` | `futflash.zip` |
| lb2532.6 | 4,096 | `a2dc1e7e` | `laserbas.zip` |
| mb8532.7 | 4,096 | `9d2148d7` | `futflash.zip` |
| mb8516.8 | 2,048 | `623f558f` | `futflash.zip` |
