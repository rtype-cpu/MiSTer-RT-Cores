# ROMs needed for Super Pinball Action

- **ROM set version:** MAME 0.289. Another version works too if the CRCs are the same, because MiSTer finds each file by its CRC.
- **Folder on the SD card:** `games/mame`
- **BIOS:** none needed
- **ROMs are not included and can't be requested here.**

## Which zip files

The last three columns say which zips you need, depending on the kind of ROM set you have.

| Game file (`.mra`) | MAME set | The game file looks in | Merged set | Split set | Non-merged set |
| --- | --- | --- | --- | --- | --- |
| Super Pinball Action (Japan) | `spbactnj` | `spbactnj.zip`, `spbactn.zip` | `spbactn.zip` | `spbactnj.zip` and `spbactn.zip` | `spbactnj.zip` |
| Super Pinball Action (US) | `spbactn` | `spbactn.zip` | `spbactn.zip` | `spbactn.zip` | `spbactn.zip` |

*Merged*: the versions of a game share one zip, named after the main version. *Split*: each version has its own zip with only the files that differ, so the main version's zip is needed as well. *Non-merged*: each zip is complete.

## Files for Super Pinball Action (Japan) (`spbactnj`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| a-u68.1 | 131,072 | `b5b2d824` | `spbactnj.zip` |
| a-u67.2 | 131,072 | `9577b48b` | `spbactnj.zip` |
| a-u14.3 | 65,536 | `57f4c503` | `spbactn.zip` |
| a-u19 | 131,072 | `87427d7d` | `spbactn.zip` |
| b-u98 | 262,144 | `315eab4d` | `spbactn.zip` |
| b-u99 | 262,144 | `7b76efd9` | `spbactn.zip` |
| b-u104 | 262,144 | `b648a40a` | `spbactn.zip` |
| b-u105 | 262,144 | `0172d79a` | `spbactn.zip` |
| b-u110 | 262,144 | `862ebacd` | `spbactn.zip` |
| b-u111 | 262,144 | `1cc1379a` | `spbactn.zip` |

## Files for Super Pinball Action (US) (`spbactn`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| rom1.bin | 131,072 | `6741bd3f` |
| rom2.bin | 131,072 | `488cc511` |
| a-u14.3 | 65,536 | `57f4c503` |
| a-u19 | 131,072 | `87427d7d` |
| b-u98 | 262,144 | `315eab4d` |
| b-u99 | 262,144 | `7b76efd9` |
| b-u104 | 262,144 | `b648a40a` |
| b-u105 | 262,144 | `0172d79a` |
| b-u110 | 262,144 | `862ebacd` |
| b-u111 | 262,144 | `1cc1379a` |
