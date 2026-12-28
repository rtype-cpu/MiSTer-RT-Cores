# ROMs needed for Super Wing

- **ROM set version:** MAME 0.289. Another version works too if the CRCs are the same, because MiSTer finds each file by its CRC.
- **Folder on the SD card:** `games/mame`
- **BIOS:** none needed
- **ROMs are not included and can't be requested here.**

## Which zip files

The last three columns say which zips you need, depending on the kind of ROM set you have.

| Game file (`.mra`) | MAME set | The game file looks in | Merged set | Split set | Non-merged set |
| --- | --- | --- | --- | --- | --- |
| Super Wing (alternate) | `superwng` | `superwng.zip` | `superwng.zip` | `superwng.zip` | `superwng.zip` |
| Super Wing | `superwng` | `superwng.zip` | `superwng.zip` | `superwng.zip` | `superwng.zip` |

*Merged*: the versions of a game share one zip, named after the main version. *Split*: each version has its own zip with only the files that differ, so the main version's zip is needed as well. *Non-merged*: each zip is complete.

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
