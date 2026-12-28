# ROMs needed for Space Bugger

- **ROM set version:** MAME 0.289. Another version works too if the CRCs are the same, because MiSTer finds each file by its CRC.
- **Folder on the SD card:** `games/mame`
- **BIOS:** none needed
- **ROMs are not included and can't be requested here.**

## Which zip files

The last three columns say which zips you need, depending on the kind of ROM set you have.

| Game file (`.mra`) | MAME set | The game file looks in | Merged set | Split set | Non-merged set |
| --- | --- | --- | --- | --- | --- |
| Space Bugger (set 2) | `sbuggera` | `sbuggera.zip`, `sbugger.zip` | `sbugger.zip` | `sbuggera.zip` and `sbugger.zip` | `sbuggera.zip` |

*Merged*: the versions of a game share one zip, named after the main version. *Split*: each version has its own zip with only the files that differ, so the main version's zip is needed as well. *Non-merged*: each zip is complete.

## Files for Space Bugger (set 2) (`sbuggera`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| bug_g10.u35 | 2,048 | `60a3044d` | `sbuggera.zip` |
| bug_c10.u22 | 2,048 | `34a829f7` | `sbuggera.zip` |
| bug_f10.u34 | 2,048 | `e2f7a51c` | `sbuggera.zip` |
| bug_b10.u21 | 2,048 | `3c9a467a` | `sbuggera.zip` |
| bug_a10.u20 | 2,048 | `f6f58aba` | `sbuggera.zip` |
| bug_e10.u33 | 2,048 | `fefd9c5e` | `sbuggera.zip` |
| bug_d10.u32 (bad dump) | 2,048 | `c807742f` | `sbuggera.zip` |
| spbugger.gfx | 4,096 | `d3f345b5` | `sbugger.zip` |

## Notes

- Space Bugger (set 2): marked in MAME as a bad dump: `bug_d10.u32`.
