# ROMs needed for Himeshikibu / Android

- **ROM set version:** MAME 0.289. Another version works too if the CRCs are the same, because MiSTer finds each file by its CRC.
- **Folder on the SD card:** `games/mame`
- **BIOS:** none needed
- **ROMs are not included and can't be requested here.**

## Which zip files

The last three columns say which zips you need, depending on the kind of ROM set you have.

| Game file (`.mra`) | MAME set | The game file looks in | Merged set | Split set | Non-merged set |
| --- | --- | --- | --- | --- | --- |
| Android (prototype, early build) | `androidpo` | `androidpo.zip`, `androidp.zip` | `androidp.zip` | `androidpo.zip` | `androidpo.zip` |
| Android (prototype, later build) | `androidp` | `androidp.zip` | `androidp.zip` | `androidp.zip` | `androidp.zip` |
| Himeshikibu (Japan) | `himesiki` | `himesiki.zip` | `himesiki.zip` | `himesiki.zip` | `himesiki.zip` |

*Merged*: the versions of a game share one zip, named after the main version. *Split*: each version has its own zip with only the files that differ, so the main version's zip is needed as well. *Non-merged*: each zip is complete.

## Files for Android (prototype, early build) (`androidpo`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| mitsubishi__ad1__m5l27256k.toppcb.k1 | 32,768 | `25ab85eb` |
| mitsubishi__ad-3__m5l27256k.toppcb.g1 | 32,768 | `6cf5f48a` |
| mitsubishi__ad2__m5l27256k.toppcb.j1 | 32,768 | `e41426be` |
| mitsubishi__ad-4__m5l27256k.toppcb.n6 | 32,768 | `13c38fe4` |
| mitsubishi__ad-5__m5l27512k.toppcb.f5 | 65,536 | `4c72a930` |
| mitsubishi__ad-6__m5l27512k.botpcb.def9 | 65,536 | `5e42984e` |
| mitsubishi__ad-7__m5l27512k.botpcb.bc9 | 65,536 | `611ff400` |

## Files for Android (prototype, later build) (`androidp`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| andr1.bin | 32,768 | `fff04130` |
| andr3.bin | 32,768 | `112d5123` |
| andr4.bin | 32,768 | `65f5e98b` |
| andr5.bin | 65,536 | `0a0b44c0` |
| andr6.bin | 65,536 | `122b7dd1` |
| andr7.bin | 65,536 | `fc0f9234` |

## Files for Himeshikibu (Japan) (`himesiki`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 1.1k | 32,768 | `fb4604b3` |
| 2.1g | 32,768 | `0c30ded1` |
| 5.6n | 32,768 | `b1214ac7` |
| 3.5f | 65,536 | `73843e60` |
| 4.5d | 65,536 | `443a3164` |
| 13.9e | 65,536 | `43102682` |
| 12.9c | 65,536 | `19c8f9f4` |
| 15.8e | 65,536 | `2630d394` |
| 14.8c | 65,536 | `8103a207` |
| 6.1a | 65,536 | `14989c22` |
| 7.1c | 65,536 | `cec56e16` |
| 8.2a | 65,536 | `44ba127e` |
| 9.2c | 65,536 | `0dda724a` |
| 10.4a | 65,536 | `0adda8d1` |
| 11.4c | 65,536 | `aa032946` |

## Notes

- Android (prototype, early build): in the MAME zip but not used by the core: `ricoh_7a2_19__epl10p8bp_japan_i.f1.jed`, `ricoh_7a2_19__epl10p8bp_japan_m.j3.jed`.
