# ROMs needed for The Deep / Run Deep

- **ROM set version:** MAME 0.289. Another version works too if the CRCs are the same, because MiSTer finds each file by its CRC.
- **Folder on the SD card:** `games/mame`
- **BIOS:** none needed
- **ROMs are not included and can't be requested here.**

## Which zip files

The last three columns say which zips you need, depending on the kind of ROM set you have.

| Game file (`.mra`) | MAME set | The game file looks in | Merged set | Split set | Non-merged set |
| --- | --- | --- | --- | --- | --- |
| Run Deep | `rundeep` | `rundeep.zip`, `thedeep.zip` | `thedeep.zip` | `rundeep.zip` and `thedeep.zip` | `rundeep.zip` |
| The Deep (Japan) | `thedeep` | `thedeep.zip` | `thedeep.zip` | `thedeep.zip` | `thedeep.zip` |

*Merged*: the versions of a game share one zip, named after the main version. *Split*: each version has its own zip with only the files that differ, so the main version's zip is needed as well. *Non-merged*: each zip is complete.

## Files for Run Deep (`rundeep`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| 3 | 32,768 | `c9c9e194` | `rundeep.zip` |
| 9 | 65,536 | `931f4e67` | `rundeep.zip` |
| dp-12.rom | 32,768 | `c4e848c4` | `thedeep.zip` |
| dp-14 | 4,096 | `0b886dad` | `thedeep.zip` |
| dp-08.rom | 65,536 | `c5624f6b` | `thedeep.zip` |
| dp-07.rom | 65,536 | `c76768c1` | `thedeep.zip` |
| dp-06.rom | 65,536 | `98adea78` | `thedeep.zip` |
| dp-05.rom | 65,536 | `76ea7dd1` | `thedeep.zip` |
| dp-03.rom | 65,536 | `6bf5d819` | `thedeep.zip` |
| dp-01.rom | 65,536 | `e56be2fe` | `thedeep.zip` |
| dp-04.rom | 65,536 | `4db02c3c` | `thedeep.zip` |
| dp-02.rom | 65,536 | `1add423b` | `thedeep.zip` |
| 11 | 16,384 | `5d29e4b9` | `rundeep.zip` |
| fi-2 | 512 | `f305c8d5` | `thedeep.zip` |
| fi-3 | 512 | `f61a9686` | `thedeep.zip` |

## Files for The Deep (Japan) (`thedeep`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| dp-10.rom | 32,768 | `7480b7a5` |
| dp-09.rom | 65,536 | `c630aece` |
| dp-12.rom | 32,768 | `c4e848c4` |
| dp-14 | 4,096 | `0b886dad` |
| dp-08.rom | 65,536 | `c5624f6b` |
| dp-07.rom | 65,536 | `c76768c1` |
| dp-06.rom | 65,536 | `98adea78` |
| dp-05.rom | 65,536 | `76ea7dd1` |
| dp-03.rom | 65,536 | `6bf5d819` |
| dp-01.rom | 65,536 | `e56be2fe` |
| dp-04.rom | 65,536 | `4db02c3c` |
| dp-02.rom | 65,536 | `1add423b` |
| dp-11.rom | 16,384 | `196e23d1` |
| fi-2 | 512 | `f305c8d5` |
| fi-3 | 512 | `f61a9686` |

## Notes

- Run Deep; The Deep (Japan): in the MAME zip but not used by the core: `fi-1`.
