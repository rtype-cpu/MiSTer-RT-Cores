# ROMs needed for Darwin 4078

- **ROM set version:** MAME 0.289. Another version works too if the CRCs are the same, because MiSTer finds each file by its CRC.
- **Folder on the SD card:** `games/mame`
- **BIOS:** none needed
- **ROMs are not included and can't be requested here.**

## Which zip files

The last three columns say which zips you need, depending on the kind of ROM set you have.

| Game file (`.mra`) | MAME set | The game file looks in | Merged set | Split set | Non-merged set |
| --- | --- | --- | --- | --- | --- |
| Darwin 4078 (Japan) | `darwin` | `darwin.zip` | `darwin.zip` | `darwin.zip` | `darwin.zip` |

*Merged*: the versions of a game share one zip, named after the main version. *Split*: each version has its own zip with only the files that differ, so the main version's zip is needed as well. *Non-merged*: each zip is complete.

## Files for Darwin 4078 (Japan) (`darwin`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| darw_04.rom | 16,384 | `0eabf21c` |
| darw_05.rom | 32,768 | `e771f864` |
| darw_07.rom | 32,768 | `97ac052c` |
| darw_06.rom | 32,768 | `2a9fb208` |
| darw_09.rom | 8,192 | `067b4cf5` |
| darw_03.rom | 32,768 | `57d0350d` |
| darw_02.rom | 32,768 | `559a71ab` |
| darw_01.rom | 32,768 | `15a16973` |
| darw_10.rom | 32,768 | `487a014c` |
| darw_11.rom | 32,768 | `548ce2d1` |
| darw_12.rom | 32,768 | `faba5fef` |
| df.12 | 256 | `89b952ef` |
| df.13 | 256 | `d595e91d` |
| darw_08.rom | 32,768 | `6b580d58` |

## Notes

- Darwin 4078 (Japan): in the MAME zip but not used by the core: `1-pal16r4pc.bin`, `2-pal16r4pc.bin`, `3-pal16r4pc.bin`.
