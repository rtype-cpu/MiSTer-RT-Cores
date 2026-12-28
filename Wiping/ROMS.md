# ROMs needed for Wiping / Rug Rats / Fire Battle

- **ROM set version:** MAME 0.289. Another version works too if the CRCs are the same, because MiSTer finds each file by its CRC.
- **Folder on the SD card:** `games/mame`
- **BIOS:** none needed
- **ROMs are not included and can't be requested here.**

## Which zip files

The last three columns say which zips you need, depending on the kind of ROM set you have.

| Game file (`.mra`) | MAME set | The game file looks in | Merged set | Split set | Non-merged set |
| --- | --- | --- | --- | --- | --- |
| Alone Shettle Crew | `shettle` | `shettle.zip` | `shettle.zip` | `shettle.zip` | `shettle.zip` |
| Fire Battle | `firebatl` | `firebatl.zip` | `firebatl.zip` | `firebatl.zip` | `firebatl.zip` |
| Rug Rats | `rugrats` | `rugrats.zip`, `wiping.zip` | `wiping.zip` | `rugrats.zip` and `wiping.zip` | `rugrats.zip` |
| Wiping | `wiping` | `wiping.zip` | `wiping.zip` | `wiping.zip` | `wiping.zip` |

*Merged*: the versions of a game share one zip, named after the main version. *Split*: each version has its own zip with only the files that differ, so the main version's zip is needed as well. *Non-merged*: each zip is complete.

## Files for Alone Shettle Crew (`shettle`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 1.bin | 8,192 | `e2b25df4` |
| 2.bin | 8,192 | `a24bf4ad` |
| 3.bin | 8,192 | `b88e8213` |
| d.bin | 8,192 | `1e2e7365` |
| 0.5d | 4,096 | `fa6261da` |
| e.bin | 8,192 | `a3cef381` |
| prom-4.2f | 32 | `befab139` |
| prom-6.4h | 256 | `1abbc864` |
| prom-5.3r | 256 | `0f64edb9` |
| 4.bin | 8,192 | `c9da4245` |
| prom-2.bin | 256 | `bd2c080b` |
| prom-3.bin | 256 | `4017a2a6` |

## Files for Fire Battle (`firebatl`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| rom01.e8 | 8,192 | `10e24ef6` |
| rom02.d8 | 8,192 | `47f79bee` |
| rom03.c8 | 8,192 | `693459b9` |
| rom04.r6 | 8,192 | `5f232d9a` |
| rom14.f4 | 8,192 | `36a508a7` |
| rom13.h4 | 8,192 | `a2ec508e` |
| rom12.j4 | 8,192 | `f80ece92` |
| rom11.k4 | 8,192 | `b293e701` |
| rom09.n4 | 8,192 | `77ea3e39` |
| rom08.p4 | 8,192 | `1b7585dd` |
| rom07.s4 | 8,192 | `e3ec9825` |
| rom06.u4 | 8,192 | `d29fab5f` |
| rom15.m4 | 4,096 | `8b5464d6` |
| prom6.h1 | 256 | `b117d22c` |
| prom7.f1 | 256 | `9b6b4f56` |
| prom8.e1 | 256 | `67cb68ae` |
| prom9.p2 | 256 | `dd015b80` |
| prom10.n2 | 256 | `71b768c7` |
| prom4.s1 | 256 | `06523b81` |
| prom5.p1 | 256 | `75ea8f70` |
| prom11.m2 | 256 | `ba42a582` |
| prom12.h2 | 256 | `f2540c51` |
| prom13.w8 | 256 | `4e2a2781` |
| rom05.f3 | 8,192 | `21544cd6` |
| prom3.j4 | 256 | `bd2c080b` |
| prom2.k2 | 256 | `4017a2a6` |

## Files for Rug Rats (`rugrats`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| 1.1d | 8,192 | `e7e1bd6d` | `rugrats.zip` |
| 2.2d | 8,192 | `5f47b9ad` | `rugrats.zip` |
| 3.3d | 8,192 | `3d748d1a` | `rugrats.zip` |
| 4.3b | 8,192 | `d4a92c38` | `rugrats.zip` |
| 8.2d | 4,096 | `a3dcaca5` | `rugrats.zip` |
| 7.13c | 8,192 | `fe1191dd` | `rugrats.zip` |
| g13.13g | 32 | `f21238f0` | `rugrats.zip` |
| eiif4.4f | 256 | `cfc90f3d` | `rugrats.zip` |
| eiif4.11e | 256 | `cfc90f3d` | `rugrats.zip` |
| 5.8c | 8,192 | `67bafbbf` | `wiping.zip` |
| 6.9c | 8,192 | `cac84a87` | `wiping.zip` |
| e8.8e | 256 | `bd2c080b` | `wiping.zip` |
| e9.9e | 256 | `4017a2a6` | `wiping.zip` |

## Files for Wiping (`wiping`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 1 | 8,192 | `b55d0d19` |
| 2 | 8,192 | `b1f96e47` |
| 3 | 8,192 | `c67bab5a` |
| 4 | 4,096 | `a1547e18` |
| 8 | 4,096 | `601160f6` |
| 7 | 8,192 | `2c2cc054` |
| wip-g13.bin | 32 | `b858b897` |
| wip-f4.bin | 256 | `3f56c8d5` |
| wip-e11.bin | 256 | `e7400715` |
| rugr5c8 | 8,192 | `67bafbbf` |
| rugr6c9 | 8,192 | `cac84a87` |
| wip-e8.bin | 256 | `bd2c080b` |
| wip-e9.bin | 256 | `4017a2a6` |

## Notes

- Alone Shettle Crew: in the MAME zip but not used by the core: `prom-7.7b`, `prom-1.bin`.
- Fire Battle: in the MAME zip but not used by the core: `prom1.n2`.
