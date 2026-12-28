# ROMs needed for Gun Dealer

- **ROM set version:** MAME 0.289. Another version works too if the CRCs are the same, because MiSTer finds each file by its CRC.
- **Folder on the SD card:** `games/mame`
- **BIOS:** none needed
- **ROMs are not included and can't be requested here.**

## Which zip files

The last three columns say which zips you need, depending on the kind of ROM set you have.

| Game file (`.mra`) | MAME set | The game file looks in | Merged set | Split set | Non-merged set |
| --- | --- | --- | --- | --- | --- |
| Gun Dealer (Japan) | `gundealrt` | `gundealrt.zip`, `gundealr.zip` | `gundealr.zip` | `gundealrt.zip` and `gundealr.zip` | `gundealrt.zip` |
| Gun Dealer (Yam Yam hardware, set 1) | `gundealrbl` | `gundealrbl.zip`, `gundealr.zip` | `gundealr.zip` | `gundealrbl.zip` and `gundealr.zip` | `gundealrbl.zip` |
| Gun Dealer (Yam Yam hardware, set 2) | `gundealrbl2` | `gundealrbl2.zip`, `gundealr.zip` | `gundealr.zip` | `gundealrbl2.zip` and `gundealr.zip` | `gundealrbl2.zip` |
| Gun Dealer (alt card set) | `gundealra` | `gundealra.zip`, `gundealr.zip` | `gundealr.zip` | `gundealra.zip` | `gundealra.zip` |
| Gun Dealer | `gundealr` | `gundealr.zip` | `gundealr.zip` | `gundealr.zip` | `gundealr.zip` |

*Merged*: the versions of a game share one zip, named after the main version. *Split*: each version has its own zip with only the files that differ, so the main version's zip is needed as well. *Non-merged*: each zip is complete.

## Files for Gun Dealer (Japan) (`gundealrt`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| 1.3j | 65,536 | `1d951292` | `gundealrt.zip` |
| 3.6p | 65,536 | `01f99de2` | `gundealr.zip` |
| 2.6b | 131,072 | `508ed0d0` | `gundealrt.zip` |

## Files for Gun Dealer (Yam! Yam!? hardware, set 1) (`gundealrbl`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| 29.2.am27c512.f10 | 65,536 | `7981751e` | `gundealrbl.zip` |
| 30.3.am27c512.d16 | 65,536 | `01f99de2` | `gundealr.zip` |
| 22.1.d27c010.a16 | 131,072 | `7874ec41` | `gundealr.zip` |

## Files for Gun Dealer (Yam! Yam!? hardware, set 2) (`gundealrbl2`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| gd2.512 | 65,536 | `91be1d98` | `gundealrbl2.zip` |
| gd3.512 | 65,536 | `01f99de2` | `gundealr.zip` |
| gd1.010 | 131,072 | `7cbb2b1e` | `gundealrbl2.zip` |

## Files for Gun Dealer (alt card set) (`gundealra`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| gundeala.1.3j | 65,536 | `d87e24f1` |
| gundeala.3.6p | 65,536 | `836cf1a3` |
| gundeala.2.6b | 131,072 | `4b5fb53c` |

## Files for Gun Dealer (`gundealr`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 1.3j | 65,536 | `5797e830` |
| 3.6p | 65,536 | `01f99de2` |
| 2.6b | 131,072 | `7874ec41` |

## Notes

- Gun Dealer (Japan); Gun Dealer (alt card set); Gun Dealer: never dumped: `82s129.7i`, `82s135.7l`.
- Gun Dealer (Yam! Yam!? hardware, set 1): never dumped: `ep320pc.jed`.
- Gun Dealer (Yam! Yam!? hardware, set 1): in the MAME zip but not used by the core: `4.82s129.7e`.
