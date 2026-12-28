# ROMs needed for Koi Koi / Koi Koi Part 2

- **ROM set version:** MAME 0.289. Another version works too if the CRCs are the same, because MiSTer finds each file by its CRC.
- **Folder on the SD card:** `games/mame`
- **BIOS:** none needed
- **ROMs are not included and can't be requested here.**

## Which zip files

The last three columns say which zips you need, depending on the kind of ROM set you have.

| Game file (`.mra`) | MAME set | The game file looks in | Merged set | Split set | Non-merged set |
| --- | --- | --- | --- | --- | --- |
| Koi Koi (Japan) | `koikoi` | `koikoi.zip` | `koikoi.zip` | `koikoi.zip` | `koikoi.zip` |
| Koi Koi Part 2 (Japan) | `koikoip2` | `koikoip2.zip`, `koikoi.zip` | `koikoip2.zip` | `koikoip2.zip` | `koikoip2.zip` |

*Merged*: the versions of a game share one zip, named after the main version. *Split*: each version has its own zip with only the files that differ, so the main version's zip is needed as well. *Non-merged*: each zip is complete.

## Files for Koi Koi (`koikoi`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| ic56 | 4,096 | `52cad277` |
| ic55 | 4,096 | `d171dd19` |
| ic54 | 4,096 | `b2b90632` |
| ka.ic33 | 4,096 | `181fb265` |
| kb.ic26 | 4,096 | `6b416ee1` |
| kc.ic18 | 4,096 | `016d9b11` |
| prom.ic23 | 256 | `de68cb19` |

## Files for Koi Koi Part 2 (`koikoip2`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| ic56 | 4,096 | `bdc68f9d` |
| ic55 | 4,096 | `fe09248a` |
| ic54 | 4,096 | `925fc57c` |
| ic33 | 4,096 | `9e4d563b` |
| ic26 | 4,096 | `79cb1e93` |
| ic18 | 4,096 | `c209362d` |
| prom.ic23 | 256 | `f1d169a6` |

## Notes

- Koi Koi; Koi Koi Part 2: never dumped: `prom.x`.
- Koi Koi; Koi Koi Part 2: in the MAME zip but not used by the core: `pal16r8-10_pink.ic9`, `pal16r8-10_green.ic15`, `pal16r8a_yellow.ic8`, `pal16r8a_brown.ic11`, `pal16r8a_red.ic10`.
