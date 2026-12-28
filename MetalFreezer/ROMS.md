# ROMs needed for Metal Freezer

- **ROM set version:** MAME 0.289. Another version works too if the CRCs are the same, because MiSTer finds each file by its CRC.
- **Folder on the SD card:** `games/mame`
- **BIOS and chip files:** `t5182.zip` with `t5182.rom` (8,192 bytes, CRC `d354c8fc`)
- **ROMs are not included and can't be requested here.**

## Which zip files

The last three columns say which zips you need, depending on the kind of ROM set you have.

| Game file (`.mra`) | MAME set | The game file looks in | Merged set | Split set | Non-merged set |
| --- | --- | --- | --- | --- | --- |
| Metal Freezer (Japan) | `metlfrzr` | `metlfrzr.zip`, `t5182.zip` | `metlfrzr.zip` and `t5182.zip` | `metlfrzr.zip` and `t5182.zip` | `metlfrzr.zip` and `t5182.zip` |

*Merged*: the versions of a game share one zip, named after the main version. *Split*: each version has its own zip with only the files that differ, so the main version's zip is needed as well. *Non-merged*: each zip is complete.

## Files for Metal Freezer (Japan) (`metlfrzr`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 1.15j | 32,768 | `f59b5fa2` |
| 2.14j | 65,536 | `21ecc248` |
| 3.4h | 32,768 | `36f88e54` |
| 10.5a | 65,536 | `3313e74a` |
| 12.7a | 65,536 | `6da5fda9` |
| 11.6a | 65,536 | `fa6490b8` |
| 13.9a | 65,536 | `a4f689ec` |
| 14.13a | 65,536 | `a9cd5225` |
| 16.11a | 65,536 | `92f2cb49` |
| 15.12a | 65,536 | `ce5c4c8b` |
| 17.10a | 65,536 | `3fec33f7` |
| t5182.rom, from `t5182.zip` | 8,192 | `d354c8fc` |

## Notes

- Metal Freezer (Japan): in the MAME zip but not used by the core: `n8s129a.7f`, `n82s135n.9c`, `pld3.14h.bin`, `pld8.4d.bin`.
