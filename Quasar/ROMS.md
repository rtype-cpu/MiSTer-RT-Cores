# ROMs needed for Quasar

- **ROM set version:** MAME 0.289. Another version works too if the CRCs are the same, because MiSTer finds each file by its CRC.
- **Folder on the SD card:** `games/mame`
- **BIOS:** none needed
- **ROMs are not included and can't be requested here.**

## Which zip files

The last three columns say which zips you need, depending on the kind of ROM set you have.

| Game file (`.mra`) | MAME set | The game file looks in | Merged set | Split set | Non-merged set |
| --- | --- | --- | --- | --- | --- |
| Quasar (set 1) | `quasar` | `quasar.zip` | `quasar.zip` | `quasar.zip` | `quasar.zip` |
| Quasar (set 2) | `quasara` | `quasara.zip`, `quasar.zip` | `quasar.zip` | `quasara.zip` and `quasar.zip` | `quasara.zip` |

*Merged*: the versions of a game share one zip, named after the main version. *Split*: each version has its own zip with only the files that differ, so the main version's zip is needed as well. *Non-merged*: each zip is complete.

## Files for Quasar (set 1) (`quasar`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 7b_01.bin | 2,048 | `20a7feaf` |
| 6b_02.bin | 2,048 | `c14af4a1` |
| 5b_03.bin | 2,048 | `3f051d8b` |
| 3b_04.bin | 2,048 | `e14d04ed` |
| 2b_05.bin | 2,048 | `f2113222` |
| 7c_06.bin | 1,024 | `f7f1267d` |
| 6c_07.bin | 1,024 | `772004eb` |
| 5c_08.bin | 1,024 | `7a87b6f3` |
| 3c_09.bin | 1,024 | `ef87c2cb` |
| 2c_10.bin | 1,024 | `be6c4f84` |
| quasar.snd | 2,048 | `9e489768` |
| 6g.bin | 2,048 | `deb2f4a9` |
| 7g.bin | 2,048 | `76222f30` |
| 9g.bin | 2,048 | `fd0a36e9` |
| 12m_q.bin | 512 | `1ab8633d` |

## Files for Quasar (set 2) (`quasara`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| 7b_01.bin | 2,048 | `20a7feaf` | `quasar.zip` |
| 6b_02.bin | 2,048 | `c14af4a1` | `quasar.zip` |
| 5b_03.bin | 2,048 | `3f051d8b` | `quasar.zip` |
| 3b_04.bin | 2,048 | `e14d04ed` | `quasar.zip` |
| 2b_05.bin | 2,048 | `f2113222` | `quasar.zip` |
| 7c_06.bin | 1,024 | `f7f1267d` | `quasar.zip` |
| 6c_07.bin | 1,024 | `772004eb` | `quasar.zip` |
| 5c_08.bin | 1,024 | `7a87b6f3` | `quasar.zip` |
| 3c_09.bin | 1,024 | `ef87c2cb` | `quasar.zip` |
| 2c_10a.bin | 1,024 | `a31c0435` | `quasara.zip` |
| quasar.snd | 2,048 | `9e489768` | `quasar.zip` |
| 6g.bin | 2,048 | `deb2f4a9` | `quasar.zip` |
| 7g.bin | 2,048 | `76222f30` | `quasar.zip` |
| 9g.bin | 2,048 | `fd0a36e9` | `quasar.zip` |
| 12m_q.bin | 512 | `1ab8633d` | `quasar.zip` |
