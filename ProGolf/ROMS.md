# ROMs needed for 18 Holes Pro Golf

- **ROM set version:** MAME 0.289. Another version works too if the CRCs are the same, because MiSTer finds each file by its CRC.
- **Folder on the SD card:** `games/mame`
- **BIOS:** none needed
- **ROMs are not included and can't be requested here.**

## Which zip files

The last three columns say which zips you need, depending on the kind of ROM set you have.

| Game file (`.mra`) | MAME set | The game file looks in | Merged set | Split set | Non-merged set |
| --- | --- | --- | --- | --- | --- |
| 18 Holes Pro Golf (set 1) | `progolf` | `progolf.zip` | `progolf.zip` | `progolf.zip` | `progolf.zip` |
| 18 Holes Pro Golf (set 2) | `progolfa` | `progolfa.zip`, `progolf.zip` | `progolf.zip` | `progolfa.zip` and `progolf.zip` | `progolfa.zip` |

*Merged*: the versions of a game share one zip, named after the main version. *Split*: each version has its own zip with only the files that differ, so the main version's zip is needed as well. *Non-merged*: each zip is complete.

## Files for 18 Holes Pro Golf (set 1) (`progolf`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| g4-m.2a | 4,096 | `8f06ebc0` |
| g3-m.4a | 4,096 | `8101b231` |
| g2-m.6a | 4,096 | `a4a0d8dc` |
| g1-m.8a | 4,096 | `749032eb` |
| g0-m.9a | 4,096 | `8f8b1e8e` |
| g6-m.1b | 4,096 | `0c6fadf5` |
| g7-m.7a | 4,096 | `16b42975` |
| g8-m.9a | 4,096 | `cf3f35da` |
| g9-m.10a | 4,096 | `7712e248` |
| gcm.a14 | 32 | `8259e7db` |
| gbm.k4 | 32 | `1ea3319f` |
| gam.k11 | 32 | `b9665de3` |

## Files for 18 Holes Pro Golf (set 2) (`progolfa`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| g4-m.a3 | 4,096 | `015a08d9` | `progolfa.zip` |
| g3-m.a4 | 4,096 | `c1339da5` | `progolfa.zip` |
| g2-m.a6 | 4,096 | `fafec36e` | `progolfa.zip` |
| g1-m.a8 | 4,096 | `749032eb` | `progolf.zip` |
| g0-m.a9 | 4,096 | `a03c533f` | `progolfa.zip` |
| g6-m.b1 | 4,096 | `0c6fadf5` | `progolf.zip` |
| g7-m.a8 | 4,096 | `16b42975` | `progolf.zip` |
| g8-m.a9 | 4,096 | `cf3f35da` | `progolf.zip` |
| g9-m.a10 | 4,096 | `7712e248` | `progolf.zip` |
| gcm.a14 | 32 | `8259e7db` | `progolf.zip` |
| gbm.k4 | 32 | `1ea3319f` | `progolf.zip` |
| gam.k11 | 32 | `b9665de3` | `progolf.zip` |
