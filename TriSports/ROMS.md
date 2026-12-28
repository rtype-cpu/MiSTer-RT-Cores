# ROMs needed for Tri-Sports

- **ROM set version:** MAME 0.289. Another version works too if the CRCs are the same, because MiSTer finds each file by its CRC.
- **Folder on the SD card:** `games/mame`
- **BIOS:** none needed
- **ROMs are not included and can't be requested here.**

## Which zip files

The last three columns say which zips you need, depending on the kind of ROM set you have.

| Game file (`.mra`) | MAME set | The game file looks in | Merged set | Split set | Non-merged set |
| --- | --- | --- | --- | --- | --- |
| Tri-Sports | `trisport` | `trisport.zip` | `trisport.zip` | `trisport.zip` | `trisport.zip` |

*Merged*: the versions of a game share one zip, named after the main version. *Split*: each version has its own zip with only the files that differ, so the main version's zip is needed as well. *Non-merged*: each zip is complete.

## Files for Tri-Sports (`trisport`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| tri_sports_a5_la3.a5 | 65,536 | `fe1e9e37` |
| tri_sports_b5_la3.b5 | 65,536 | `f352ec81` |
| tri_sports_a6_la3.a6 | 65,536 | `9c6a1398` |
| tri_sports_b6_la3.b6 | 65,536 | `597b564c` |
| tri_sports_u4_sl1.u4 | 65,536 | `0ed8c904` |
| tri_sports_u19_sl1.u19 | 65,536 | `b57d7d7e` |
| tri_sports_u20_sl1.u20 | 32,768 | `3ae15c08` |
| tri_sports_e2_la2.e2 | 65,536 | `f61149a0` |
| tri_sports_e1_la2.e1 | 65,536 | `cf753497` |
| tri_sports_h15_la2.h15 | 131,072 | `18a44d43` |
| tri_sports_h17_la2.h17 | 131,072 | `874cd237` |
| tri_sports_h18_la2.h18 | 131,072 | `f7637a18` |
| tri_sports_h14_la2.h14 | 131,072 | `403f9401` |

## Notes

- Tri-Sports: never dumped: `pal16l8.d6`, `pal16l8.f8`, `pal16r4.e10`, `pal16r4a.c11`, `pal16r6a.e11`, `pal20l8.d4`, `pal20l8.g5`, `pal20x10.e9`, `pal20x10.f7`, `pls153a.e19`.
- Tri-Sports: in the MAME zip but not used by the core: `pls153a.f14`, `pls153a.f15`.
