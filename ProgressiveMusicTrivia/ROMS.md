# ROMs needed for Progressive Music Trivia / Super Trivia Master

- **ROM set version:** MAME 0.289. Another version works too if the CRCs are the same, because MiSTer finds each file by its CRC.
- **Folder on the SD card:** `games/mame`
- **BIOS:** none needed
- **ROMs are not included and can't be requested here.**

## Which zip files

The last three columns say which zips you need, depending on the kind of ROM set you have.

| Game file (`.mra`) | MAME set | The game file looks in | Merged set | Split set | Non-merged set |
| --- | --- | --- | --- | --- | --- |
| Progressive Music Trivia (Question set 1) | `promutrv` | `promutrv.zip` | `promutrv.zip` | `promutrv.zip` | `promutrv.zip` |
| Progressive Music Trivia (Question set 2) | `promutrva` | `promutrva.zip`, `promutrv.zip` | `promutrv.zip` | `promutrva.zip` and `promutrv.zip` | `promutrva.zip` |
| Progressive Music Trivia (Question set 3) | `promutrvb` | `promutrvb.zip`, `promutrv.zip` | `promutrv.zip` | `promutrvb.zip` and `promutrv.zip` | `promutrvb.zip` |
| Progressive Music Trivia (Question set 4) | `promutrvc` | `promutrvc.zip`, `promutrv.zip` | `promutrv.zip` | `promutrvc.zip` and `promutrv.zip` | `promutrvc.zip` |
| Super Trivia Master | `strvmstr` | `strvmstr.zip`, `promutrv.zip` | `strvmstr.zip` and `promutrv.zip` | `strvmstr.zip` and `promutrv.zip` | `strvmstr.zip` and `promutrv.zip` |

*Merged*: the versions of a game share one zip, named after the main version. *Split*: each version has its own zip with only the files that differ, so the main version's zip is needed as well. *Non-merged*: each zip is complete.

## Files for Progressive Music Trivia (Question set 1) (`promutrv`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| u16.u16 | 32,768 | `e37d48be` |
| mt44ic.44 | 4,096 | `8d543ea4` |
| mt46ic.46 | 4,096 | `6d6e1f68` |
| mt48ic.48 | 4,096 | `f2efe300` |
| mt50ic.50 | 4,096 | `ee89d24e` |
| ic64.prm | 256 | `1cf9c914` |
| ic63.prm | 256 | `749da5a8` |
| movie-tv.lo0 | 32,768 | `dbf03e62` |
| movie-tv.hi0 | 32,768 | `77f09aab` |
| scifi.lo1 | 32,768 | `b5595f81` |
| enter3.hi1 | 32,768 | `a8cf603b` |
| sports3.lo2 | 32,768 | `bb28fa92` |
| life-sci.hi2 | 32,768 | `975d48f4` |
| wars.lo3 | 32,768 | `c437f9a8` |
| soaps.hi3 | 32,768 | `9e20614d` |

## Files for Progressive Music Trivia (Question set 2) (`promutrva`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| u16.u16 | 32,768 | `e37d48be` | `promutrv.zip` |
| mt44ic.44 | 4,096 | `8d543ea4` | `promutrv.zip` |
| mt46ic.46 | 4,096 | `6d6e1f68` | `promutrv.zip` |
| mt48ic.48 | 4,096 | `f2efe300` | `promutrv.zip` |
| mt50ic.50 | 4,096 | `ee89d24e` | `promutrv.zip` |
| ic64.prm | 256 | `1cf9c914` | `promutrv.zip` |
| ic63.prm | 256 | `749da5a8` | `promutrv.zip` |
| movie-tv.lo0 | 32,768 | `dbf03e62` | `promutrv.zip` |
| movie-tv.hi0 | 32,768 | `77f09aab` | `promutrv.zip` |
| rock-pop.lo1 | 32,768 | `4252bc23` | `promutrva.zip` |
| rock-pop.hi1 | 32,768 | `272aba66` | `promutrva.zip` |
| country.lo2 | 32,768 | `44673138` | `promutrva.zip` |
| country.hi2 | 32,768 | `3d35a612` | `promutrva.zip` |
| sex.lo3 | 32,768 | `397b9c47` | `promutrva.zip` |
| enter3.hi3 | 32,768 | `a8cf603b` | `promutrv.zip` |

## Files for Progressive Music Trivia (Question set 3) (`promutrvb`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| u16.u16 | 32,768 | `e37d48be` | `promutrv.zip` |
| mt44.ic44 | 4,096 | `8d543ea4` | `promutrv.zip` |
| mt46.ic46 | 4,096 | `6d6e1f68` | `promutrv.zip` |
| mt48.ic48 | 4,096 | `f2efe300` | `promutrv.zip` |
| mt50.ic50 | 4,096 | `ee89d24e` | `promutrv.zip` |
| dm74s287n.ic64 | 256 | `1cf9c914` | `promutrv.zip` |
| dm74s287n.ic63 | 256 | `749da5a8` | `promutrv.zip` |
| movie-tv.lo0.u8 | 32,768 | `dbf03e62` | `promutrv.zip` |
| movie-tv.hi0.u7 | 32,768 | `77f09aab` | `promutrv.zip` |
| rock-pop.lo1.u6 | 32,768 | `4252bc23` | `promutrvb.zip` |
| rock-pop.hi1.u5 | 32,768 | `272aba66` | `promutrvb.zip` |
| country.lo2.u4 | 32,768 | `44673138` | `promutrvb.zip` |
| country.hi2.u3 | 32,768 | `3d35a612` | `promutrvb.zip` |
| enter3.lo3.u2 | 32,768 | `a8cf603b` | `promutrv.zip` |
| geninfo.hi3.u1 | 32,768 | `2747fd74` | `promutrvb.zip` |

## Files for Progressive Music Trivia (Question set 4) (`promutrvc`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| u16.u16 | 32,768 | `e37d48be` | `promutrv.zip` |
| mt44.ic44 | 4,096 | `8d543ea4` | `promutrv.zip` |
| mt46.ic46 | 4,096 | `6d6e1f68` | `promutrv.zip` |
| mt48.ic48 | 4,096 | `f2efe300` | `promutrv.zip` |
| mt50.ic50 | 4,096 | `ee89d24e` | `promutrv.zip` |
| dm74s287n.ic64 | 256 | `1cf9c914` | `promutrv.zip` |
| dm74s287n.ic63 | 256 | `749da5a8` | `promutrv.zip` |
| sports.lo0.u8 | 32,768 | `bb28fa92` | `promutrv.zip` |
| sports2.hi0.u7 | 32,768 | `4d0107d7` | `promutrvc.zip` |
| expert.lo1.u6 | 32,768 | `19153d1a` | `promutrvc.zip` |
| potpouri.hi1.u5 | 32,768 | `cbfa6491` | `promutrvc.zip` |
| country.lo2.u4 | 32,768 | `44673138` | `promutrvc.zip` |
| country.hi2.u3 | 32,768 | `3d35a612` | `promutrvc.zip` |
| sex3.lo3.u2 | 32,768 | `1a2322be` | `promutrvc.zip` |
| geninfo.hi3.u1 | 32,768 | `2747fd74` | `promutrvc.zip` |

## Files for Super Trivia Master (`strvmstr`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| stm16.u16 | 32,768 | `ae734db9` | `strvmstr.zip` |
| stm44.rom | 4,096 | `e69da710` | `strvmstr.zip` |
| stm46.rom | 4,096 | `d927a1f1` | `strvmstr.zip` |
| stm48.rom | 4,096 | `51719714` | `strvmstr.zip` |
| stm50.rom | 4,096 | `cfc1a1d1` | `strvmstr.zip` |
| stm64.prm (bad dump) | 256 | `69ebc0b8` | `strvmstr.zip` |
| sex2.lo0 | 32,768 | `9c68b277` | `strvmstr.zip` |
| sports.hi0 | 32,768 | `3678fb79` | `strvmstr.zip` |
| movies.lo1 | 32,768 | `16cba1b7` | `strvmstr.zip` |
| rock-pop.hi1 | 32,768 | `e2954db6` | `strvmstr.zip` |
| sci-fi.lo2 | 32,768 | `b5595f81` | `strvmstr.zip` |
| cars.hi2 | 32,768 | `50310557` | `strvmstr.zip` |
| potprri.lo3 | 32,768 | `427eada9` | `strvmstr.zip` |
| entrtn.hi3 | 32,768 | `a8cf603b` | `strvmstr.zip` |
| ic63.prm, from `promutrv.zip` | 256 | `749da5a8` | `promutrv.zip` |

## Notes

- Progressive Music Trivia (Question set 3); Progressive Music Trivia (Question set 4): in the MAME zip but not used by the core: `pal16l8a-ep-0.u10`, `pal16l8a-ep-0.u9`.
- Super Trivia Master: marked in MAME as a bad dump: `stm64.prm`.
- Super Trivia Master: in the MAME zip but not used by the core: `stm63.prm`.
