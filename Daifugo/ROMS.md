# ROMs needed for Dai-Fugo

- **ROM set version:** MAME 0.289. Another version works too if the CRCs are the same, because MiSTer finds each file by its CRC.
- **Folder on the SD card:** `games/mame`
- **BIOS:** none needed
- **ROMs are not included and can't be requested here.**

## Which zip files

The last three columns say which zips you need, depending on the kind of ROM set you have.

| Game file (`.mra`) | MAME set | The game file looks in | Merged set | Split set | Non-merged set |
| --- | --- | --- | --- | --- | --- |
| Daifugo (Japan) | `daifugo` | `daifugo.zip` | `daifugo.zip` | `daifugo.zip` | `daifugo.zip` |

*Merged*: the versions of a game share one zip, named after the main version. *Split*: each version has its own zip with only the files that differ, so the main version's zip is needed as well. *Non-merged*: each zip is complete.

## Files for Daifugo (Japan) (`daifugo`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| ca2_1.1c | 8,192 | `cef063a1` |
| ca2_2.1d | 8,192 | `29e17bb9` |
| ca2_3.1e | 8,192 | `570dc665` |
| ca2_4.1h | 4,096 | `85a1707c` |
| ca1_5.7c | 8,192 | `36f08de2` |
| ca1_6.7d | 8,192 | `c70b8f3d` |
| ca1_7.7e | 8,192 | `12a6ba09` |
| tbp18s030.7l | 32 | `bd674823` |
| tbp24s10.6k | 256 | `6bd28c7a` |

## Notes

- Daifugo (Japan): in the MAME zip but not used by the core: `iomcu.bin`.
