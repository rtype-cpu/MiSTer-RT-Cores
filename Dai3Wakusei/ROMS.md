# ROMs needed for Dai 3 Wakusei / Warp-1 / Runaway

- **ROM set version:** MAME 0.289. Another version works too if the CRCs are the same, because MiSTer finds each file by its CRC.
- **Folder on the SD card:** `games/mame`
- **BIOS:** none needed
- **ROMs are not included and can't be requested here.**

## Which zip files

The last three columns say which zips you need, depending on the kind of ROM set you have.

| Game file (`.mra`) | MAME set | The game file looks in | Merged set | Split set | Non-merged set |
| --- | --- | --- | --- | --- | --- |
| Dai 3 Wakusei | `dai3wksi` | `dai3wksi.zip` | `dai3wksi.zip` | `dai3wksi.zip` | `dai3wksi.zip` |
| Runaway | `runaways` | `runaways.zip` | `runaways.zip` | `runaways.zip` | `runaways.zip` |
| Warp-1 (Taito) | `warp1t` | `warp1t.zip`, `warp1.zip` | `warp1.zip` | `warp1t.zip` and `warp1.zip` | `warp1t.zip` |
| Warp-1 (bootleg, black and white) | `warp1bl` | `warp1bl.zip`, `warp1.zip` | `warp1.zip` | `warp1bl.zip` | `warp1bl.zip` |
| Warp-1 | `warp1` | `warp1.zip` | `warp1.zip` | `warp1.zip` | `warp1.zip` |

*Merged*: the versions of a game share one zip, named after the main version. *Split*: each version has its own zip with only the files that differ, so the main version's zip is needed as well. *Non-merged*: each zip is complete.

## Files for Dai 3 Wakusei (Japan) (`dai3wksi`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| tvg_13.6 | 2,048 | `8e8b40b1` |
| tvg_14.7 | 2,048 | `d48cbabe` |
| tvg_15.8 | 2,048 | `cf44bd60` |
| tvg_16.9 | 1,024 | `ae723f56` |

## Files for Runaway (Sun Electronics, Japan) (`runaways`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| gf10 | 2,048 | `3d8ace0a` |
| gf11 | 2,048 | `a67b889f` |
| gf12 | 2,048 | `10350c4c` |

## Files for Warp-1 (Japan, Taito license) (`warp1t`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| tvg_23.6 | 2,048 | `2025a316` | `warp1t.zip` |
| tvg_24.7 | 2,048 | `6cca323d` | `warp1.zip` |
| tvg_25.8 | 2,048 | `5aa6eb1e` | `warp1.zip` |
| tvg_26.9 | 1,024 | `6bf25327` | `warp1t.zip` |

## Files for Warp-1 (Japan, bootleg) (`warp1bl`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 0 | 1,024 | `d4383a9a` |
| 1 | 1,024 | `6005eddc` |
| 2 | 1,024 | `76ea7ebc` |
| 3 | 1,024 | `0c34ef33` |
| 4 | 1,024 | `41ffad36` |
| 5 | 1,024 | `f67a1e1d` |
| 6 | 1,024 | `44e9327f` |

## Files for Warp-1 (Japan) (`warp1`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| tvg_23.6 | 2,048 | `c956b3a8` |
| tvg_24.7 | 2,048 | `6cca323d` |
| tvg_25.8 | 2,048 | `5aa6eb1e` |
| tvg_26.9 | 1,024 | `840c1a75` |
