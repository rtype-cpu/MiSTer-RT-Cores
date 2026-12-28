# ROMs needed for Super Free Kick

- **ROM set version:** MAME 0.289. Another version works too if the CRCs are the same, because MiSTer finds each file by its CRC.
- **Folder on the SD card:** `games/mame`
- **BIOS:** none needed
- **ROMs are not included and can't be requested here.**

## Which zip files

The last three columns say which zips you need, depending on the kind of ROM set you have.

| Game file (`.mra`) | MAME set | The game file looks in | Merged set | Split set | Non-merged set |
| --- | --- | --- | --- | --- | --- |
| Hec's Spinkick | `spinkick` | `spinkick.zip`, `sfkick.zip` | `sfkick.zip` | `spinkick.zip` and `sfkick.zip` | `spinkick.zip` |
| Super Free Kick (set 2) | `sfkicka` | `sfkicka.zip`, `sfkick.zip` | `sfkick.zip` | `sfkicka.zip` and `sfkick.zip` | `sfkicka.zip` |
| Super Free Kick | `sfkick` | `sfkick.zip` | `sfkick.zip` | `sfkick.zip` | `sfkick.zip` |

*Merged*: the versions of a game share one zip, named after the main version. *Split*: each version has its own zip with only the files that differ, so the main version's zip is needed as well. *Non-merged*: each zip is complete.

## Files for Hec's Spinkick (`spinkick`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| spinkick.r2 | 32,768 | `1dcaec5e` | `sfkick.zip` |
| spinkick.r3 | 32,768 | `e86a194a` | `spinkick.zip` |
| spinkick.r4 | 32,768 | `ee1b344e` | `sfkick.zip` |
| spinkick.r5 | 32,768 | `8e8bd9cf` | `sfkick.zip` |
| spinkick.r6 | 32,768 | `7a91ac4b` | `sfkick.zip` |
| spinkick.r7 | 32,768 | `8cd94c63` | `sfkick.zip` |
| spinkick.r1 | 32,768 | `2f5e3b7a` | `sfkick.zip` |

## Files for Super Free Kick (set 2) (`sfkicka`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| c145.bin | 32,768 | `1dcaec5e` | `sfkick.zip` |
| c146.bin | 32,768 | `57afc4c6` | `sfkicka.zip` |
| c147.bin | 32,768 | `ee1b344e` | `sfkick.zip` |
| c149.bin | 32,768 | `2edbf61f` | `sfkicka.zip` |
| c150.bin | 32,768 | `20412918` | `sfkicka.zip` |
| c151.bin | 32,768 | `8cd94c63` | `sfkick.zip` |
| c130.bin | 32,768 | `2f5e3b7a` | `sfkick.zip` |

## Files for Super Free Kick (set 1) (`sfkick`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| sfkick2.a7 | 32,768 | `1dcaec5e` |
| sfkick3.c7 | 32,768 | `639d3cf2` |
| sfkick4.d7 | 32,768 | `ee1b344e` |
| sfkick5.h7 | 32,768 | `8e8bd9cf` |
| sfkick6.j7 | 32,768 | `7a91ac4b` |
| sfkick7.l7 | 32,768 | `8cd94c63` |
| sfkick1.c5 | 32,768 | `2f5e3b7a` |
