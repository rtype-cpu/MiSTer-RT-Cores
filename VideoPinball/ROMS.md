# ROMs needed for Video Pinball / Solar War

- **ROM set version:** MAME 0.289. Another version works too if the CRCs are the same, because MiSTer finds each file by its CRC.
- **Folder on the SD card:** `games/mame`
- **BIOS:** none needed
- **ROMs are not included and can't be requested here.**

## Which zip files

The last three columns say which zips you need, depending on the kind of ROM set you have.

| Game file (`.mra`) | MAME set | The game file looks in | Merged set | Split set | Non-merged set |
| --- | --- | --- | --- | --- | --- |
| Solar War | `solarwar` | `solarwar.zip` | `solarwar.zip` | `solarwar.zip` | `solarwar.zip` |
| Video Pinball (4 ROMs version) | `videopina` | `videopina.zip`, `videopin.zip` | `videopin.zip` | `videopina.zip` and `videopin.zip` | `videopina.zip` |
| Video Pinball | `videopin` | `videopin.zip` | `videopin.zip` | `videopin.zip` | `videopin.zip` |

*Merged*: the versions of a game share one zip, named after the main version. *Split*: each version has its own zip with only the files that differ, so the main version's zip is needed as well. *Non-merged*: each zip is complete.

## Files for Solar War (`solarwar`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 36159-01.e0 | 1,024 | `0db9f0fc` |
| 36154-01.k0 | 1,024 | `64629efc` |
| 36160-01.d0 | 1,024 | `63a25dee` |
| 36155-01.j0 | 1,024 | `5fa64f47` |
| 36167-01.h1 | 1,024 | `5a85bca8` |
| 36166-01.h1 | 1,024 | `6ce095a6` |
| 36161-01.c0 | 1,024 | `a9e2e08f` |
| 36157-01.h0 | 1,024 | `30b6eb18` |
| 36169-01.e1 | 1,024 | `f702127c` |
| 36164-01.k1 | 1,024 | `3dcded96` |
| 36163-02.a0 | 1,024 | `3e176619` |
| 36156-02.h0 | 1,024 | `e51363fb` |
| 36168-01.f1 | 1,024 | `5ccbcf7e` |
| 36165-01.j1 | 1,024 | `e2ee4f7d` |
| 36162-02.b0 | 1,024 | `cec1baaa` |
| 36158-02.f0 | 1,024 | `2606b87e` |
| 34259-01.d5 | 512 | `6cd98c06` |
| 34258-01.c5 | 512 | `91a5f117` |
| 34257-01.m1 | 32 | `50245866` |

## Files for Video Pinball (4 ROMs version) (`videopina`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| 034253-01.m0 | 2,048 | `981b5986` | `videopina.zip` |
| 034254-01.h2 | 2,048 | `c3eebf23` | `videopina.zip` |
| 034255-01.j2 | 2,048 | `5565ae42` | `videopina.zip` |
| 034256-01.k2 | 2,048 | `9f24428c` | `videopina.zip` |
| 34259-01.d5 | 512 | `6cd98c06` | `videopin.zip` |
| 34258-01.c5 | 512 | `91a5f117` | `videopin.zip` |
| 34257-01.m1 | 32 | `50245866` | `videopin.zip` |

## Files for Video Pinball (16 PROMs version) (`videopin`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 34242-01.e0 | 1,024 | `c6a83795` |
| 34237-01.k0 | 1,024 | `9b5ef087` |
| 34243-01.d0 | 1,024 | `dc87d023` |
| 34238-01.j0 | 1,024 | `280d9e67` |
| 34250-01.h1 | 1,024 | `26fdd5a3` |
| 34249-01.h1 | 1,024 | `923b3609` |
| 34244-01.c0 | 1,024 | `4c12a4b1` |
| 34240-01.h0 | 1,024 | `d487eff5` |
| 34252-01.e1 | 1,024 | `4858d87a` |
| 34247-01.k1 | 1,024 | `d3083368` |
| 34246-01.a0 | 1,024 | `39ff2d49` |
| 34239-01.h0 | 1,024 | `692de455` |
| 34251-01.f1 | 1,024 | `5d416efc` |
| 34248-01.j1 | 1,024 | `9f120e95` |
| 34245-01.b0 | 1,024 | `da02c194` |
| 34241-01.f0 | 1,024 | `5bfb83da` |
| 34259-01.d5 | 512 | `6cd98c06` |
| 34258-01.c5 | 512 | `91a5f117` |
| 34257-01.m1 | 32 | `50245866` |

## Notes

- Solar War; Video Pinball (4 ROMs version); Video Pinball (16 PROMs version): in the MAME zip but not used by the core: `9402-01.h4`.
