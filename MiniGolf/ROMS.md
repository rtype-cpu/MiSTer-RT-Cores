# ROMs needed for Mini Golf

- **ROM set version:** MAME 0.289. Another version works too if the CRCs are the same, because MiSTer finds each file by its CRC.
- **Folder on the SD card:** `games/mame`
- **BIOS:** none needed
- **ROMs are not included and can't be requested here.**

## Which zip files

The last three columns say which zips you need, depending on the kind of ROM set you have.

| Game file (`.mra`) | MAME set | The game file looks in | Merged set | Split set | Non-merged set |
| --- | --- | --- | --- | --- | --- |
| Mini Golf (Atari, prototype) | `mgolf` | `mgolf.zip` | `mgolf.zip` | `mgolf.zip` | `mgolf.zip` |

*Merged*: the versions of a game share one zip, named after the main version. *Split*: each version has its own zip with only the files that differ, so the main version's zip is needed as well. *Non-merged*: each zip is complete.

## Files for Mini Golf (Atari, prototype) (`mgolf`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 33496-01.e1 | 2,048 | `9ea98f39` |
| 33497-01.j1 | 2,048 | `0f34962b` |
| 33498-01.c2 | 2,048 | `413b616e` |
| 33499-01.k1 | 2,048 | `e4566326` |
| 33500-01.e2 | 2,048 | `50bb1eb6` |
| 33501-01.m2 | 2,048 | `a66a6ff2` |
| 33502-01.j2 | 2,048 | `2177b041` |
| 33503-01.k2 | 2,048 | `db6ccbf6` |
| 33524-01.h8 | 512 | `bd0e3bb3` |
| 33525-01.f8 | 512 | `7b2bac96` |
| 33526-01.f5 | 256 | `feee59ad` |
| 33527-01.e5 | 256 | `d482bdf2` |

## Notes

- Mini Golf (Atari, prototype): in the MAME zip but not used by the core: `33756-01.m7`.
