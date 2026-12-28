# ROMs needed for Ping-Pong King

- **ROM set version:** MAME 0.289. Another version works too if the CRCs are the same, because MiSTer finds each file by its CRC.
- **Folder on the SD card:** `games/mame`
- **BIOS:** none needed
- **ROMs are not included and can't be requested here.**

## Which zip files

The last three columns say which zips you need, depending on the kind of ROM set you have.

| Game file (`.mra`) | MAME set | The game file looks in | Merged set | Split set | Non-merged set |
| --- | --- | --- | --- | --- | --- |
| Ping-Pong King | `ppking` | `ppking.zip` | `ppking.zip` | `ppking.zip` | `ppking.zip` |

*Merged*: the versions of a game share one zip, named after the main version. *Split*: each version has its own zip with only the files that differ, so the main version's zip is needed as well. *Non-merged*: each zip is complete.

## Files for Ping-Pong King (`ppking`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| q1_1.a1 | 8,192 | `b74b2718` |
| q1_2.b1 | 8,192 | `1b1e4cd4` |
| q0_3.c1 | 8,192 | `6a7acf8e` |
| q0_4.d1 | 8,192 | `b83eb6d5` |
| q0_5.e1 | 16,384 | `4d2007e2` |
| q0_17.6f | 8,192 | `f7fe0d24` |
| q0_16.6e | 8,192 | `b1e32588` |
| q0_19.5n | 8,192 | `4bcf896d` |
| q0_18.5m | 8,192 | `89ba64f8` |
| q0_15.1r | 8,192 | `fbd33219` |
| q0_12.1j | 8,192 | `b1a44482` |
| q0_13.1k | 8,192 | `468f35e6` |
| q0_14.1m | 8,192 | `eed04a7f` |
| q0_6.k1 | 8,192 | `bb3d666c` |
| q0_7.l1 | 8,192 | `16a2550e` |
| q0_8.m1 | 8,192 | `41235b22` |
| q0_9.p1 | 8,192 | `74cc94b2` |
| q0_10.r1 | 8,192 | `af438cc6` |

## Notes

- Ping-Pong King: in the MAME zip but not used by the core: `q1`, `q2`.
