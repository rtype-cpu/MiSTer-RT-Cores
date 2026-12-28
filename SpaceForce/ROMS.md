# ROMs needed for Space Force / Meteoroids

- **ROM set version:** MAME 0.289. Another version works too if the CRCs are the same, because MiSTer finds each file by its CRC.
- **Folder on the SD card:** `games/mame`
- **BIOS:** none needed
- **ROMs are not included and can't be requested here.**

## Which zip files

The last three columns say which zips you need, depending on the kind of ROM set you have.

| Game file (`.mra`) | MAME set | The game file looks in | Merged set | Split set | Non-merged set |
| --- | --- | --- | --- | --- | --- |
| Meteoroids | `meteor` | `meteor.zip`, `spcforce.zip` | `spcforce.zip` | `meteor.zip` | `meteor.zip` |
| Meteors | `meteors` | `meteors.zip`, `spcforce.zip` | `spcforce.zip` | `meteors.zip` and `spcforce.zip` | `meteors.zip` |
| Space Force (set 2) | `spcforc2` | `spcforc2.zip`, `spcforce.zip` | `spcforce.zip` | `spcforc2.zip` and `spcforce.zip` | `spcforc2.zip` |
| Space Force | `spcforce` | `spcforce.zip` | `spcforce.zip` | `spcforce.zip` | `spcforce.zip` |

*Merged*: the versions of a game share one zip, named after the main version. *Split*: each version has its own zip with only the files that differ, so the main version's zip is needed as well. *Non-merged*: each zip is complete.

## Files for Meteoroids (`meteor`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| vm1 | 2,048 | `894fe9b1` |
| vm2 | 2,048 | `28685a68` |
| vm3 | 2,048 | `c88fb12a` |
| vm4 | 2,048 | `c5b073b9` |
| vm6 | 2,048 | `9969ec43` |
| vm7 | 2,048 | `39f43ac2` |
| vm8 | 2,048 | `a0508de3` |
| vm5 | 2,048 | `b14ccd57` |
| rm1v | 2,048 | `d621fe96` |
| rm2v | 2,048 | `b3981251` |
| gm1v | 2,048 | `d44617e8` |
| gm2v | 2,048 | `0997d945` |
| bm1v | 2,048 | `cc97c890` |
| bm2v | 2,048 | `2858cf5c` |

## Files for Meteors (`meteors`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| 1hz1_2.1ab | 2,048 | `86de2a63` | `meteors.zip` |
| 2hz1_2.1cd | 2,048 | `7ef2c421` | `meteors.zip` |
| 3hz1_2.2ab | 2,048 | `6d631f33` | `meteors.zip` |
| 4hz1_2.2cd | 2,048 | `48cb5acc` | `meteors.zip` |
| 6hz1_2.3cd | 2,048 | `39541265` | `meteors.zip` |
| 7hz1_2.4ab | 2,048 | `e718e807` | `meteors.zip` |
| mbv21_2.4cd | 2,048 | `f805c3cd` | `spcforce.zip` |
| vms.10l | 2,048 | `b14ccd57` | `meteors.zip` |
| rm1h1_2.6st | 2,048 | `409fef31` | `meteors.zip` |
| rm2h1_2.7st | 2,048 | `b3981251` | `meteors.zip` |
| gm1h1_2.6pr | 2,048 | `0b85c282` | `meteors.zip` |
| gm2h1_2.7pr | 2,048 | `0997d945` | `meteors.zip` |
| bm1h1_2.6nm | 2,048 | `f9501c8e` | `meteors.zip` |
| bm2h1_2.7nm | 2,048 | `2858cf5c` | `meteors.zip` |

## Files for Space Force (set 2) (`spcforc2`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| spacefor.1a | 2,048 | `ef6fdccb` | `spcforc2.zip` |
| spacefor.1c | 2,048 | `44bd1cdd` | `spcforc2.zip` |
| spacefor.2a | 2,048 | `fcbc7df7` | `spcforc2.zip` |
| vm4 | 2,048 | `c5b073b9` | `spcforc2.zip` |
| spacefor.3c | 2,048 | `9fd52301` | `spcforc2.zip` |
| spacefor.4a | 2,048 | `89aefc0a` | `spcforc2.zip` |
| m8v4f.4c | 2,048 | `f805c3cd` | `spcforce.zip` |
| vm5.k10 | 2,048 | `8820913c` | `spcforce.zip` |
| spacefor.6s | 2,048 | `848ae522` | `spcforc2.zip` |
| rm2v1.7s | 2,048 | `fbbfa05a` | `spcforce.zip` |
| spacefor.6p | 2,048 | `95446911` | `spcforc2.zip` |
| gm2v1.7p | 2,048 | `0cd89ce2` | `spcforce.zip` |
| bm1v2.6m | 2,048 | `130869ce` | `spcforce.zip` |
| bm2v1.7m | 2,048 | `472f0a9b` | `spcforce.zip` |

## Files for Space Force (set 1) (`spcforce`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| m1v4f.1a | 2,048 | `7da0d1ed` |
| m2v4f.1c | 2,048 | `25605bff` |
| m3v5f.2a | 2,048 | `6f879366` |
| m4v5f.2c | 2,048 | `7fbfabfa` |
| m6v4f.3c | 2,048 | `12128e9e` |
| m7v4f.4a | 2,048 | `978ad452` |
| m8v4f.4c | 2,048 | `f805c3cd` |
| vm5.k10 | 2,048 | `8820913c` |
| rm1v2.6s | 2,048 | `8e3490d7` |
| rm2v1.7s | 2,048 | `fbbfa05a` |
| gm1v2.6p | 2,048 | `4f574920` |
| gm2v1.7p | 2,048 | `0cd89ce2` |
| bm1v2.6m | 2,048 | `130869ce` |
| bm2v1.7m | 2,048 | `472f0a9b` |
