# ROMs needed for A Day In Space / War Mission

- **ROM set version:** MAME 0.289. Another version works too if the CRCs are the same, because MiSTer finds each file by its CRC.
- **Folder on the SD card:** `games/mame`
- **BIOS and chip files:** `cedmag.zip` with `magnet-master-vid-e03.bin` (8,192 bytes, CRC `86c4a4f0`)
- **ROMs are not included and can't be requested here.**

## Which zip files

The last three columns say which zips you need, depending on the kind of ROM set you have.

| Game file (`.mra`) | MAME set | The game file looks in | Merged set | Split set | Non-merged set |
| --- | --- | --- | --- | --- | --- |
| A Day In Space | `mag_day` | `mag_day.zip`, `cedmag.zip` | `mag_day.zip` and `cedmag.zip` | `mag_day.zip` and `cedmag.zip` | `mag_day.zip` and `cedmag.zip` |
| War Mission (WM 09-04-87) | `mag_wara` | `mag_wara.zip`, `mag_war.zip`, `cedmag.zip` | `mag_war.zip` and `cedmag.zip` | `mag_wara.zip` and `cedmag.zip` | `mag_wara.zip` and `cedmag.zip` |
| War Mission | `mag_war` | `mag_war.zip`, `cedmag.zip` | `mag_war.zip` and `cedmag.zip` | `mag_war.zip` and `cedmag.zip` | `mag_war.zip` and `cedmag.zip` |

*Merged*: the versions of a game share one zip, named after the main version. *Split*: each version has its own zip with only the files that differ, so the main version's zip is needed as well. *Non-merged*: each zip is complete.

## Files for A Day In Space (31/03/87) (`mag_day`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| magnet-master-vid-e03.bin | 8,192 | `86c4a4f0` |
| adayinspace 31_3_87.img | 983,040 | `bc65302d` |

## Files for War Mission (WM 09/04/87) (`mag_wara`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| magnet-master-vid-e03.bin | 8,192 | `86c4a4f0` |
| war mission wm 9_4_87.img | 983,040 | `6296ea6f` |

## Files for War Mission (WM 04/06/87) (`mag_war`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| magnet-master-vid-e03.bin | 8,192 | `86c4a4f0` |
| war mission wm 4_6_87.img | 983,040 | `7c813520` |
