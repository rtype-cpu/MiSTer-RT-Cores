# ROMs needed for Redline Racer

- **ROM set version:** MAME 0.289. Another version works too if the CRCs are the same, because MiSTer finds each file by its CRC.
- **Folder on the SD card:** `games/mame`
- **BIOS:** none needed
- **ROMs are not included and can't be requested here.**

## Which zip files

The last three columns say which zips you need, depending on the kind of ROM set you have.

| Game file (`.mra`) | MAME set | The game file looks in | Merged set | Split set | Non-merged set |
| --- | --- | --- | --- | --- | --- |
| Redline Racer (2 players) | `redlin2p` | `redlin2p.zip` | `redlin2p.zip` | `redlin2p.zip` | `redlin2p.zip` |

*Merged*: the versions of a game share one zip, named after the main version. *Split*: each version has its own zip with only the files that differ, so the main version's zip is needed as well. *Non-merged*: each zip is complete.

## Files for Redline Racer (2 players) (`redlin2p`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 02-13932-01.u23t | 65,536 | `ecdf0fbe` |
| 02-13931-01.u22t | 65,536 | `16d01978` |
| 02-13907-01.u3 | 16,384 | `b760d63e` |
| 02-13908-01.u4 | 16,384 | `a30739d3` |
| 02-13909-01.u5 | 16,384 | `aaf16ad7` |
| 02-13910-01.u6 | 16,384 | `d03469eb` |
| 02-13911-01.u7 | 16,384 | `8ee1f547` |
| 02-13912-01.u8 | 16,384 | `e5b57eac` |
| 02-13913-01.u9 | 16,384 | `02886071` |
| u17t | 65,536 | `8d26f221` |
| u28t | 65,536 | `7aa21b2c` |
| 02-13930-01.u93 | 16,384 | `0721f42e` |
| 02-13929-01.u94 | 16,384 | `1522e7b2` |
| 02-13928-01.u95 | 16,384 | `c321b5d1` |
| 02-13920-01.u70 | 16,384 | `f343d34a` |
| 02-13921-01.u92 | 16,384 | `c9ba8d41` |
| 02-13922-01.u69 | 16,384 | `276cfba0` |
| 02-13923-01.u91 | 16,384 | `4a88ea34` |
| 02-13924-01.u68 | 16,384 | `3995cb7e` |
| 02-13926-01.u67 | 16,384 | `daa30add` |
| 02-13927-01.u89 | 16,384 | `30e60fb5` |
| eeprom-redlin2p.bin | 128 | `e632970c` |

## Notes

- Redline Racer (2 players): never dumped: `pal16l8-2601.25t`.
- Redline Racer (2 players): in the MAME zip but not used by the core: `pl20x10-0501.u21`.
