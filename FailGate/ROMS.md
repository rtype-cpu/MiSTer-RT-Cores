# ROMs needed for Fail Gate

- **ROM set version:** MAME 0.289. Another version works too if the CRCs are the same, because MiSTer finds each file by its CRC.
- **Folder on the SD card:** `games/mame`
- **BIOS:** none needed
- **ROMs are not included and can't be requested here.**

## Which zip files

The last three columns say which zips you need, depending on the kind of ROM set you have.

| Game file (`.mra`) | MAME set | The game file looks in | Merged set | Split set | Non-merged set |
| --- | --- | --- | --- | --- | --- |
| Fail Gate | `failgate` | `failgate.zip` | `failgate.zip` | `failgate.zip` | `failgate.zip` |

*Merged*: the versions of a game share one zip, named after the main version. *Split*: each version has its own zip with only the files that differ, so the main version's zip is needed as well. *Non-merged*: each zip is complete.

## Files for Fail Gate (`failgate`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| fail.k19 | 32,768 | `b8ed4b0d` |
| fail.k20 | 65,536 | `893132a0` |
| fail.f6 | 8,192 | `9cb6e402` |
| fail.f7 | 32,768 | `9d74085e` |
| fail.f11 | 8,192 | `845047d0` |
| fail.d16 | 256 | `c784cc55` |
| back1.fail.1c | 262,144 | `de6bb59b` |
| back1.fail.1b | 262,144 | `0421b0f7` |
| back1.fail.2b | 256 | `36eead99` |
| back0.fail.1c | 65,536 | `71aae804` |
| back0.fail.1b | 262,144 | `a80066d6` |
| back0.fail.2b | 256 | `dbb1709f` |
| obj.fail.1a | 131,072 | `b32f1357` |
| obj.fail.2a | 256 | `5d11f0de` |
