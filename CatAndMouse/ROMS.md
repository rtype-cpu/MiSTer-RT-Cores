# ROMs needed for Cat and Mouse

- **ROM set version:** MAME 0.289. Another version works too if the CRCs are the same, because MiSTer finds each file by its CRC.
- **Folder on the SD card:** `games/mame`
- **BIOS:** none needed
- **ROMs are not included and can't be requested here.**

## Which zip files

The last three columns say which zips you need, depending on the kind of ROM set you have.

| Game file (`.mra`) | MAME set | The game file looks in | Merged set | Split set | Non-merged set |
| --- | --- | --- | --- | --- | --- |
| Cat and Mouse (type 01 program) | `catnmousa` | `catnmousa.zip`, `catnmous.zip` | `catnmous.zip` | `catnmousa.zip` and `catnmous.zip` | `catnmousa.zip` |
| Cat and Mouse (type 02 program) | `catnmous` | `catnmous.zip` | `catnmous.zip` | `catnmous.zip` | `catnmous.zip` |

*Merged*: the versions of a game share one zip, named after the main version. *Split*: each version has its own zip with only the files that differ, so the main version's zip is needed as well. *Non-merged*: each zip is complete.

## Files for Cat and Mouse (type 01 program) (`catnmousa`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| cat_n_mouse_type_01_mem_n_1.7c | 2,048 | `0bf9fc06` | `catnmousa.zip` |
| cat_n_mouse_type_01_mem_n_2.6c | 2,048 | `b0e140a0` | `catnmousa.zip` |
| cat_n_mouse_type_01_mem_n_3.5c | 2,048 | `7bbc0fe5` | `catnmousa.zip` |
| cat_n_mouse_type_01_mem_n_4.3c | 2,048 | `0350531d` | `catnmousa.zip` |
| cat_n_mouse_type_01_mem_n_5.2c | 2,048 | `4a26e963` | `catnmousa.zip` |
| cat_n_mouse_type_01_mem_n_6.7b | 2,048 | `d8d6a029` | `catnmousa.zip` |
| cat_n_mouse_type_01_mem_n_7.6b | 2,048 | `ccc871d9` | `catnmousa.zip` |
| cat_n_mouse_type_01_mem_n_8.5b | 2,048 | `23783b84` | `catnmousa.zip` |
| cat_n_mouse_type_01_mem_n_9.3b | 2,048 | `e99fce4b` | `catnmousa.zip` |
| cat_n_mouse_type_01_mem_n_10.2b | 4,096 | `807b7109` | `catnmousa.zip` |
| cat_n_mouse_type_01_mem_n_8g.8g | 2,048 | `2b180d4a` | `catnmous.zip` |
| cat_n_mouse_type_01_mem_n_10g.10g | 2,048 | `e5259f9b` | `catnmous.zip` |
| cat_n_mouse_type_01_mem_n_11g.11g | 2,048 | `2999f378` | `catnmous.zip` |
| cat_n_mouse_type_01_mem_n_14l.14l | 4,096 | `83502383` | `catnmous.zip` |
| cnm_82s100.10m (bad dump) | 245 | `6b724cdb` | `catnmous.zip` |
| cat_n_mouse_sound_01_mem_n_1f.1f | 4,096 | `473c44de` | `catnmous.zip` |
| cat_n_mouse_sound_01_mem_n_1d.1d | 4,096 | `f65cb9d0` | `catnmous.zip` |
| cat_n_mouse_sound_01_mem_n_1e.1e | 4,096 | `1bd90c93` | `catnmous.zip` |

## Files for Cat and Mouse (type 02 program) (`catnmous`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| cat_n_mouse_type_02_mem_n_1.7c | 2,048 | `d26ec566` |
| cat_n_mouse_type_02_mem_n_2.6c | 2,048 | `02a7e36c` |
| cat_n_mouse_type_02_mem_n_3.5c | 2,048 | `ee9f90ee` |
| cat_n_mouse_type_02_mem_n_4.3c | 2,048 | `71b97af9` |
| cat_n_mouse_type_02_mem_n_5.2c | 2,048 | `887a1da2` |
| cat_n_mouse_type_02_mem_n_6.7b | 2,048 | `22e045e9` |
| cat_n_mouse_type_02_mem_n_7.6b | 2,048 | `af330ad2` |
| cat_n_mouse_type_02_mem_n_8.5b | 2,048 | `c7d38401` |
| cat_n_mouse_type_02_mem_n_9.3b | 2,048 | `c4a33f20` |
| cat_n_mouse_type_02_mem_n_10-11.2b | 4,096 | `3f7d4b89` |
| cat_n_mouse_type_01_mem_n_8g.8g | 2,048 | `2b180d4a` |
| cat_n_mouse_type_01_mem_n_10g.10g | 2,048 | `e5259f9b` |
| cat_n_mouse_type_01_mem_n_11g.11g | 2,048 | `2999f378` |
| cat_n_mouse_type_01_mem_n_14l.14l | 4,096 | `83502383` |
| 82s100.10m | 245 | `6b724cdb` |
| cat_n_mouse_sound_01_mem_n_1f.1f | 4,096 | `473c44de` |
| cat_n_mouse_sound_01_mem_n_1d.1d | 4,096 | `f65cb9d0` |
| cat_n_mouse_sound_01_mem_n_1e.1e | 4,096 | `1bd90c93` |

## Notes

- Cat and Mouse (type 01 program): marked in MAME as a bad dump: `cnm_82s100.10m`.
