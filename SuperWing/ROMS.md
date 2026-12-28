# ROMs needed for Super Wing

Get a **merged MAME 0.289 ROM set** and put the zips listed here in `games/mame` on the SD card. That is all you need. A set of another version works too if its files have the same CRCs.

- **BIOS:** none needed
- **ROMs are not included and can't be requested here.**

## Which zip files

| Game | Zip files |
| --- | --- |
| Super Wing (alternate) | `superwng.zip` |
| Super Wing | `superwng.zip` |

*Split and non-merged sets work too.* Then also copy the zip named after the version you want to play. Its name stands in brackets in the lists of files below. With a split set you need the main version's zip as well.

## Files for Super Wing (`superwng`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 2.5l | 8,192 | `8d102f8d` |
| 3.5m | 8,192 | `3b08bd19` |
| 4.5p | 8,192 | `6a49746d` |
| 5.5r | 8,192 | `ebd23487` |
| 6.8s (bad dump) | 16,384 | `774433e0` |
| 1.1a | 8,192 | `a70aa39e` |
| 7.8p | 16,384 | `b472603c` |

## Notes

- Super Wing: never dumped: `bprom.bin`.
- Super Wing: marked in MAME as a bad dump: `6.8s`.
- Super Wing (alternate); Super Wing: 64 bytes come from the game file itself, not from a zip (colours made up in MAME, because the colour PROMs were never dumped).
- Super Wing (alternate): the game file changes 221 bytes after loading, a repair of the badly dumped `6.8s` worked out from the program.
