# ROMs needed for Futari Mahjong Ron II

- **ROM set version:** MAME 0.289. Another version works too if the CRCs are the same, because MiSTer finds each file by its CRC.
- **Folder on the SD card:** `games/mame`
- **BIOS:** none needed
- **ROMs are not included and can't be requested here.**

## Which zip files

The last three columns say which zips you need, depending on the kind of ROM set you have.

| Game file (`.mra`) | MAME set | The game file looks in | Merged set | Split set | Non-merged set |
| --- | --- | --- | --- | --- | --- |
| Futari Mahjong Ron II (set 1) | `ron2` | `ron2.zip`, `ron2a.zip` | `ron2.zip` | `ron2.zip` and `ron2a.zip` | `ron2.zip` and `ron2a.zip` |
| Futari Mahjong Ron II (set 2) | `ron2a` | `ron2.zip`, `ron2a.zip` | `ron2.zip` | `ron2.zip` and `ron2a.zip` | `ron2a.zip` |

*Merged*: the versions of a game share one zip, named after the main version. *Split*: each version has its own zip with only the files that differ, so the main version's zip is needed as well. *Non-merged*: each zip is complete.

## Files for Futari Mahjong Ron II (set 1) (`ron2`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| r0__1.9h | 4,096 | `82a55ad4` | `ron2.zip` |
| r0__2.9k | 4,096 | `6b654f8b` | `ron2.zip` |
| r0__3.9l | 4,096 | `6a8c1ef0` | `ron2.zip` |
| r0__4.9n | 4,096 | `86340522` | `ron2.zip` |
| r0__5.8h | 4,096 | `3a28ad40` | `ron2.zip` |
| r0_mu.4a | 2,048 | `3491d8d5` | `ron2.zip` |
| r0__b.4k | 2,048 | `8a61cdde` | `ron2.zip` |
| r0_a1.4n | 2,048 | `2d6276f4` | `ron2.zip` |
| r0_a2.4l | 2,048 | `2fe4a54f` | `ron2.zip` |
| 82s123_5.1n | 32 | `869784fa` | `ron2.zip` |
| 82s129_3.2n | 256 | `018ab2a0` | `ron2.zip` |
| 82s129_4.2m | 256 | `f3c05d59` | `ron2.zip` |
| rn_v0.4c, from `ron2a.zip` | 4,096 | `6d6ba272` | `ron2a.zip` |

## Files for Futari Mahjong Ron II (set 2) (`ron2a`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| rn_1.9h | 4,096 | `71191daf` | `ron2a.zip` |
| rn_2.9k | 4,096 | `e018e877` | `ron2a.zip` |
| rn_3.9l | 4,096 | `eff4d1ab` | `ron2a.zip` |
| rn_4.9n | 4,096 | `06418e2f` | `ron2a.zip` |
| rn_5.8h | 4,096 | `61730068` | `ron2a.zip` |
| rn_mu.4a | 2,048 | `3491d8d5` | `ron2.zip` |
| rn_v0.4c | 4,096 | `6d6ba272` | `ron2a.zip` |
| rn_b.4k | 2,048 | `8a61cdde` | `ron2.zip` |
| rn_a1.4n | 2,048 | `2d6276f4` | `ron2.zip` |
| rn_a2.4l | 2,048 | `2fe4a54f` | `ron2.zip` |
| 82s123_5.1n (bad dump) | 32 | `869784fa` | `ron2.zip` |
| 82s129_3.2n (bad dump) | 256 | `018ab2a0` | `ron2.zip` |
| 82s129_4.2m (bad dump) | 256 | `f3c05d59` | `ron2.zip` |

## Notes

- Futari Mahjong Ron II (set 1): in the MAME zip but not used by the core: `r0_v0.4c`, `82s123_1.6b`, `82s123_2.6c`.
- Futari Mahjong Ron II (set 2): marked in MAME as a bad dump: `82s123_5.1n`, `82s129_3.2n`, `82s129_4.2m`.
- Futari Mahjong Ron II (set 2): in the MAME zip but not used by the core: `82s123_1.6b`, `82s123_2.6c`.
