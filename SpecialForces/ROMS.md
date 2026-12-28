# ROMs needed for Special Forces 1 and 2

- **ROM set version:** MAME 0.289. Another version works too if the CRCs are the same, because MiSTer finds each file by its CRC.
- **Folder on the SD card:** `games/mame`
- **BIOS:** none needed
- **ROMs are not included and can't be requested here.**

## Which zip files

The last three columns say which zips you need, depending on the kind of ROM set you have.

| Game file (`.mra`) | MAME set | The game file looks in | Merged set | Split set | Non-merged set |
| --- | --- | --- | --- | --- | --- |
| Special Forces - Kung Fu Commando | `spclforc` | `spclforc.zip` | `spclforc.zip` | `spclforc.zip` | `spclforc.zip` |
| Special Forces II | `spcfrcii` | `spcfrcii.zip` | `spcfrcii.zip` | `spcfrcii.zip` | `spcfrcii.zip` |

*Merged*: the versions of a game share one zip, named after the main version. *Split*: each version has its own zip with only the files that differ, so the main version's zip is needed as well. *Non-merged*: each zip is complete.

## Files for Special Forces - Kung Fu Commando (`spclforc`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 27128.8f | 16,384 | `1e9b8d26` |
| 2716.3n | 2,048 | `68c28bcb` |
| 2716.3p | 2,048 | `dfb18c81` |
| 2732.7c | 4,096 | `c1ea2b17` |
| 2732.7d | 4,096 | `fe5501f0` |
| 2732.7e | 4,096 | `f6a113bd` |
| 2732.7f | 4,096 | `42857a7a` |
| 82s126.2e | 256 | `b3751a25` |
| 82s126.2f | 256 | `1026d438` |
| 82s126.2n | 256 | `9735998d` |

## Files for Special Forces II (`spcfrcii`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| spfc2.8f | 16,384 | `87f9bb6c` |
| spfc2.3n | 2,048 | `7aba051a` |
| spfc2.3p | 2,048 | `efeed826` |
| spfc2.7c | 4,096 | `c1ea2b17` |
| spfc2.7d | 4,096 | `fe5501f0` |
| spfc2.7e | 4,096 | `f6a113bd` |
| spfc2.7f | 4,096 | `42857a7a` |
| spfc2.2e | 256 | `b3751a25` |
| spfc2.2f | 256 | `1026d438` |
| spfc2.2n | 256 | `9735998d` |

## Notes

- Special Forces - Kung Fu Commando; Special Forces II: never dumped: `pls153h.bin`.
- Special Forces - Kung Fu Commando; Special Forces II: in the MAME zip but not used by the core: `82s147.prm`.
