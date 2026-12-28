# ROMs needed for Panic Road

- **ROM set version:** MAME 0.289. Another version works too if the CRCs are the same, because MiSTer finds each file by its CRC.
- **Folder on the SD card:** `games/mame`
- **BIOS and chip files:** `t5182.zip` with `t5182.rom` (8,192 bytes, CRC `d354c8fc`)
- **ROMs are not included and can't be requested here.**

## Which zip files

The last three columns say which zips you need, depending on the kind of ROM set you have.

| Game file (`.mra`) | MAME set | The game file looks in | Merged set | Split set | Non-merged set |
| --- | --- | --- | --- | --- | --- |
| Panic Road (Germany) | `panicrg` | `panicrg.zip`, `panicr.zip`, `t5182.zip` | `panicr.zip` and `t5182.zip` | `panicrg.zip` and `panicr.zip` and `t5182.zip` | `panicrg.zip` and `t5182.zip` |
| Panic Road (Japan) | `panicr` | `panicr.zip`, `t5182.zip` | `panicr.zip` and `t5182.zip` | `panicr.zip` and `t5182.zip` | `panicr.zip` and `t5182.zip` |

*Merged*: the versions of a game share one zip, named after the main version. *Split*: each version has its own zip with only the files that differ, so the main version's zip is needed as well. *Non-merged*: each zip is complete.

## Files for Panic Road (Germany) (`panicrg`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| 2g.19m | 32,768 | `cf759403` | `panicrg.zip` |
| 1g.19n | 32,768 | `06877f9b` | `panicrg.zip` |
| 22d.bin | 32,768 | `eb1a46e1` | `panicr.zip` |
| 13f.bin | 8,192 | `4e6b3c04` | `panicr.zip` |
| 15f.bin | 8,192 | `d735b572` | `panicr.zip` |
| 2a.bin | 131,072 | `3ac0e5b4` | `panicr.zip` |
| 2b.bin | 131,072 | `567d327b` | `panicr.zip` |
| 2c.bin | 131,072 | `cd77ec79` | `panicr.zip` |
| 2d.bin | 131,072 | `218d2c3e` | `panicr.zip` |
| 2j.bin | 131,072 | `80f05923` | `panicr.zip` |
| 2k.bin | 131,072 | `35f07bca` | `panicr.zip` |
| 5d.bin | 16,384 | `f3466906` | `panicr.zip` |
| 7d.bin | 16,384 | `8032c1e9` | `panicr.zip` |
| b.14c | 256 | `145d1e0d` | `panicr.zip` |
| a.15c | 256 | `c75772bc` | `panicr.zip` |
| c.13c | 256 | `11c11bbd` | `panicr.zip` |
| 12d.bpr | 256 | `0df8aa3c` | `panicr.zip` |
| 8a.bpr | 256 | `908684a6` | `panicr.zip` |
| 10j.bpr | 256 | `1dd80ee1` | `panicr.zip` |
| d.9b | 256 | `f99cac4b` | `panicr.zip` |
| 10l.bpr | 256 | `f3f29695` | `panicr.zip` |
| t5182.rom, from `t5182.zip` | 8,192 | `d354c8fc` | `t5182.zip` |

## Files for Panic Road (Japan) (`panicr`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 2.19m | 32,768 | `3d48b0b5` |
| 1.19n | 32,768 | `674131b9` |
| 22d.bin | 32,768 | `eb1a46e1` |
| 13f.bin | 8,192 | `4e6b3c04` |
| 15f.bin | 8,192 | `d735b572` |
| 2a.bin | 131,072 | `3ac0e5b4` |
| 2b.bin | 131,072 | `567d327b` |
| 2c.bin | 131,072 | `cd77ec79` |
| 2d.bin | 131,072 | `218d2c3e` |
| 2j.bin | 131,072 | `80f05923` |
| 2k.bin | 131,072 | `35f07bca` |
| 5d.bin | 16,384 | `f3466906` |
| 7d.bin | 16,384 | `8032c1e9` |
| b.14c | 256 | `145d1e0d` |
| a.15c | 256 | `c75772bc` |
| c.13c | 256 | `11c11bbd` |
| 12d.bpr | 256 | `0df8aa3c` |
| 8a.bpr | 256 | `908684a6` |
| 10j.bpr | 256 | `1dd80ee1` |
| d.9b | 256 | `f99cac4b` |
| 10l.bpr | 256 | `f3f29695` |
| t5182.rom, from `t5182.zip` | 8,192 | `d354c8fc` |
