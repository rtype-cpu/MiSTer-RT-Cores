# ROMs needed for Quantum

- **ROM set version:** MAME 0.289. Another version works too if the CRCs are the same, because MiSTer finds each file by its CRC.
- **Folder on the SD card:** `games/mame`
- **BIOS:** none needed
- **ROMs are not included and can't be requested here.**

## Which zip files

The last three columns say which zips you need, depending on the kind of ROM set you have.

| Game file (`.mra`) | MAME set | The game file looks in | Merged set | Split set | Non-merged set |
| --- | --- | --- | --- | --- | --- |
| Quantum (prototype) | `quantump` | `quantump.zip`, `quantum.zip` | `quantum.zip` | `quantump.zip` and `quantum.zip` | `quantump.zip` |
| Quantum (rev 1) | `quantum1` | `quantum1.zip`, `quantum.zip` | `quantum.zip` | `quantum1.zip` and `quantum.zip` | `quantum1.zip` |
| Quantum (rev 2) | `quantum` | `quantum.zip` | `quantum.zip` | `quantum.zip` | `quantum.zip` |

*Merged*: the versions of a game share one zip, named after the main version. *Split*: each version has its own zip with only the files that differ, so the main version's zip is needed as well. *Non-merged*: each zip is complete.

## Files for Quantum (prototype) (`quantump`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| quantump.2e | 8,192 | `176d73d3` | `quantump.zip` |
| quantump.3e | 8,192 | `12fc631f` | `quantump.zip` |
| quantump.2f | 8,192 | `b64fab48` | `quantump.zip` |
| quantump.3f | 8,192 | `a52a9433` | `quantump.zip` |
| quantump.2hj | 8,192 | `5b29cba3` | `quantump.zip` |
| quantump.3hj | 8,192 | `c64fc03a` | `quantump.zip` |
| quantump.2k | 8,192 | `854f9c09` | `quantump.zip` |
| quantump.3k | 8,192 | `1aac576c` | `quantump.zip` |
| quantump.2l | 8,192 | `1285b5e7` | `quantump.zip` |
| quantump.3l | 8,192 | `e19de844` | `quantump.zip` |
| 136002-125.6h | 256 | `5903af03` | `quantum.zip` |

## Files for Quantum (rev 1) (`quantum1`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| 136016-101.2e | 8,192 | `5af0bd5b` | `quantum1.zip` |
| 136016-106.3e | 8,192 | `f9724666` | `quantum1.zip` |
| 136016-102.2f | 8,192 | `408d34f4` | `quantum.zip` |
| 136016-107.3f | 8,192 | `63154484` | `quantum.zip` |
| 136016-103.2hj | 8,192 | `948f228b` | `quantum1.zip` |
| 136016-108.3hj | 8,192 | `e4c48e4e` | `quantum1.zip` |
| 136016-104.2k | 8,192 | `bf271e5c` | `quantum.zip` |
| 136016-109.3k | 8,192 | `d2894424` | `quantum.zip` |
| 136016-105.2l | 8,192 | `13ec512c` | `quantum.zip` |
| 136016-110.3l | 8,192 | `acb50363` | `quantum.zip` |
| 136002-125.6h | 256 | `5903af03` | `quantum.zip` |

## Files for Quantum (rev 2) (`quantum`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 136016-201.2e | 8,192 | `7e7be63a` |
| 136016-206.3e | 8,192 | `2d8f5759` |
| 136016-102.2f | 8,192 | `408d34f4` |
| 136016-107.3f | 8,192 | `63154484` |
| 136016-203.2hj | 8,192 | `bdc52fad` |
| 136016-208.3hj | 8,192 | `dab4066b` |
| 136016-104.2k | 8,192 | `bf271e5c` |
| 136016-109.3k | 8,192 | `d2894424` |
| 136016-105.2l | 8,192 | `13ec512c` |
| 136016-110.3l | 8,192 | `acb50363` |
| 136002-125.6h | 256 | `5903af03` |

## Notes

- Quantum (prototype); Quantum (rev 1); Quantum (rev 2): in the MAME zip but not used by the core: `cf2038n.1b`.
