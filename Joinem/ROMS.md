# ROMs needed for Joinem / Uncle Poo / Super Triv / Lover Boy

- **ROM set version:** MAME 0.289. Another version works too if the CRCs are the same, because MiSTer finds each file by its CRC.
- **Folder on the SD card:** `games/mame`
- **BIOS:** none needed
- **ROMs are not included and can't be requested here.**

## Which zip files

The last three columns say which zips you need, depending on the kind of ROM set you have.

| Game file (`.mra`) | MAME set | The game file looks in | Merged set | Split set | Non-merged set |
| --- | --- | --- | --- | --- | --- |
| Joinem | `joinem` | `joinem.zip` | `joinem.zip` | `joinem.zip` | `joinem.zip` |
| Lover Boy | `loverboy` | `loverboy.zip` | `loverboy.zip` | `loverboy.zip` | `loverboy.zip` |
| Super Triv (English Questions) | `striv` | `striv.zip` | `striv.zip` | `striv.zip` | `striv.zip` |
| Super Triv (French Questions) | `strivf` | `strivf.zip`, `striv.zip` | `striv.zip` | `strivf.zip` and `striv.zip` | `strivf.zip` |
| Uncle Poo | `unclepoo` | `unclepoo.zip` | `unclepoo.zip` | `unclepoo.zip` | `unclepoo.zip` |

*Merged*: the versions of a game share one zip, named after the main version. *Split*: each version has its own zip with only the files that differ, so the main version's zip is needed as well. *Non-merged*: each zip is complete.

## Files for Joinem (`joinem`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| join1.r0 | 8,192 | `b5b2e2cc` |
| join2.r2 | 8,192 | `bcf140e6` |
| join3.r4 | 8,192 | `fe04e4d4` |
| join7.s0 | 4,096 | `bb8a7814` |
| join4.p3 | 4,096 | `4964c82c` |
| join5.p2 | 4,096 | `ae78fa89` |
| join6.p1 | 4,096 | `2b533261` |
| l82s129.11n | 256 | `7b724211` |
| h82s129.12n | 256 | `2e81c5ff` |

## Files for Lover Boy (`loverboy`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| lover.r0 | 8,192 | `ffec4e41` |
| lover.r2 | 8,192 | `04052262` |
| lover.r4 | 8,192 | `ce5f3b49` |
| lover.r6 | 4,096 | `839d79b7` |
| lover.s0 | 4,096 | `ec38111c` |
| lover.p3 | 8,192 | `1a519c8f` |
| lover.p2 | 8,192 | `e465372f` |
| lover.p1 | 8,192 | `cda0d87e` |
| color.n11 | 512 | `cf4a16ae` |
| color.n12 | 512 | `4b11ac21` |

## Files for Super Triv (English questions) (`striv`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| s.triv_p1.2f | 4,096 | `dcf5da6e` |
| s.triv_p2.3f | 4,096 | `921610ba` |
| pr3.5f (bad dump) | 4,096 | `c36f0e21` |
| s.triv_cp4.6f | 4,096 | `0dc98a97` |
| s.triv_c3.7e | 4,096 | `2f4b0570` |
| s.triv_c2.6e | 4,096 | `e21bd3ab` |
| s.triv_c1.5e | 4,096 | `2c2c7282` |
| s.triv_sound.5a | 4,096 | `b7ddf84f` |
| s.triv.5a | 4,096 | `8f982a9c` |
| s.triv.4a | 4,096 | `8f982a9c` |
| s.triv.2a | 4,096 | `7ad4358e` |
| s.triv.1a | 4,096 | `8f60229b` |
| s.triv_ts0.u6 | 32,768 | `796849da` |
| s.triv_ts1.u7 | 32,768 | `059d4900` |
| s.triv_ts2.u8 | 32,768 | `184159aa` |
| s.triv_ta0.u9 | 32,768 | `c4eb7f2e` |
| s.triv_ta1.u10 | 32,768 | `3d9a136f` |
| s.triv_ta2.u11 | 32,768 | `8fa557b2` |
| s.triv_te0.u12 | 32,768 | `3f5d1c4b` |
| s.triv_te1.u13 | 32,768 | `6ae2bf3a` |
| s.triv_tg0.u14 | 32,768 | `8fc9c76d` |
| s.triv_tg1.u15 | 32,768 | `981a2a43` |

## Files for Super Triv (French questions) (`strivf`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| pr1.f2 | 4,096 | `dcf5da6e` | `striv.zip` |
| pr2.4f | 4,096 | `921610ba` | `striv.zip` |
| pr3.5f | 4,096 | `c36f0e21` | `striv.zip` |
| pr4.6f | 4,096 | `0dc98a97` | `striv.zip` |
| bc3.7e | 4,096 | `83f03885` | `strivf.zip` |
| bc2.6e | 4,096 | `75f18361` | `strivf.zip` |
| bc1.5e | 4,096 | `0d150385` | `strivf.zip` |
| snd.5a | 4,096 | `b7ddf84f` | `striv.zip` |
| chr3.5a | 4,096 | `8f982a9c` | `striv.zip` |
| chr2.4a | 4,096 | `8f982a9c` | `striv.zip` |
| chr1.2a | 4,096 | `7ad4358e` | `striv.zip` |
| chr0.1a | 4,096 | `8f60229b` | `striv.zip` |
| rom.u6 | 32,768 | `a32d7a28` | `strivf.zip` |
| rom.u7 | 32,768 | `bc44ae18` | `strivf.zip` |
| tbfd2.u8 | 32,768 | `9572984a` | `strivf.zip` |
| tbfd3.u9 | 32,768 | `d904a2f1` | `strivf.zip` |
| tbfl0.u10 | 32,768 | `680264a2` | `strivf.zip` |
| tbfl1.u11 | 32,768 | `33e99d00` | `strivf.zip` |
| tbfl2.u12 | 32,768 | `2e7a941f` | `strivf.zip` |
| tbft0.u13 | 32,768 | `7d2e5e89` | `strivf.zip` |
| tbft1.u14 | 32,768 | `d36246cf` | `strivf.zip` |
| tbfd1.u15 | 32,768 | `745db398` | `strivf.zip` |

## Files for Uncle Poo (`unclepoo`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 01.f17 | 8,192 | `92fb238c` |
| 02.f14 | 8,192 | `b99214ef` |
| 03.f11 | 8,192 | `a136af97` |
| 04.f09 | 8,192 | `c4bcd414` |
| 08.c15 | 4,096 | `fd84106b` |
| 07.h04 | 8,192 | `e2f73e99` |
| 06.j04 | 8,192 | `94b5f676` |
| 05.k04 | 8,192 | `64026934` |
| diatec_l.bin | 256 | `b04d466a` |
| diatec_h.bin | 256 | `938601b1` |

## Notes

- Super Triv (English questions): marked in MAME as a bad dump: `pr3.5f`.
- Super Triv (French questions): in the MAME zip but not used by the core: `tbfd0.u21`.
- Lover Boy: the game file changes 2 bytes after loading for its unknown protection, as MAME does.
