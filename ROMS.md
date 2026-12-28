# ROMs needed for all games

This page has the ROM files of all 119 cores and their 293 game files in one place. Each core's folder also has a `ROMS.md` for that core alone.

- **ROM set version:** MAME 0.289. Another version works too if the CRCs are the same, because MiSTer finds each file by its CRC.
- **Folder on the SD card:** `games/mame`
- **ROMs are not included and can't be requested here.**

## BIOS and chip files

Only these need a zip besides that of the game:

- [A Day In Space / War Mission](#cedarmagnet): `cedmag.zip` with `magnet-master-vid-e03.bin` (8,192 bytes, CRC `86c4a4f0`)
- [Metal Freezer](#metalfreezer): `t5182.zip` with `t5182.rom` (8,192 bytes, CRC `d354c8fc`)
- [Panic Road](#panicroad): `t5182.zip` with `t5182.rom` (8,192 bytes, CRC `d354c8fc`)

## Which zip files

The last three columns say which zips you need, depending on the kind of ROM set you have. The name of a game leads to its list of files further down. To find a game, use your browser's search.

*Merged*: the versions of a game share one zip, named after the main version. *Split*: each version has its own zip with only the files that differ, so the main version's zip is needed as well. *Non-merged*: each zip is complete.

| Game file (`.mra`) | MAME set | The game file looks in | Merged set | Split set | Non-merged set |
| --- | --- | --- | --- | --- | --- |
| [18 Holes Pro Golf (set 1)](#progolf) | `progolf` | `progolf.zip` | `progolf.zip` | `progolf.zip` | `progolf.zip` |
| [18 Holes Pro Golf (set 2)](#progolf) | `progolfa` | `progolfa.zip`, `progolf.zip` | `progolf.zip` | `progolfa.zip` and `progolf.zip` | `progolfa.zip` |
| [3-D Bowling](#3dbowling) | `bowl3d` | `bowl3d.zip` | `bowl3d.zip` | `bowl3d.zip` | `bowl3d.zip` |
| [4nin-uchi Mahjong Jantotsu](#jantotsu) | `jantotsu` | `jantotsu.zip` | `jantotsu.zip` | `jantotsu.zip` | `jantotsu.zip` |
| [Alien Invaders](#alieninvaders) | `alinvade` | `alinvade.zip` | `alinvade.zip` | `alinvade.zip` | `alinvade.zip` |
| [Asterion](#astrofighter) | `asterion` | `asterion.zip`, `astrof.zip` | `astrof.zip` | `asterion.zip` | `asterion.zip` |
| [Astro Battle (set 1)](#astrofighter) | `abattle` | `abattle.zip`, `astrof.zip` | `astrof.zip` | `abattle.zip` | `abattle.zip` |
| [Astro Battle (set 2)](#astrofighter) | `abattle2` | `abattle2.zip`, `astrof.zip` | `astrof.zip` | `abattle2.zip` | `abattle2.zip` |
| [Astro Combat (encrypted)](#astrofighter) | `acombat4` | `acombat4.zip`, `astrof.zip` | `astrof.zip` | `acombat4.zip` | `acombat4.zip` |
| [Astro Combat (newer, CB)](#astrofighter) | `acombat` | `acombat.zip`, `astrof.zip` | `astrof.zip` | `acombat.zip` and `astrof.zip` | `acombat.zip` |
| [Astro Combat (older, PZ)](#astrofighter) | `acombato` | `acombato.zip`, `astrof.zip` | `astrof.zip` | `acombato.zip` and `astrof.zip` | `acombato.zip` |
| [Astro Combat (unencrypted)](#astrofighter) | `acombat3` | `acombat3.zip`, `astrof.zip` | `astrof.zip` | `acombat3.zip` | `acombat3.zip` |
| [Astro Fighter (Famaresa bootleg, set 1)](#astrofighter) | `astroff` | `astroff.zip`, `astrof.zip` | `astrof.zip` | `astroff.zip` and `astrof.zip` | `astroff.zip` |
| [Astro Fighter (Famaresa bootleg, set 2)](#astrofighter) | `astroff2` | `astroff2.zip`, `astrof.zip` | `astrof.zip` | `astroff2.zip` and `astrof.zip` | `astroff2.zip` |
| [Astro Fighter (Taito)](#astrofighter) | `astroft` | `astroft.zip`, `astrof.zip` | `astrof.zip` | `astroft.zip` and `astrof.zip` | `astroft.zip` |
| [Astro Fighter (set 1)](#astrofighter) | `astrof` | `astrof.zip` | `astrof.zip` | `astrof.zip` | `astrof.zip` |
| [Astro Fighter (set 2)](#astrofighter) | `astrof2` | `astrof2.zip`, `astrof.zip` | `astrof.zip` | `astrof2.zip` and `astrof.zip` | `astrof2.zip` |
| [Astro Fighter (set 3)](#astrofighter) | `astrof3` | `astrof3.zip`, `astrof.zip` | `astrof.zip` | `astrof3.zip` and `astrof.zip` | `astrof3.zip` |
| [Astro Fire](#astrofighter) | `afire` | `afire.zip`, `astrof.zip` | `astrof.zip` | `afire.zip` and `astrof.zip` | `afire.zip` |
| [Saturn - Space Fighter 3D](#astrofighter) | `satsf3d` | `satsf3d.zip` | `satsf3d.zip` | `satsf3d.zip` | `satsf3d.zip` |
| [Space Fighter Mark II (set 1)](#astrofighter) | `spfghmk2` | `spfghmk2.zip` | `spfghmk2.zip` | `spfghmk2.zip` | `spfghmk2.zip` |
| [Space Fighter Mark II (set 2)](#astrofighter) | `spfghmk22` | `spfghmk22.zip`, `spfghmk2.zip` | `spfghmk2.zip` | `spfghmk22.zip` and `spfghmk2.zip` | `spfghmk22.zip` |
| [Star Fighter (bootleg of Astro Fighter)](#astrofighter) | `strfight` | `strfight.zip`, `astrof.zip` | `astrof.zip` | `strfight.zip` | `strfight.zip` |
| [Super Star Battle](#astrofighter) | `sstarbtl` | `sstarbtl.zip`, `astrof.zip` | `astrof.zip` | `sstarbtl.zip` and `astrof.zip` | `sstarbtl.zip` |
| [Tomahawk 777 (rev 1)](#astrofighter) | `tomahawk1` | `tomahawk1.zip`, `tomahawk.zip` | `tomahawk.zip` | `tomahawk1.zip` and `tomahawk.zip` | `tomahawk1.zip` |
| [Tomahawk 777 (rev 5)](#astrofighter) | `tomahawk` | `tomahawk.zip` | `tomahawk.zip` | `tomahawk.zip` | `tomahawk.zip` |
| [Attack UFO](#attackufo) | `attckufo` | `attckufo.zip` | `attckufo.zip` | `attckufo.zip` | `attckufo.zip` |
| [Bandit (US prototype)](#bandit) | `bandit` | `bandit.zip` | `bandit.zip` | `bandit.zip` | `bandit.zip` |
| [Beam Invader](#beaminvader) | `beaminv` | `beaminv.zip` | `beaminv.zip` | `beaminv.zip` | `beaminv.zip` |
| [CTA Invader](#beaminvader) | `ctainv` | `ctainv.zip`, `beaminv.zip` | `beaminv.zip` | `ctainv.zip` | `ctainv.zip` |
| [Dora-chan (Japan)](#beaminvader) | `dorachan` | `dorachan.zip` | `dorachan.zip` | `dorachan.zip` | `dorachan.zip` |
| [Pacom Invader (set 1)](#beaminvader) | `pacominv` | `pacominv.zip`, `beaminv.zip` | `beaminv.zip` | `pacominv.zip` | `pacominv.zip` |
| [Pacom Invader (set 2)](#beaminvader) | `pacominva` | `pacominva.zip`, `beaminv.zip` | `beaminv.zip` | `pacominva.zip` | `pacominva.zip` |
| [World Invader](#beaminvader) | `worldinv` | `worldinv.zip`, `beaminv.zip` | `beaminv.zip` | `worldinv.zip` and `beaminv.zip` | `worldinv.zip` |
| [Black Hole (EFG Sanremo)](#blackholeefg) | `blackhol` | `blackhol.zip` | `blackhol.zip` | `blackhol.zip` | `blackhol.zip` |
| [Block Fever](#blockfever) | `blockfvr` | `blockfvr.zip` | `blockfvr.zip` | `blockfvr.zip` | `blockfvr.zip` |
| [Car Jamboree](#carjamboree) | `carjmbre` | `carjmbre.zip` | `carjmbre.zip` | `carjmbre.zip` | `carjmbre.zip` |
| [Cat and Mouse (type 01 program)](#catandmouse) | `catnmousa` | `catnmousa.zip`, `catnmous.zip` | `catnmous.zip` | `catnmousa.zip` and `catnmous.zip` | `catnmousa.zip` |
| [Cat and Mouse (type 02 program)](#catandmouse) | `catnmous` | `catnmous.zip` | `catnmous.zip` | `catnmous.zip` | `catnmous.zip` |
| [Championship Bowling (location test)](#championshipbowling) | `champbwla` | `champbwla.zip`, `champbwl.zip` | `champbwl.zip` | `champbwla.zip` and `champbwl.zip` | `champbwla.zip` |
| [Championship Bowling](#championshipbowling) | `champbwl` | `champbwl.zip` | `champbwl.zip` | `champbwl.zip` | `champbwl.zip` |
| [Chanbara (Japan)](#chanbara) | `chanbara` | `chanbara.zip` | `chanbara.zip` | `chanbara.zip` | `chanbara.zip` |
| [Chicken Farm](#chickenfarm) | `cfarm` | `cfarm.zip` | `cfarm.zip` | `cfarm.zip` | `cfarm.zip` |
| [Chinese Hero (older, set 1)](#chinesehero) | `chinhero2` | `chinhero2.zip`, `chinhero.zip` | `chinhero.zip` | `chinhero2.zip` and `chinhero.zip` | `chinhero2.zip` |
| [Chinese Hero (older, set 2)](#chinesehero) | `chinhero3` | `chinhero3.zip`, `chinhero.zip` | `chinhero.zip` | `chinhero3.zip` and `chinhero.zip` | `chinhero3.zip` |
| [Chinese Hero](#chinesehero) | `chinhero` | `chinhero.zip` | `chinhero.zip` | `chinhero.zip` | `chinhero.zip` |
| [Chinese Heroe (Taito)](#chinesehero) | `chinherot` | `chinherot.zip`, `chinhero.zip` | `chinhero.zip` | `chinherot.zip` and `chinhero.zip` | `chinherot.zip` |
| [Dynamic Ski](#chinesehero) | `dynamski` | `dynamski.zip` | `dynamski.zip` | `dynamski.zip` | `dynamski.zip` |
| [Cosmic Chasm (set 1)](#cosmicchasm) | `cchasm` | `cchasm.zip` | `cchasm.zip` | `cchasm.zip` | `cchasm.zip` |
| [Cosmic Chasm (set 2)](#cosmicchasm) | `cchasm1` | `cchasm1.zip`, `cchasm.zip` | `cchasm.zip` | `cchasm1.zip` and `cchasm.zip` | `cchasm1.zip` |
| [Counter Steer (Japan)](#countersteer) | `cntsteer` | `cntsteer.zip` | `cntsteer.zip` | `cntsteer.zip` | `cntsteer.zip` |
| [Dai 3 Wakusei](#dai3wakusei) | `dai3wksi` | `dai3wksi.zip` | `dai3wksi.zip` | `dai3wksi.zip` | `dai3wksi.zip` |
| [Runaway](#dai3wakusei) | `runaways` | `runaways.zip` | `runaways.zip` | `runaways.zip` | `runaways.zip` |
| [Warp-1 (Taito)](#dai3wakusei) | `warp1t` | `warp1t.zip`, `warp1.zip` | `warp1.zip` | `warp1t.zip` and `warp1.zip` | `warp1t.zip` |
| [Warp-1 (bootleg, black and white)](#dai3wakusei) | `warp1bl` | `warp1bl.zip`, `warp1.zip` | `warp1.zip` | `warp1bl.zip` | `warp1bl.zip` |
| [Warp-1](#dai3wakusei) | `warp1` | `warp1.zip` | `warp1.zip` | `warp1.zip` | `warp1.zip` |
| [Daifugo (Japan)](#daifugo) | `daifugo` | `daifugo.zip` | `daifugo.zip` | `daifugo.zip` | `daifugo.zip` |
| [Darwin 4078 (Japan)](#darwin4078) | `darwin` | `darwin.zip` | `darwin.zip` | `darwin.zip` | `darwin.zip` |
| [A Day In Space](#cedarmagnet) | `mag_day` | `mag_day.zip`, `cedmag.zip` | `mag_day.zip` and `cedmag.zip` | `mag_day.zip` and `cedmag.zip` | `mag_day.zip` and `cedmag.zip` |
| [War Mission (WM 09-04-87)](#cedarmagnet) | `mag_wara` | `mag_wara.zip`, `mag_war.zip`, `cedmag.zip` | `mag_war.zip` and `cedmag.zip` | `mag_wara.zip` and `cedmag.zip` | `mag_wara.zip` and `cedmag.zip` |
| [War Mission](#cedarmagnet) | `mag_war` | `mag_war.zip`, `cedmag.zip` | `mag_war.zip` and `cedmag.zip` | `mag_war.zip` and `cedmag.zip` | `mag_war.zip` and `cedmag.zip` |
| [D-Day (Jaleco, set 1)](#dday) | `ddayjlc` | `ddayjlc.zip` | `ddayjlc.zip` | `ddayjlc.zip` | `ddayjlc.zip` |
| [D-Day (Jaleco, set 2)](#dday) | `ddayjlca` | `ddayjlca.zip`, `ddayjlc.zip` | `ddayjlc.zip` | `ddayjlca.zip` and `ddayjlc.zip` | `ddayjlca.zip` |
| [Run Deep](#thedeep) | `rundeep` | `rundeep.zip`, `thedeep.zip` | `thedeep.zip` | `rundeep.zip` and `thedeep.zip` | `rundeep.zip` |
| [The Deep (Japan)](#thedeep) | `thedeep` | `thedeep.zip` | `thedeep.zip` | `thedeep.zip` | `thedeep.zip` |
| [DJ Girl (Promat license)](#discoboy) | `djgirl` | `djgirl.zip`, `discoboy.zip` | `discoboy.zip` | `djgirl.zip` and `discoboy.zip` | `djgirl.zip` |
| [Disco Boy (Promat license)](#discoboy) | `discoboyp` | `discoboyp.zip`, `discoboy.zip` | `discoboy.zip` | `discoboyp.zip` and `discoboy.zip` | `discoboyp.zip` |
| [Disco Boy](#discoboy) | `discoboy` | `discoboy.zip` | `discoboy.zip` | `discoboy.zip` | `discoboy.zip` |
| [Kyuukoukabakugekitai - Dive Bomber Squad (Japan, prototype)](#divebomber) | `divebomb` | `divebomb.zip` | `divebomb.zip` | `divebomb.zip` | `divebomb.zip` |
| [Dynamic Trial 7 (alternate)](#dynamictrial7) | `dt7` | `dt7.zip` | `dt7.zip` | `dt7.zip` | `dt7.zip` |
| [Dynamic Trial 7](#dynamictrial7) | `dt7` | `dt7.zip` | `dt7.zip` | `dt7.zip` | `dt7.zip` |
| [El Fin Del Tiempo](#elfindeltiempo) | `efdt` | `efdt.zip` | `efdt.zip` | `efdt.zip` | `efdt.zip` |
| [Bull Fighter (Sega)](#equites) | `bullfgtrs` | `bullfgtrs.zip`, `bullfgtr.zip` | `bullfgtr.zip` | `bullfgtrs.zip` and `bullfgtr.zip` | `bullfgtrs.zip` |
| [Bull Fighter](#equites) | `bullfgtr` | `bullfgtr.zip` | `bullfgtr.zip` | `bullfgtr.zip` | `bullfgtr.zip` |
| [Equites (Sega)](#equites) | `equitess` | `equitess.zip`, `equites.zip` | `equites.zip` | `equitess.zip` and `equites.zip` | `equitess.zip` |
| [Equites](#equites) | `equites` | `equites.zip` | `equites.zip` | `equites.zip` | `equites.zip` |
| [Gekisou (Japan)](#equites) | `gekisou` | `gekisou.zip` | `gekisou.zip` | `gekisou.zip` | `gekisou.zip` |
| [The Koukou Yakyuu](#equites) | `kouyakyu` | `kouyakyu.zip` | `kouyakyu.zip` | `kouyakyu.zip` | `kouyakyu.zip` |
| [Fail Gate](#failgate) | `failgate` | `failgate.zip` | `failgate.zip` | `failgate.zip` | `failgate.zip` |
| [Fast Invaders (6845 version)](#fastinvaders) | `fi6845` | `fi6845.zip` | `fi6845.zip` | `fi6845.zip` | `fi6845.zip` |
| [Fast Invaders (8275 version)](#fastinvaders) | `fi8275` | `fi8275.zip`, `fi6845.zip` | `fi6845.zip` | `fi8275.zip` and `fi6845.zip` | `fi8275.zip` |
| [Field Combat](#fieldcombat) | `fcombat` | `fcombat.zip` | `fcombat.zip` | `fcombat.zip` | `fcombat.zip` |
| [Field Goal (Set 2)](#fieldgoal) | `fgoala` | `fgoala.zip`, `fgoal.zip` | `fgoal.zip` | `fgoala.zip` and `fgoal.zip` | `fgoala.zip` |
| [Field Goal](#fieldgoal) | `fgoal` | `fgoal.zip` | `fgoal.zip` | `fgoal.zip` | `fgoal.zip` |
| [Five a Side Soccer (ver UAA)](#fiveaside) | `fiveside` | `fiveside.zip` | `fiveside.zip` | `fiveside.zip` | `fiveside.zip` |
| [Flipper Jack](#flipperjack) | `flipjack` | `flipjack.zip` | `flipjack.zip` | `flipjack.zip` | `flipjack.zip` |
| [Futari Mahjong Ron II (set 1)](#ron2) | `ron2` | `ron2.zip`, `ron2a.zip` | `ron2.zip` | `ron2.zip` and `ron2a.zip` | `ron2.zip` and `ron2a.zip` |
| [Futari Mahjong Ron II (set 2)](#ron2) | `ron2a` | `ron2.zip`, `ron2a.zip` | `ron2.zip` | `ron2.zip` and `ron2a.zip` | `ron2a.zip` |
| [Future Flash](#futureflash) | `futflash` | `futflash.zip` | `futflash.zip` | `futflash.zip` | `futflash.zip` |
| [Future Flash (set 2)](#futureflash) | `futflasha` | `futflasha.zip`, `futflash.zip` | `futflash.zip` | `futflasha.zip` and `futflash.zip` | `futflasha.zip` |
| [Laser Base (set 2)](#futureflash) | `laserbasa` | `laserbasa.zip`, `futflash.zip` | `futflash.zip` | `laserbasa.zip` and `futflash.zip` | `laserbasa.zip` |
| [Laser Base](#futureflash) | `laserbas` | `laserbas.zip`, `futflash.zip` | `futflash.zip` | `laserbas.zip` and `futflash.zip` | `laserbas.zip` |
| [Astro Wars (set 1)](#galaxia) | `astrowar` | `astrowar.zip` | `astrowar.zip` | `astrowar.zip` | `astrowar.zip` |
| [Astro Wars (set 2)](#galaxia) | `astrowara` | `astrowara.zip`, `astrowar.zip` | `astrowar.zip` | `astrowara.zip` | `astrowara.zip` |
| [Galaxia (set 1)](#galaxia) | `galaxia` | `galaxia.zip` | `galaxia.zip` | `galaxia.zip` | `galaxia.zip` |
| [Galaxia (set 2)](#galaxia) | `galaxiaa` | `galaxiaa.zip`, `galaxia.zip` | `galaxia.zip` | `galaxiaa.zip` and `galaxia.zip` | `galaxiaa.zip` |
| [Galaxia (set 3)](#galaxia) | `galaxiab` | `galaxiab.zip`, `galaxia.zip` | `galaxia.zip` | `galaxiab.zip` and `galaxia.zip` | `galaxiab.zip` |
| [Galaxy Game](#galaxygame) | `galgame` | `galgame.zip` | `galgame.zip` | `galgame.zip` | `galgame.zip` |
| [Galaxy Gunners (1990 year hack)](#galaxygunners) | `galaxygnh` | `galaxygnh.zip`, `galaxygn.zip` | `galaxygn.zip` | `galaxygnh.zip` and `galaxygn.zip` | `galaxygnh.zip` |
| [Galaxy Gunners](#galaxygunners) | `galaxygn` | `galaxygn.zip` | `galaxygn.zip` | `galaxygn.zip` | `galaxygn.zip` |
| [Gemcrush (Japan, prototype)](#gemcrush) | `gemcrush` | `gemcrush.zip` | `gemcrush.zip` | `gemcrush.zip` | `gemcrush.zip` |
| [Counter Run (bootleg set 1)](#gigas) | `countrunb` | `countrunb.zip`, `countrun.zip` | `countrun.zip` | `countrunb.zip` and `countrun.zip` | `countrunb.zip` |
| [Counter Run (bootleg set 3)](#gigas) | `countrunb3` | `countrunb3.zip`, `countrun.zip` | `countrun.zip` | `countrunb3.zip` and `countrun.zip` | `countrunb3.zip` |
| [Free Kick (NS6201-A 1987.10)](#gigas) | `freekick` | `freekick.zip` | `freekick.zip` | `freekick.zip` | `freekick.zip` |
| [Free Kick (NS6201-A 1987.9)](#gigas) | `freekicka` | `freekicka.zip`, `freekick.zip` | `freekick.zip` | `freekicka.zip` and `freekick.zip` | `freekicka.zip` |
| [Free Kick (bootleg set 1)](#gigas) | `freekickb1` | `freekickb1.zip`, `freekick.zip` | `freekick.zip` | `freekickb1.zip` and `freekick.zip` | `freekickb1.zip` |
| [Free Kick (bootleg set 2)](#gigas) | `freekickb2` | `freekickb2.zip`, `freekick.zip` | `freekick.zip` | `freekickb2.zip` and `freekick.zip` | `freekickb2.zip` |
| [Free Kick (bootleg set 3)](#gigas) | `freekickb3` | `freekickb3.zip`, `freekick.zip` | `freekick.zip` | `freekickb3.zip` and `freekick.zip` | `freekickb3.zip` |
| [Gigas (MC-8123, 317-5002)](#gigas) | `gigas` | `gigas.zip` | `gigas.zip` | `gigas.zip` | `gigas.zip` |
| [Gigas (bootleg)](#gigas) | `gigasb` | `gigasb.zip`, `gigas.zip` | `gigas.zip` | `gigasb.zip` and `gigas.zip` | `gigasb.zip` |
| [Gigas Mark II (MC-8123, 317-5002)](#gigas) | `gigasm2` | `gigasm2.zip` | `gigasm2.zip` | `gigasm2.zip` | `gigasm2.zip` |
| [Gigas Mark II (bootleg)](#gigas) | `gigasm2b` | `gigasm2b.zip`, `gigasm2.zip` | `gigasm2.zip` | `gigasm2b.zip` and `gigasm2.zip` | `gigasm2b.zip` |
| [Oigas (bootleg)](#gigas) | `oigas` | `oigas.zip`, `gigas.zip` | `gigas.zip` | `oigas.zip` and `gigas.zip` | `oigas.zip` |
| [Omega (earlier)](#gigas) | `omegaa` | `omegaa.zip`, `omega.zip` | `omega.zip` | `omegaa.zip` and `omega.zip` | `omegaa.zip` |
| [Omega](#gigas) | `omega` | `omega.zip` | `omega.zip` | `omega.zip` | `omega.zip` |
| [Perfect Billiard (MC-8123, 317-0030)](#gigas) | `pbillrds` | `pbillrds.zip`, `pbillrd.zip` | `pbillrd.zip` | `pbillrds.zip` and `pbillrd.zip` | `pbillrds.zip` |
| [Perfect Billiard (MC-8123, 317-5008)](#gigas) | `pbillrdsa` | `pbillrdsa.zip`, `pbillrd.zip` | `pbillrd.zip` | `pbillrdsa.zip` and `pbillrd.zip` | `pbillrdsa.zip` |
| [Perfect Billiard (bootleg)](#gigas) | `pbillrdbl` | `pbillrdbl.zip`, `pbillrd.zip` | `pbillrd.zip` | `pbillrdbl.zip` and `pbillrd.zip` | `pbillrdbl.zip` |
| [Perfect Billiard](#gigas) | `pbillrd` | `pbillrd.zip` | `pbillrd.zip` | `pbillrd.zip` | `pbillrd.zip` |
| [Gomoku Narabe Renju](#gomoku) | `gomoku` | `gomoku.zip` | `gomoku.zip` | `gomoku.zip` | `gomoku.zip` |
| [Grand Cross (v1.02F)](#grandcross) | `gcpinbal` | `gcpinbal.zip`, `pwrflip.zip` | `gcpinbal.zip` | `gcpinbal.zip` | `gcpinbal.zip` |
| [Power Flipper Pinball Shooting (v1.33)](#grandcross) | `pwrflip` | `pwrflip.zip`, `gcpinbal.zip` | `pwrflip.zip` | `pwrflip.zip` | `pwrflip.zip` |
| [G.T. Block Challenger](#blockchallenger) | `blockch` | `blockch.zip` | `blockch.zip` | `blockch.zip` | `blockch.zip` |
| [TV Game 8080](#blockchallenger) | `tvgm8080` | `tvgm8080.zip`, `blockch.zip` | `blockch.zip` | `tvgm8080.zip` | `tvgm8080.zip` |
| [Gun Dealer (Japan)](#gundealer) | `gundealrt` | `gundealrt.zip`, `gundealr.zip` | `gundealr.zip` | `gundealrt.zip` and `gundealr.zip` | `gundealrt.zip` |
| [Gun Dealer (Yam Yam hardware, set 1)](#gundealer) | `gundealrbl` | `gundealrbl.zip`, `gundealr.zip` | `gundealr.zip` | `gundealrbl.zip` and `gundealr.zip` | `gundealrbl.zip` |
| [Gun Dealer (Yam Yam hardware, set 2)](#gundealer) | `gundealrbl2` | `gundealrbl2.zip`, `gundealr.zip` | `gundealr.zip` | `gundealrbl2.zip` and `gundealr.zip` | `gundealrbl2.zip` |
| [Gun Dealer (alt card set)](#gundealer) | `gundealra` | `gundealra.zip`, `gundealr.zip` | `gundealr.zip` | `gundealra.zip` | `gundealra.zip` |
| [Gun Dealer](#gundealer) | `gundealr` | `gundealr.zip` | `gundealr.zip` | `gundealr.zip` | `gundealr.zip` |
| [Halley's Comet '87](#halleyscomet) | `halleysc87` | `halleysc87.zip`, `halleysc.zip` | `halleysc.zip` | `halleysc87.zip` and `halleysc.zip` | `halleysc87.zip` |
| [Halley's Comet (Japan)](#halleyscomet) | `halleyscja` | `halleyscja.zip`, `halleysc.zip` | `halleysc.zip` | `halleyscja.zip` and `halleysc.zip` | `halleyscja.zip` |
| [Halley's Comet (Japan, prototype)](#halleyscomet) | `halleyscjp` | `halleyscjp.zip`, `halleysc.zip` | `halleysc.zip` | `halleyscjp.zip` and `halleysc.zip` | `halleyscjp.zip` |
| [Halley's Comet (Japan, rev 1)](#halleyscomet) | `halleyscj` | `halleyscj.zip`, `halleysc.zip` | `halleysc.zip` | `halleyscj.zip` and `halleysc.zip` | `halleyscj.zip` |
| [Halley's Comet (US)](#halleyscomet) | `halleysc` | `halleysc.zip` | `halleysc.zip` | `halleysc.zip` | `halleysc.zip` |
| [Hayaoshi Taisen Quiz Hyhoo (Japan)](#hyhoo) | `hyhoo` | `hyhoo.zip` | `hyhoo.zip` | `hyhoo.zip` | `hyhoo.zip` |
| [Hayaoshi Taisen Quiz Hyhoo 2 (Japan)](#hyhoo) | `hyhoo2` | `hyhoo2.zip` | `hyhoo2.zip` | `hyhoo2.zip` | `hyhoo2.zip` |
| [Android (prototype, early build)](#himeshikibu) | `androidpo` | `androidpo.zip`, `androidp.zip` | `androidp.zip` | `androidpo.zip` | `androidpo.zip` |
| [Android (prototype, later build)](#himeshikibu) | `androidp` | `androidp.zip` | `androidp.zip` | `androidp.zip` | `androidp.zip` |
| [Himeshikibu (Japan)](#himeshikibu) | `himesiki` | `himesiki.zip` | `himesiki.zip` | `himesiki.zip` | `himesiki.zip` |
| [Imola Grand Prix (set 1)](#imolagp) | `imolagp` | `imolagp.zip` | `imolagp.zip` | `imolagp.zip` | `imolagp.zip` |
| [Imola Grand Prix (set 2)](#imolagp) | `imolagpo` | `imolagpo.zip`, `imolagp.zip` | `imolagp.zip` | `imolagpo.zip` | `imolagpo.zip` |
| [Indy 800](#indy800) | `indy800` | `indy800.zip` | `indy800.zip` | `indy800.zip` | `indy800.zip` |
| [Joinem](#joinem) | `joinem` | `joinem.zip` | `joinem.zip` | `joinem.zip` | `joinem.zip` |
| [Lover Boy](#joinem) | `loverboy` | `loverboy.zip` | `loverboy.zip` | `loverboy.zip` | `loverboy.zip` |
| [Super Triv (English Questions)](#joinem) | `striv` | `striv.zip` | `striv.zip` | `striv.zip` | `striv.zip` |
| [Super Triv (French Questions)](#joinem) | `strivf` | `strivf.zip`, `striv.zip` | `striv.zip` | `strivf.zip` and `striv.zip` | `strivf.zip` |
| [Uncle Poo](#joinem) | `unclepoo` | `unclepoo.zip` | `unclepoo.zip` | `unclepoo.zip` | `unclepoo.zip` |
| [Frog & Spiders](#jollyjogger) | `fspiderb` | `fspiderb.zip` | `fspiderb.zip` | `fspiderb.zip` | `fspiderb.zip` |
| [Jolly Jogger](#jollyjogger) | `jollyjgr` | `jollyjgr.zip` | `jollyjgr.zip` | `jollyjgr.zip` | `jollyjgr.zip` |
| [Joshi Volleyball](#joshivolleyball) | `josvolly` | `josvolly.zip` | `josvolly.zip` | `josvolly.zip` | `josvolly.zip` |
| [Joyful Road (Japan)](#joyfulroad) | `joyfulr` | `joyfulr.zip` | `joyfulr.zip` | `joyfulr.zip` | `joyfulr.zip` |
| [Munch Mobile (US)](#joyfulroad) | `mnchmobl` | `mnchmobl.zip`, `joyfulr.zip` | `joyfulr.zip` | `mnchmobl.zip` and `joyfulr.zip` | `mnchmobl.zip` |
| [Koi Koi (Japan)](#koikoi) | `koikoi` | `koikoi.zip` | `koikoi.zip` | `koikoi.zip` | `koikoi.zip` |
| [Koi Koi Part 2 (Japan)](#koikoi) | `koikoip2` | `koikoip2.zip`, `koikoi.zip` | `koikoip2.zip` | `koikoip2.zip` | `koikoip2.zip` |
| [Lady Frog](#ladyfrog) | `ladyfrog` | `ladyfrog.zip` | `ladyfrog.zip` | `ladyfrog.zip` | `ladyfrog.zip` |
| [Touche Me (set 1)](#ladyfrog) | `toucheme` | `toucheme.zip` | `toucheme.zip` | `toucheme.zip` | `toucheme.zip` |
| [Touche Me (set 2, harder)](#ladyfrog) | `touchemea` | `touchemea.zip`, `toucheme.zip` | `toucheme.zip` | `touchemea.zip` and `toucheme.zip` | `touchemea.zip` |
| [Looping (Europe)](#looping) | `looping` | `looping.zip` | `looping.zip` | `looping.zip` | `looping.zip` |
| [Looping (US, set 1)](#looping) | `loopingu` | `loopingu.zip`, `looping.zip` | `looping.zip` | `loopingu.zip` and `looping.zip` | `loopingu.zip` |
| [Looping (US, set 2)](#looping) | `loopingua` | `loopingua.zip`, `looping.zip` | `looping.zip` | `loopingua.zip` and `looping.zip` | `loopingua.zip` |
| [Looping (US, set 3)](#looping) | `loopingub` | `loopingub.zip`, `looping.zip` | `looping.zip` | `loopingub.zip` and `looping.zip` | `loopingub.zip` |
| [Looping (US, set 4)](#looping) | `loopinguc` | `loopinguc.zip`, `looping.zip` | `looping.zip` | `loopinguc.zip` and `looping.zip` | `loopinguc.zip` |
| [Sky Bumper](#looping) | `skybump` | `skybump.zip` | `skybump.zip` | `skybump.zip` | `skybump.zip` |
| [Mad Alien (set 1)](#madalien) | `madalien` | `madalien.zip` | `madalien.zip` | `madalien.zip` | `madalien.zip` |
| [Mad Alien (set 2)](#madalien) | `madaliena` | `madaliena.zip`, `madalien.zip` | `madalien.zip` | `madaliena.zip` and `madalien.zip` | `madaliena.zip` |
| [Mad Alien (set 2, alt gfx)](#madalien) | `madalienb` | `madalienb.zip`, `madalien.zip` | `madalien.zip` | `madalienb.zip` and `madalien.zip` | `madalienb.zip` |
| [Mahjong Block Jongbou (Japan)](#jongbou) | `jongbou` | `jongbou.zip` | `jongbou.zip` | `jongbou.zip` | `jongbou.zip` |
| [Mahjong Block Jongbou 2 (Japan)](#jongbou) | `jongbou2` | `jongbou2.zip` | `jongbou2.zip` | `jongbou2.zip` | `jongbou2.zip` |
| [Mahjong Satsujin Jiken (Japan 881017)](#mahjongsatsujinjiken) | `msjiken` | `msjiken.zip` | `msjiken.zip` | `msjiken.zip` | `msjiken.zip` |
| [Telephone Mahjong (Japan 890111)](#mahjongsatsujinjiken) | `telmahjn` | `telmahjn.zip` | `telmahjn.zip` | `telmahjn.zip` | `telmahjn.zip` |
| [Marine Date](#marinedate) | `marinedt` | `marinedt.zip` | `marinedt.zip` | `marinedt.zip` | `marinedt.zip` |
| [Beastie Feastie](#epostristar) | `beastf` | `beastf.zip`, `suprglob.zip` | `suprglob.zip` | `beastf.zip` | `beastf.zip` |
| [Catapult](#epostristar) | `catapult` | `catapult.zip` | `catapult.zip` | `catapult.zip` | `catapult.zip` |
| [Eeekk!](#epostristar) | `eeekk` | `eeekk.zip` | `eeekk.zip` | `eeekk.zip` | `eeekk.zip` |
| [IGMO](#epostristar) | `igmo` | `igmo.zip` | `igmo.zip` | `igmo.zip` | `igmo.zip` |
| [Megadon](#epostristar) | `megadon` | `megadon.zip` | `megadon.zip` | `megadon.zip` | `megadon.zip` |
| [Revenger '84 (newer)](#epostristar) | `revngr84` | `revngr84.zip` | `revngr84.zip` | `revngr84.zip` | `revngr84.zip` |
| [Revenger '84 (older)](#epostristar) | `revenger` | `revenger.zip`, `revngr84.zip` | `revngr84.zip` | `revenger.zip` and `revngr84.zip` | `revenger.zip` |
| [Super Glob](#epostristar) | `suprglob` | `suprglob.zip` | `suprglob.zip` | `suprglob.zip` | `suprglob.zip` |
| [The Dealer](#epostristar) | `dealer` | `dealer.zip` | `dealer.zip` | `dealer.zip` | `dealer.zip` |
| [The Glob (earlier)](#epostristar) | `theglob2` | `theglob2.zip`, `suprglob.zip` | `suprglob.zip` | `theglob2.zip` and `suprglob.zip` | `theglob2.zip` |
| [The Glob (set 3)](#epostristar) | `theglob3` | `theglob3.zip`, `suprglob.zip` | `suprglob.zip` | `theglob3.zip` and `suprglob.zip` | `theglob3.zip` |
| [The Glob](#epostristar) | `theglob` | `theglob.zip`, `suprglob.zip` | `suprglob.zip` | `theglob.zip` and `suprglob.zip` | `theglob.zip` |
| [Merlin's Money Maze](#merlinsmoneymaze) | `merlinmm` | `merlinmm.zip` | `merlinmm.zip` | `merlinmm.zip` | `merlinmm.zip` |
| [Metal Freezer (Japan)](#metalfreezer) | `metlfrzr` | `metlfrzr.zip`, `t5182.zip` | `metlfrzr.zip` and `t5182.zip` | `metlfrzr.zip` and `t5182.zip` | `metlfrzr.zip` and `t5182.zip` |
| [Micon-Kit Part II](#miconkit) | `micon2` | `micon2.zip` | `micon2.zip` | `micon2.zip` | `micon2.zip` |
| [Space Micon Kit](#miconkit) | `smiconk` | `smiconk.zip` | `smiconk.zip` | `smiconk.zip` | `smiconk.zip` |
| [Mighty Guy](#mightyguy) | `mightguy` | `mightguy.zip` | `mightguy.zip` | `mightguy.zip` | `mightguy.zip` |
| [Mini Golf (Atari, prototype)](#minigolf) | `mgolf` | `mgolf.zip` | `mgolf.zip` | `mgolf.zip` | `mgolf.zip` |
| [Monkey Magic](#monkeymagic) | `mmagic` | `mmagic.zip` | `mmagic.zip` | `mmagic.zip` | `mmagic.zip` |
| [Night Mare (Spain)](#nightmare) | `nightmare` | `nightmare.zip` | `nightmare.zip` | `nightmare.zip` | `nightmare.zip` |
| [Oh! Paipee (Japan 890227)](#ohpaipee) | `ohpaipee` | `ohpaipee.zip` | `ohpaipee.zip` | `ohpaipee.zip` | `ohpaipee.zip` |
| [Panic Road (Germany)](#panicroad) | `panicrg` | `panicrg.zip`, `panicr.zip`, `t5182.zip` | `panicr.zip` and `t5182.zip` | `panicrg.zip` and `panicr.zip` and `t5182.zip` | `panicrg.zip` and `t5182.zip` |
| [Panic Road (Japan)](#panicroad) | `panicr` | `panicr.zip`, `t5182.zip` | `panicr.zip` and `t5182.zip` | `panicr.zip` and `t5182.zip` | `panicr.zip` and `t5182.zip` |
| [Parallel Turn](#parallelturn) | `pturn` | `pturn.zip` | `pturn.zip` | `pturn.zip` | `pturn.zip` |
| [Lasso](#pinbo) | `lasso` | `lasso.zip` | `lasso.zip` | `lasso.zip` | `lasso.zip` |
| [Pinbo (bootleg)](#pinbo) | `pinbos` | `pinbos.zip`, `pinboa.zip`, `pinbo.zip` | `pinbo.zip` | `pinbos.zip` and `pinbo.zip` | `pinbos.zip` |
| [Pinbo (set 1)](#pinbo) | `pinbo` | `pinbo.zip` | `pinbo.zip` | `pinbo.zip` | `pinbo.zip` |
| [Pinbo (set 2)](#pinbo) | `pinboa` | `pinboa.zip`, `pinbo.zip` | `pinbo.zip` | `pinboa.zip` and `pinbo.zip` | `pinboa.zip` |
| [Ping-Pong King](#pingpongking) | `ppking` | `ppking.zip` | `ppking.zip` | `ppking.zip` | `ppking.zip` |
| [Popper](#popper) | `popper` | `popper.zip` | `popper.zip` | `popper.zip` | `popper.zip` |
| [The Predators (prototype)](#thepredators) | `predtors` | `predtors.zip` | `predtors.zip` | `predtors.zip` | `predtors.zip` |
| [Pro Baseball Skill Tryout (Japan)](#tryout) | `tryout` | `tryout.zip` | `tryout.zip` | `tryout.zip` | `tryout.zip` |
| [Progressive Music Trivia (Question set 1)](#progressivemusictrivia) | `promutrv` | `promutrv.zip` | `promutrv.zip` | `promutrv.zip` | `promutrv.zip` |
| [Progressive Music Trivia (Question set 2)](#progressivemusictrivia) | `promutrva` | `promutrva.zip`, `promutrv.zip` | `promutrv.zip` | `promutrva.zip` and `promutrv.zip` | `promutrva.zip` |
| [Progressive Music Trivia (Question set 3)](#progressivemusictrivia) | `promutrvb` | `promutrvb.zip`, `promutrv.zip` | `promutrv.zip` | `promutrvb.zip` and `promutrv.zip` | `promutrvb.zip` |
| [Progressive Music Trivia (Question set 4)](#progressivemusictrivia) | `promutrvc` | `promutrvc.zip`, `promutrv.zip` | `promutrv.zip` | `promutrvc.zip` and `promutrv.zip` | `promutrvc.zip` |
| [Super Trivia Master](#progressivemusictrivia) | `strvmstr` | `strvmstr.zip`, `promutrv.zip` | `strvmstr.zip` and `promutrv.zip` | `strvmstr.zip` and `promutrv.zip` | `strvmstr.zip` and `promutrv.zip` |
| [Puzzle Star (Sang Ho Soft)](#puzzlestar) | `pzlestar` | `pzlestar.zip` | `pzlestar.zip` | `pzlestar.zip` | `pzlestar.zip` |
| [Sexy Boom](#puzzlestar) | `sexyboom` | `sexyboom.zip` | `sexyboom.zip` | `sexyboom.zip` | `sexyboom.zip` |
| [Quantum (prototype)](#quantum) | `quantump` | `quantump.zip`, `quantum.zip` | `quantum.zip` | `quantump.zip` and `quantum.zip` | `quantump.zip` |
| [Quantum (rev 1)](#quantum) | `quantum1` | `quantum1.zip`, `quantum.zip` | `quantum.zip` | `quantum1.zip` and `quantum.zip` | `quantum1.zip` |
| [Quantum (rev 2)](#quantum) | `quantum` | `quantum.zip` | `quantum.zip` | `quantum.zip` | `quantum.zip` |
| [Quasar (set 1)](#quasar) | `quasar` | `quasar.zip` | `quasar.zip` | `quasar.zip` | `quasar.zip` |
| [Quasar (set 2)](#quasar) | `quasara` | `quasara.zip`, `quasar.zip` | `quasar.zip` | `quasara.zip` and `quasar.zip` | `quasara.zip` |
| [Quiz Punch (Korea)](#quizpunch) | `quizpun` | `quizpun.zip` | `quizpun.zip` | `quizpun.zip` | `quizpun.zip` |
| [Quiz Punch 2 (Korea)](#quizpunch) | `quizpun2` | `quizpun2.zip` | `quizpun2.zip` | `quizpun2.zip` | `quizpun2.zip` |
| [R2D Tank](#r2dtank) | `r2dtank` | `r2dtank.zip` | `r2dtank.zip` | `r2dtank.zip` | `r2dtank.zip` |
| [Redline Racer (2 players)](#redlineracer) | `redlin2p` | `redlin2p.zip` | `redlin2p.zip` | `redlin2p.zip` | `redlin2p.zip` |
| [Rock'n 3 (Japan)](#rockntread) | `rockn3` | `rockn3.zip` | `rockn3.zip` | `rockn3.zip` | `rockn3.zip` |
| [Rock'n 4 (Japan, prototype)](#rockntread) | `rockn4` | `rockn4.zip` | `rockn4.zip` | `rockn4.zip` | `rockn4.zip` |
| [Rock'n Tread (Japan)](#rockntread) | `rockn` | `rockn.zip` | `rockn.zip` | `rockn.zip` | `rockn.zip` |
| [Rock'n Tread (Japan, alternate)](#rockntread) | `rockna` | `rockna.zip`, `rockn.zip` | `rockn.zip` | `rockna.zip` and `rockn.zip` | `rockna.zip` |
| [Rock'n Tread 2 (Japan)](#rockntread) | `rockn2` | `rockn2.zip` | `rockn2.zip` | `rockn2.zip` | `rockn2.zip` |
| [Rotary Fighter](#rotaryfighter) | `rotaryf` | `rotaryf.zip` | `rotaryf.zip` | `rotaryf.zip` | `rotaryf.zip` |
| [Space Stranger 2](#rotaryfighter) | `sstrangr2` | `sstrangr2.zip`, `sstrangr.zip` | `sstrangr.zip` | `sstrangr2.zip` | `sstrangr2.zip` |
| [Space Stranger](#rotaryfighter) | `sstrangr` | `sstrangr.zip` | `sstrangr.zip` | `sstrangr.zip` | `sstrangr.zip` |
| [Safari Rally (Japan)](#safarirally) | `safarirj` | `safarirj.zip`, `safarir.zip` | `safarir.zip` | `safarirj.zip` and `safarir.zip` | `safarirj.zip` |
| [Safari Rally (World)](#safarirally) | `safarir` | `safarir.zip` | `safarir.zip` | `safarir.zip` | `safarir.zip` |
| [Exerizer (Japan)](#skyfox) | `exerizer` | `exerizer.zip`, `skyfox.zip` | `skyfox.zip` | `exerizer.zip` and `skyfox.zip` | `exerizer.zip` |
| [Exerizer (bootleg)](#skyfox) | `exerizerb` | `exerizerb.zip`, `skyfox.zip` | `skyfox.zip` | `exerizerb.zip` and `skyfox.zip` | `exerizerb.zip` |
| [Sky Fox](#skyfox) | `skyfox` | `skyfox.zip` | `skyfox.zip` | `skyfox.zip` | `skyfox.zip` |
| [Space Bugger (set 2)](#spacebugger) | `sbuggera` | `sbuggera.zip`, `sbugger.zip` | `sbugger.zip` | `sbuggera.zip` and `sbugger.zip` | `sbuggera.zip` |
| [Meteoroids](#spaceforce) | `meteor` | `meteor.zip`, `spcforce.zip` | `spcforce.zip` | `meteor.zip` | `meteor.zip` |
| [Meteors](#spaceforce) | `meteors` | `meteors.zip`, `spcforce.zip` | `spcforce.zip` | `meteors.zip` and `spcforce.zip` | `meteors.zip` |
| [Space Force (set 2)](#spaceforce) | `spcforc2` | `spcforc2.zip`, `spcforce.zip` | `spcforce.zip` | `spcforc2.zip` and `spcforce.zip` | `spcforc2.zip` |
| [Space Force](#spaceforce) | `spcforce` | `spcforce.zip` | `spcforce.zip` | `spcforce.zip` | `spcforce.zip` |
| [Space Guerrilla](#spaceguerrilla) | `spaceg` | `spaceg.zip` | `spaceg.zip` | `spaceg.zip` | `spaceg.zip` |
| [Special Forces - Kung Fu Commando](#specialforces) | `spclforc` | `spclforc.zip` | `spclforc.zip` | `spclforc.zip` | `spclforc.zip` |
| [Special Forces II](#specialforces) | `spcfrcii` | `spcfrcii.zip` | `spcfrcii.zip` | `spcfrcii.zip` | `spcfrcii.zip` |
| [Strike Bowling](#strikebowling) | `sbowling` | `sbowling.zip` | `sbowling.zip` | `sbowling.zip` | `sbowling.zip` |
| [Stunt Air](#stuntair) | `stuntair` | `stuntair.zip` | `stuntair.zip` | `stuntair.zip` | `stuntair.zip` |
| [Hec's Spinkick](#superfreekick) | `spinkick` | `spinkick.zip`, `sfkick.zip` | `sfkick.zip` | `spinkick.zip` and `sfkick.zip` | `spinkick.zip` |
| [Super Free Kick (set 2)](#superfreekick) | `sfkicka` | `sfkicka.zip`, `sfkick.zip` | `sfkick.zip` | `sfkicka.zip` and `sfkick.zip` | `sfkicka.zip` |
| [Super Free Kick](#superfreekick) | `sfkick` | `sfkick.zip` | `sfkick.zip` | `sfkick.zip` | `sfkick.zip` |
| [Super Paint 'N Puzzle](#superpaintnpuzzle) | `pntnpuzls` | `pntnpuzls.zip`, `pntnpuzl.zip` | `pntnpuzls.zip` | `pntnpuzls.zip` | `pntnpuzls.zip` |
| [Super Pinball Action (Japan)](#superpinballaction) | `spbactnj` | `spbactnj.zip`, `spbactn.zip` | `spbactn.zip` | `spbactnj.zip` and `spbactn.zip` | `spbactnj.zip` |
| [Super Pinball Action (US)](#superpinballaction) | `spbactn` | `spbactn.zip` | `spbactn.zip` | `spbactn.zip` | `spbactn.zip` |
| [Super Rider](#superrider) | `suprridr` | `suprridr.zip` | `suprridr.zip` | `suprridr.zip` | `suprridr.zip` |
| [Super Speed Race](#superspeedrace) | `sspeedr` | `sspeedr.zip` | `sspeedr.zip` | `sspeedr.zip` | `sspeedr.zip` |
| [Super Tank](#supertank) | `supertnk` | `supertnk.zip` | `supertnk.zip` | `supertnk.zip` | `supertnk.zip` |
| [Super Wing (alternate)](#superwing) | `superwng` | `superwng.zip` | `superwng.zip` | `superwng.zip` | `superwng.zip` |
| [Super Wing](#superwing) | `superwng` | `superwng.zip` | `superwng.zip` | `superwng.zip` | `superwng.zip` |
| [Swinging Singles](#swingingsingles) | `ssingles` | `ssingles.zip` | `ssingles.zip` | `ssingles.zip` | `ssingles.zip` |
| [Tank Busters](#tankbusters) | `tankbust` | `tankbust.zip` | `tankbust.zip` | `tankbust.zip` | `tankbust.zip` |
| [Taxi Driver](#taxidriver) | `taxidriv` | `taxidriv.zip` | `taxidriv.zip` | `taxidriv.zip` | `taxidriv.zip` |
| [Ten Spot](#tenspot) | `tenspot` | `tenspot.zip` | `tenspot.zip` | `tenspot.zip` | `tenspot.zip` |
| [Time Attacker](#timeattacker) | `tattack` | `tattack.zip` | `tattack.zip` | `tattack.zip` | `tattack.zip` |
| [Progress](#timelimit) | `progress` | `progress.zip` | `progress.zip` | `progress.zip` | `progress.zip` |
| [Time Limit](#timelimit) | `timelimt` | `timelimt.zip` | `timelimt.zip` | `timelimt.zip` | `timelimt.zip` |
| [Tournament Arkanoid](#tournamentarkanoid) | `arkatour` | `arkatour.zip` | `arkatour.zip` | `arkatour.zip` | `arkatour.zip` |
| [Tri-Sports](#trisports) | `trisport` | `trisport.zip` | `trisport.zip` | `trisport.zip` | `trisport.zip` |
| [Trivia Whiz (Vertical)](#triviawhiz) | `trvwzv` | `trvwzv.zip`, `trvwz.zip` | `trvwz.zip` | `trvwzv.zip` | `trvwzv.zip` |
| [Trivia Whiz Edition 2 (Alt Sex trivia)](#triviawhiz) | `trvwz2a` | `trvwz2a.zip`, `trvwz2.zip` | `trvwz2.zip` | `trvwz2a.zip` and `trvwz2.zip` | `trvwz2a.zip` |
| [Trivia Whiz Edition 2](#triviawhiz) | `trvwz2` | `trvwz2.zip` | `trvwz2.zip` | `trvwz2.zip` | `trvwz2.zip` |
| [Trivia Whiz Edition 3 (Vertical)](#triviawhiz) | `trvwz3v` | `trvwz3v.zip`, `trvwz3.zip` | `trvwz3.zip` | `trvwz3v.zip` and `trvwz3.zip` | `trvwz3v.zip` |
| [Tunnel Hunt (Centuri)](#tunnelhunt) | `tunhuntc` | `tunhuntc.zip`, `tunhunt.zip` | `tunhunt.zip` | `tunhuntc.zip` and `tunhunt.zip` | `tunhuntc.zip` |
| [Tunnel Hunt](#tunnelhunt) | `tunhunt` | `tunhunt.zip` | `tunhunt.zip` | `tunhunt.zip` | `tunhunt.zip` |
| [Alley Master](#upyouralley) | `alleymas` | `alleymas.zip`, `upyoural.zip` | `upyoural.zip` | `alleymas.zip` and `upyoural.zip` | `alleymas.zip` |
| [Up Your Alley](#upyouralley) | `upyoural` | `upyoural.zip` | `upyoural.zip` | `upyoural.zip` | `upyoural.zip` |
| [Vampire (prototype)](#vampire) | `vampire` | `vampire.zip` | `vampire.zip` | `vampire.zip` | `vampire.zip` |
| [Vega](#vega) | `vega` | `vega.zip` | `vega.zip` | `vega.zip` | `vega.zip` |
| [Solar War](#videopinball) | `solarwar` | `solarwar.zip` | `solarwar.zip` | `solarwar.zip` | `solarwar.zip` |
| [Video Pinball (4 ROMs version)](#videopinball) | `videopina` | `videopina.zip`, `videopin.zip` | `videopin.zip` | `videopina.zip` and `videopin.zip` | `videopina.zip` |
| [Video Pinball](#videopinball) | `videopin` | `videopin.zip` | `videopin.zip` | `videopin.zip` | `videopin.zip` |
| [Vs. Hot Smash](#hotsmash) | `hotsmash` | `hotsmash.zip` | `hotsmash.zip` | `hotsmash.zip` | `hotsmash.zip` |
| [Bomb Bee](#warpwarp) | `bombbee` | `bombbee.zip` | `bombbee.zip` | `bombbee.zip` | `bombbee.zip` |
| [Cutie Q](#warpwarp) | `cutieq` | `cutieq.zip` | `cutieq.zip` | `cutieq.zip` | `cutieq.zip` |
| [Gee Bee (Europe)](#warpwarp) | `geebeeb` | `geebeeb.zip`, `geebee.zip` | `geebee.zip` | `geebeeb.zip` and `geebee.zip` | `geebeeb.zip` |
| [Gee Bee (Japan)](#warpwarp) | `geebee` | `geebee.zip` | `geebee.zip` | `geebee.zip` | `geebee.zip` |
| [Gee Bee (UK)](#warpwarp) | `geebeea` | `geebeea.zip`, `geebee.zip` | `geebee.zip` | `geebeea.zip` | `geebeea.zip` |
| [Gee Bee (US)](#warpwarp) | `geebeeg` | `geebeeg.zip`, `geebee.zip` | `geebee.zip` | `geebeeg.zip` and `geebee.zip` | `geebeeg.zip` |
| [Kaitei Takara Sagashi (Namco license)](#warpwarp) | `kaitein` | `kaitein.zip`, `kaitei.zip` | `kaitei.zip` | `kaitein.zip` | `kaitein.zip` |
| [Kaitei Takara Sagashi](#warpwarp) | `kaitei` | `kaitei.zip` | `kaitei.zip` | `kaitei.zip` | `kaitei.zip` |
| [Navarone](#warpwarp) | `navarone` | `navarone.zip` | `navarone.zip` | `navarone.zip` | `navarone.zip` |
| [SOS](#warpwarp) | `sos` | `sos.zip` | `sos.zip` | `sos.zip` | `sos.zip` |
| [Warp & Warp](#warpwarp) | `warpwarp` | `warpwarp.zip` | `warpwarp.zip` | `warpwarp.zip` | `warpwarp.zip` |
| [Warp Warp (Rock-Ola set 1)](#warpwarp) | `warpwarpr` | `warpwarpr.zip`, `warpwarp.zip` | `warpwarp.zip` | `warpwarpr.zip` | `warpwarpr.zip` |
| [Warp Warp (Rock-Ola set 2)](#warpwarp) | `warpwarpr2` | `warpwarpr2.zip`, `warpwarp.zip` | `warpwarp.zip` | `warpwarpr2.zip` | `warpwarpr2.zip` |
| [Alone Shettle Crew](#wiping) | `shettle` | `shettle.zip` | `shettle.zip` | `shettle.zip` | `shettle.zip` |
| [Fire Battle](#wiping) | `firebatl` | `firebatl.zip` | `firebatl.zip` | `firebatl.zip` | `firebatl.zip` |
| [Rug Rats](#wiping) | `rugrats` | `rugrats.zip`, `wiping.zip` | `wiping.zip` | `rugrats.zip` and `wiping.zip` | `rugrats.zip` |
| [Wiping](#wiping) | `wiping` | `wiping.zip` | `wiping.zip` | `wiping.zip` | `wiping.zip` |

# The files in each zip

<a name="progolf"></a>

## 18 Holes Pro Golf

Core: [ProGolf](ProGolf)

### Files for 18 Holes Pro Golf (set 1) (`progolf`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| g4-m.2a | 4,096 | `8f06ebc0` |
| g3-m.4a | 4,096 | `8101b231` |
| g2-m.6a | 4,096 | `a4a0d8dc` |
| g1-m.8a | 4,096 | `749032eb` |
| g0-m.9a | 4,096 | `8f8b1e8e` |
| g6-m.1b | 4,096 | `0c6fadf5` |
| g7-m.7a | 4,096 | `16b42975` |
| g8-m.9a | 4,096 | `cf3f35da` |
| g9-m.10a | 4,096 | `7712e248` |
| gcm.a14 | 32 | `8259e7db` |
| gbm.k4 | 32 | `1ea3319f` |
| gam.k11 | 32 | `b9665de3` |

### Files for 18 Holes Pro Golf (set 2) (`progolfa`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| g4-m.a3 | 4,096 | `015a08d9` | `progolfa.zip` |
| g3-m.a4 | 4,096 | `c1339da5` | `progolfa.zip` |
| g2-m.a6 | 4,096 | `fafec36e` | `progolfa.zip` |
| g1-m.a8 | 4,096 | `749032eb` | `progolf.zip` |
| g0-m.a9 | 4,096 | `a03c533f` | `progolfa.zip` |
| g6-m.b1 | 4,096 | `0c6fadf5` | `progolf.zip` |
| g7-m.a8 | 4,096 | `16b42975` | `progolf.zip` |
| g8-m.a9 | 4,096 | `cf3f35da` | `progolf.zip` |
| g9-m.a10 | 4,096 | `7712e248` | `progolf.zip` |
| gcm.a14 | 32 | `8259e7db` | `progolf.zip` |
| gbm.k4 | 32 | `1ea3319f` | `progolf.zip` |
| gam.k11 | 32 | `b9665de3` | `progolf.zip` |

<a name="3dbowling"></a>

## 3-D Bowling

Core: [3DBowling](3DBowling)

### Files for 3-D Bowling (`bowl3d`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| b3d.h8 | 1,024 | `be38feeb` |
| b3d.h9 | 1,024 | `4e8acead` |
| b3d.h10 | 1,024 | `16677267` |
| b3d.h11 | 1,024 | `c0f9ac37` |
| b3d.h12 | 1,024 | `80a149d6` |
| b3d.e15 | 1,024 | `4414e24f` |
| b3d.a5 | 1,024 | `4b657f8a` |
| b3d.a13 | 1,024 | `ca7f33b9` |

### Notes

- 3-D Bowling: never dumped: `82s115.a6`, `82s115.c6`, `82s123.r8`.

<a name="jantotsu"></a>

## 4nin-uchi Mahjong Jantotsu

Core: [Jantotsu](Jantotsu)

### Files for 4nin-uchi Mahjong Jantotsu (`jantotsu`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| jat-00.2b | 8,192 | `bed10f86` |
| jat-01.3b | 8,192 | `cc9312e9` |
| jat-02.4b | 8,192 | `292969f1` |
| jat-03.2e | 8,192 | `7452ff63` |
| jat-04.3e | 8,192 | `734e029f` |
| jat-05.4e | 8,192 | `1a725e1a` |
| jat-43.9b | 8,192 | `3c1d843c` |
| jat-42.8b | 8,192 | `3ac3efbf` |
| jat-41.7b | 8,192 | `ce08ed71` |
| jat-40.6b | 8,192 | `2275253e` |
| jat-60.10p | 32 | `65528ae0` |

<a name="alieninvaders"></a>

## Alien Invaders

Core: [AlienInvaders](AlienInvaders)

### Files for Alien Invaders (`alinvade`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| alien28.708 | 1,024 | `de376295` |
| alien29.708 | 1,024 | `20212977` |
| alien30.708 | 1,024 | `734b691c` |
| alien31.708 | 1,024 | `5a70535c` |
| alien32.708 | 1,024 | `332dd234` |
| alien33.708 | 1,024 | `e0d57fc7` |

### Notes

- Alien Invaders: never dumped: `prom`.

<a name="astrofighter"></a>

## Astro Fighter

Core: [AstroFighter](AstroFighter)

### Files for Asterion (`asterion`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| asterion eprom 12.bin | 1,024 | `9ba57987` |
| asterion eprom 11.bin | 1,024 | `8974715e` |
| asterion eprom 10.bin | 1,024 | `354cf432` |
| asterion eprom 9.bin | 1,024 | `4cee0c8b` |
| asterion eprom 5.bin | 1,024 | `9cb477f3` |
| asterion eprom 7.bin | 1,024 | `272de8f1` |
| asterion eprom 6.bin | 1,024 | `ff25acaa` |
| asterion eprom 4.bin | 1,024 | `6edf202d` |
| asterion eprom 8.bin | 1,024 | `47dccb04` |
| asterion eprom 2.bin | 1,024 | `86c6ae5c` |
| asterion eprom 3.bin | 1,024 | `b206deda` |
| asterion eprom 1.bin | 1,024 | `99008e90` |
| sn74s470.bin | 256 | `3bf3ccb0` |
| sn74s472.bin | 512 | `d437a9d8` |

### Files for Astro Battle (set 1) (`abattle`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 10405-b.bin | 1,024 | `9ba57987` |
| 10405-a.bin | 1,024 | `3fbbeeba` |
| 10405-9.bin | 1,024 | `354cf432` |
| 10405-8.bin | 1,024 | `4cee0c8b` |
| 10405-4.bin | 1,024 | `9cb477f3` |
| 10405-6.bin | 1,024 | `272de8f1` |
| 10405-5.bin | 1,024 | `ff25acaa` |
| 10405-3.bin | 1,024 | `6edf202d` |
| 10405-7.bin | 1,024 | `02a35ad9` |
| 10405-1.bin | 1,024 | `c68f6657` |
| 10405-2.bin | 1,024 | `b206deda` |
| 10405-0.bin | 1,024 | `c836a152` |
| 8f-clr.bin | 256 | `3bf3ccb0` |
| 2h-prot.bin | 256 | `a6bdd18c` |

### Files for Astro Battle (set 2) (`abattle2`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 10405-b.bin | 1,024 | `9ba57987` |
| 10405-a.bin | 1,024 | `3fbbeeba` |
| 10405-9.bin | 1,024 | `354cf432` |
| 10405-8.bin | 1,024 | `4cee0c8b` |
| sidam-4.bin | 1,024 | `f6998053` |
| 10405-6.bin | 1,024 | `272de8f1` |
| sidam-5.bin | 1,024 | `6ddd78ff` |
| 10405-3.bin | 1,024 | `6edf202d` |
| 10405-7.bin | 1,024 | `02a35ad9` |
| 10405-1.bin | 1,024 | `c68f6657` |
| 10405-2.bin | 1,024 | `b206deda` |
| 10405-0.bin | 1,024 | `c836a152` |
| 8f-clr.bin | 256 | `3bf3ccb0` |
| 2h-prot.bin | 256 | `a6bdd18c` |

### Files for Astro Combat (encrypted) (`acombat4`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 11.bin | 1,024 | `9ba57987` |
| 10.bin | 1,024 | `22493f2a` |
| 9.bin | 1,024 | `354cf432` |
| 8.bin | 1,024 | `4cee0c8b` |
| 4.bin | 1,024 | `9cb477f3` |
| 6.bin | 1,024 | `272de8f1` |
| 5.bin | 1,024 | `ff25acaa` |
| 3.bin | 1,024 | `6edf202d` |
| 7.bin | 1,024 | `47dccb04` |
| 1.bin | 1,024 | `5874584f` |
| 2.bin | 1,024 | `b206deda` |
| 0.bin | 1,024 | `4d52948a` |
| 8f-clr.bin | 256 | `3bf3ccb0` |
| 74471.cpu | 256 | `a6bdd18c` |

### Files for Astro Combat (newer, CB) (`acombat`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| b.bin | 1,024 | `16ad2bcc` | `acombat.zip` |
| a.bin | 1,024 | `ce8b6e4f` | `acombat.zip` |
| 9.bin | 1,024 | `e0f45b07` | `acombat.zip` |
| 8.bin | 1,024 | `85b96728` | `acombat.zip` |
| 4.bin | 1,024 | `271f90ad` | `acombat.zip` |
| 6.bin | 1,024 | `568efbfe` | `acombat.zip` |
| 5.bin | 1,024 | `1c0b298a` | `acombat.zip` |
| 3.bin | 1,024 | `2938c641` | `acombat.zip` |
| 7.bin | 1,024 | `912c8fe1` | `acombat.zip` |
| 1a | 1,024 | `7193f999` | `acombat.zip` |
| 2a | 1,024 | `3b6ccbbe` | `acombat.zip` |
| 0a | 1,024 | `355da937` | `acombat.zip` |
| astrf.clr | 32 | `61329fd1` | `astrof.zip` |

### Files for Astro Combat (older, PZ) (`acombato`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| b.bin | 1,024 | `16ad2bcc` | `acombato.zip` |
| a.bin | 1,024 | `ce8b6e4f` | `acombato.zip` |
| 9.bin | 1,024 | `e0f45b07` | `acombato.zip` |
| 8.bin | 1,024 | `85b96728` | `acombato.zip` |
| 4.bin | 1,024 | `271f90ad` | `acombato.zip` |
| 6.bin | 1,024 | `568efbfe` | `acombato.zip` |
| 5.bin | 1,024 | `1c0b298a` | `acombato.zip` |
| 3.bin | 1,024 | `2938c641` | `acombato.zip` |
| 7.bin | 1,024 | `912c8fe1` | `acombato.zip` |
| 1a | 1,024 | `7193f999` | `acombato.zip` |
| 2a | 1,024 | `3b6ccbbe` | `acombato.zip` |
| 0 | 1,024 | `c4f3eaad` | `acombato.zip` |
| astrf.clr | 32 | `61329fd1` | `astrof.zip` |

### Files for Astro Combat (unencrypted) (`acombat3`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| l.bin | 1,024 | `41227b16` |
| k.bin | 1,024 | `99043e95` |
| m.bin | 1,024 | `b77b0bdd` |
| n.bin | 1,024 | `d23637f2` |
| d.bin | 1,024 | `7090c077` |
| c.bin | 1,024 | `0101ab24` |
| b.bin | 1,024 | `4b847950` |
| a.bin | 1,024 | `7eb7969b` |
| j.bin | 1,024 | `a7e2b47e` |
| h.bin | 1,024 | `261ca943` |
| f.bin | 1,024 | `6ce39b64` |
| e.bin | 1,024 | `2acae469` |
| 8f-clr.bin | 256 | `3bf3ccb0` |

### Files for Astro Fighter (Famaresa bootleg, set 1) (`astroff`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| b.4a | 1,024 | `18bdc2d9` | `astroff.zip` |
| a.4c | 1,024 | `2344521c` | `astroff.zip` |
| 9.5a | 1,024 | `9bd0e10d` | `astroff.zip` |
| 8.5c | 1,024 | `c00d8f28` | `astroff.zip` |
| 7.4d | 1,024 | `6cd01b9e` | `astroff.zip` |
| 6.4f | 1,024 | `69cd2604` | `astroff.zip` |
| 5.5d | 1,024 | `14a4118f` | `astroff.zip` |
| 4.5f | 1,024 | `0513bc92` | `astroff.zip` |
| 3.4h | 1,024 | `e01713bd` | `astroff.zip` |
| 2.4k | 1,024 | `24ab94d5` | `astroff.zip` |
| 1.5h | 1,024 | `142bbc5d` | `astroff.zip` |
| 0.5k | 1,024 | `c63a9c80` | `astroff.zip` |
| im5610-82s123.2f | 32 | `61329fd1` | `astrof.zip` |

### Files for Astro Fighter (Famaresa bootleg, set 2) (`astroff2`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| b.4a | 1,024 | `18bdc2d9` | `astroff2.zip` |
| a.4c | 1,024 | `2344521c` | `astroff2.zip` |
| 9.5a | 1,024 | `9bd0e10d` | `astroff2.zip` |
| 8r.5c | 1,024 | `06ff0192` | `astroff2.zip` |
| 7.4d | 1,024 | `6cd01b9e` | `astroff2.zip` |
| 6.4f | 1,024 | `69cd2604` | `astroff2.zip` |
| 5.5d | 1,024 | `14a4118f` | `astroff2.zip` |
| 4.5f | 1,024 | `0513bc92` | `astroff2.zip` |
| 3.4h | 1,024 | `e01713bd` | `astroff2.zip` |
| 2.4k | 1,024 | `24ab94d5` | `astroff2.zip` |
| 1.5h | 1,024 | `142bbc5d` | `astroff2.zip` |
| 0.5k | 1,024 | `c63a9c80` | `astroff2.zip` |
| im5610-82s123.2f | 32 | `61329fd1` | `astrof.zip` |

### Files for Astro Fighter (Taito) (`astroft`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| as_19.bin | 2,048 | `fa9e5607` | `astroft.zip` |
| as_18.bin | 2,048 | `1c104d3d` | `astroft.zip` |
| as_17.bin | 2,048 | `20dc4d50` | `astroft.zip` |
| as_16.bin | 2,048 | `4b488aa5` | `astroft.zip` |
| as_15.bin | 2,048 | `47fbe257` | `astroft.zip` |
| as_14.bin | 2,048 | `91476301` | `astroft.zip` |
| 74s288.bin | 32 | `61329fd1` | `astrof.zip` |

### Files for Astro Fighter (set 1) (`astrof`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| afii.6 | 2,048 | `d6cd13a4` |
| afii.5 | 2,048 | `6fd3c4df` |
| afii.4 | 2,048 | `9612dae3` |
| afii.3 | 2,048 | `5a0fef42` |
| afii.2 | 2,048 | `69f8a4fc` |
| afii.1 | 2,048 | `322c09d2` |
| astrf.clr | 32 | `61329fd1` |

### Files for Astro Fighter (set 2) (`astrof2`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| kei2 | 1,024 | `9f0bd355` | `astrof2.zip` |
| keii | 1,024 | `71f229f0` | `astrof2.zip` |
| kei0 | 1,024 | `88114f7c` | `astrof2.zip` |
| af579.08 | 1,024 | `9793c124` | `astrof2.zip` |
| ke8 | 1,024 | `08e44b12` | `astrof2.zip` |
| ke7 | 1,024 | `8a42d62c` | `astrof2.zip` |
| ke6 | 1,024 | `3e9aa743` | `astrof2.zip` |
| ke5 | 1,024 | `712a4557` | `astrof2.zip` |
| ke4 | 1,024 | `ad06f306` | `astrof2.zip` |
| ke3 | 1,024 | `680b91b4` | `astrof2.zip` |
| ke2 | 1,024 | `2c4cab1a` | `astrof2.zip` |
| af583.00 | 1,024 | `f699dda3` | `astrof2.zip` |
| astrf.clr | 32 | `61329fd1` | `astrof.zip` |

### Files for Astro Fighter (set 3) (`astrof3`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| kei2 | 1,024 | `9f0bd355` | `astrof3.zip` |
| keii | 1,024 | `71f229f0` | `astrof3.zip` |
| kei0 | 1,024 | `88114f7c` | `astrof3.zip` |
| ke9 | 1,024 | `29cbaea6` | `astrof3.zip` |
| ke8 | 1,024 | `08e44b12` | `astrof3.zip` |
| ke7 | 1,024 | `8a42d62c` | `astrof3.zip` |
| ke6 | 1,024 | `3e9aa743` | `astrof3.zip` |
| ke5 | 1,024 | `712a4557` | `astrof3.zip` |
| ke4 | 1,024 | `ad06f306` | `astrof3.zip` |
| ke3 | 1,024 | `680b91b4` | `astrof3.zip` |
| ke2 | 1,024 | `2c4cab1a` | `astrof3.zip` |
| kei | 1,024 | `fce4718d` | `astrof3.zip` |
| astrf.clr | 32 | `61329fd1` | `astrof.zip` |

### Files for Astro Fire (`afire`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| b.bin | 1,024 | `16ad2bcc` | `afire.zip` |
| a.bin | 1,024 | `ce8b6e4f` | `afire.zip` |
| 9.bin | 1,024 | `e0f45b07` | `afire.zip` |
| 8.bin | 1,024 | `85b96728` | `afire.zip` |
| 4.bin | 1,024 | `271f90ad` | `afire.zip` |
| 6.bin | 1,024 | `568efbfe` | `afire.zip` |
| 5.bin | 1,024 | `1c0b298a` | `afire.zip` |
| 3.bin | 1,024 | `2938c641` | `afire.zip` |
| 7.bin | 1,024 | `912c8fe1` | `afire.zip` |
| 1.bin | 1,024 | `0ef045d8` | `afire.zip` |
| 2.bin | 1,024 | `d4ea2760` | `afire.zip` |
| 0.bin | 1,024 | `fe695575` | `afire.zip` |
| astrf.clr | 32 | `61329fd1` | `astrof.zip` |

### Files for Saturn: Space Fighter 3D (`satsf3d`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| b8-2.5d | 1,024 | `4f0fc817` |
| b7-1.4e | 1,024 | `6235c388` |
| b6-1.4f | 1,024 | `56735767` |
| b5-2.5e | 1,024 | `0af82ccf` |
| b4-1.5f | 1,024 | `d68b9c7a` |
| b3-1.4h | 1,024 | `cc4ecb1b` |
| b2-1.4k | 1,024 | `84cb830c` |
| b1-1.5h | 1,024 | `53e32287` |
| b0-1.5k | 1,024 | `c79a8346` |
| 709-5.1a (bad dump) | 32 | `61329fd1` |

### Files for Space Fighter Mark II (set 1) (`spfghmk2`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 2708.5e | 1,024 | `cd5f66de` |
| 2708.5d | 1,024 | `385cca72` |
| 2708.5c | 1,024 | `e6eaac70` |
| 2708.4h | 1,024 | `27945183` |
| 2708.4e | 1,024 | `2115e25f` |
| 2708.4d | 1,024 | `b9655874` |
| 2708.4c | 1,024 | `7d67f6b5` |
| 709-5.1a | 32 | `61329fd1` |

### Files for Space Fighter Mark II (set 2) (`spfghmk22`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| 2708mkii.5e | 1,024 | `27d7060d` | `spfghmk22.zip` |
| 2708mkii.5d | 1,024 | `6ccb3b0a` | `spfghmk22.zip` |
| 2708mkii.5c | 1,024 | `68eb0ad5` | `spfghmk22.zip` |
| 2708mkii.4h | 1,024 | `ea8d1f2f` | `spfghmk22.zip` |
| 2708mkii.4e | 1,024 | `6e7f00ae` | `spfghmk22.zip` |
| 2708mkii.4d | 1,024 | `29501dba` | `spfghmk22.zip` |
| 2708mkii.4c | 1,024 | `9bd589a6` | `spfghmk22.zip` |
| 709-5.1a | 32 | `61329fd1` | `spfghmk2.zip` |

### Files for Star Fighter (bootleg of Astro Fighter) (`strfight`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| sf00.bin | 2,048 | `35662bf6` |
| sf01.bin | 2,048 | `535f97bd` |
| sf02.bin | 2,048 | `2146c290` |
| sf03.bin | 2,048 | `53e7ac18` |
| sf04.bin | 2,048 | `059dd113` |
| sf05.bin | 2,048 | `f4669140` |
| mmi6341-1j.12c | 512 | `528034d3` |

### Files for Super Star Battle (`sstarbtl`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| b.bin | 1,024 | `16ad2bcc` | `sstarbtl.zip` |
| a.rom | 1,024 | `5a75891d` | `sstarbtl.zip` |
| 9.rom | 1,024 | `de3f8063` | `sstarbtl.zip` |
| 8.bin | 1,024 | `85b96728` | `sstarbtl.zip` |
| 4.bin | 1,024 | `271f90ad` | `sstarbtl.zip` |
| 6.bin | 1,024 | `568efbfe` | `sstarbtl.zip` |
| 5.rom | 1,024 | `4202b7f8` | `sstarbtl.zip` |
| 3.bin | 1,024 | `2938c641` | `sstarbtl.zip` |
| 7.rom | 1,024 | `76990bf1` | `sstarbtl.zip` |
| 1.rom | 1,024 | `c72dd542` | `sstarbtl.zip` |
| 2a | 1,024 | `3b6ccbbe` | `sstarbtl.zip` |
| 0.rom | 1,024 | `b31ed075` | `sstarbtl.zip` |
| astrf.clr | 32 | `61329fd1` | `astrof.zip` |

### Files for Tomahawk 777 (rev 1) (`tomahawk1`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| l8-1 | 1,024 | `7c911661` | `tomahawk1.zip` |
| l7-1 | 1,024 | `adeffb69` | `tomahawk1.zip` |
| l6-1 | 1,024 | `9116e59d` | `tomahawk1.zip` |
| l5-1 | 1,024 | `01e4c7c4` | `tomahawk1.zip` |
| l4-1 | 1,024 | `d9f69cb0` | `tomahawk1.zip` |
| l3-1 | 1,024 | `7ce7183f` | `tomahawk1.zip` |
| l2-1 | 1,024 | `43fea29d` | `tomahawk1.zip` |
| l1-1 | 1,024 | `f2096ba9` | `tomahawk1.zip` |
| l0-1 | 1,024 | `42edbc28` | `tomahawk1.zip` |
| t777.clr | 32 | `d6a528fd` | `tomahawk.zip` |

### Files for Tomahawk 777 (rev 5) (`tomahawk`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| thawk.l8 | 1,024 | `b01dab4b` |
| thawk.l7 | 1,024 | `3a6549e8` |
| thawk.l6 | 1,024 | `863e47f7` |
| thawk.l5 | 1,024 | `de0183bc` |
| thawk.l4 | 1,024 | `11e9c7ea` |
| thawk.l3 | 1,024 | `ec44d388` |
| thawk.l2 | 1,024 | `dc0a0f54` |
| thawk.l1 | 1,024 | `1d9dab9c` |
| thawk.l0 | 1,024 | `d21a1eba` |
| t777.clr | 32 | `d6a528fd` |

### Notes

- Saturn: Space Fighter 3D: marked in MAME as a bad dump: `709-5.1a`.
- Astro Combat (newer, CB); Astro Combat (older, PZ); Astro Fire; Super Star Battle: 256 bytes come from the game file itself, not from a zip (a plain counting table, for versions without the protection PROM).

<a name="attackufo"></a>

## Attack UFO

Core: [AttackUFO](AttackUFO)

### Files for Attack UFO (`attckufo`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 1 | 1,024 | `b32a36ab` |
| 2 | 1,024 | `35fc8424` |
| 3 | 1,024 | `6341c8c4` |
| 4 | 1,024 | `1ed1d93f` |
| 5 | 1,024 | `3380e0f4` |
| 6 | 1,024 | `8103e031` |
| 7 | 1,024 | `43a41012` |
| 8 | 1,024 | `9ce93eb0` |

<a name="bandit"></a>

## Bandit

Core: [Bandit](Bandit)

### Files for Bandit (US prototype) (`bandit`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 4.4 | 65,536 | `01a29133` |
| 1.1 | 65,536 | `dc61b11f` |
| 5.5 | 65,536 | `7dbfa088` |
| 2.2 | 65,536 | `3e81e138` |
| 6.6 | 65,536 | `b12e33cc` |
| 3.3 | 65,536 | `30bf52cf` |
| 7.7 | 32,768 | `69259ca4` |
| 25.25 | 65,536 | `4047ff81` |
| 26.26 | 65,536 | `3a0a2f1e` |
| 18.18 | 65,536 | `ac38e585` |
| 20.20 | 65,536 | `2194f737` |
| 22.22 | 65,536 | `fcc6cb4d` |
| 24.24 | 65,536 | `aa3c33b6` |
| 29.29 | 65,536 | `32218c8a` |
| 30.30 | 65,536 | `6a5fe9a9` |
| 27.27 | 65,536 | `62970304` |
| 28.28 | 65,536 | `e018459f` |
| 15.15 | 65,536 | `84c03235` |
| 16.16 | 65,536 | `eaa35477` |
| 11.11 | 65,536 | `c9e6b57f` |
| 12.12 | 65,536 | `317f7e4a` |
| 13.13 | 65,536 | `0c063bec` |
| 14.14 | 65,536 | `2ebf06d3` |
| 9.9 | 65,536 | `046f9d58` |
| 10.10 | 65,536 | `3d2d704e` |
| 8.8 | 65,536 | `b0e79b9f` |
| mb7122e_a-2.17e | 1,024 | `a5cda23e` |

### Notes

- Bandit (US prototype): in the MAME zip but not used by the core: `hb31.9a`, `mb7116e_a-1.12c`.

<a name="beaminvader"></a>

## Beam Invader / Dora-chan

Core: [BeamInvader](BeamInvader)

### Files for Beam Invader (`beaminv`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 0a | 1,024 | `17503086` |
| 1a | 1,024 | `aa9e1666` |
| 2a | 1,024 | `ebaa2fc8` |
| 3a | 1,024 | `4f62c2e6` |
| 4a | 1,024 | `3eebf757` |
| 5a | 1,024 | `ec08bc1f` |

### Files for CTA Invader (`ctainv`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 0.bin | 1,024 | `363cd088` |
| 1.bin | 1,024 | `04057d07` |
| 2.bin | 1,024 | `569a3fe9` |
| 3.bin | 1,024 | `772db93e` |
| 4.bin | 1,024 | `c9f671d9` |
| 5.bin | 1,024 | `a028342f` |
| 6.bin | 1,024 | `06dcb63c` |

### Files for Dora-chan (Japan) (`dorachan`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| c1.e1 | 1,024 | `29d66a96` |
| d2.e2 | 1,024 | `144b6cd1` |
| d3.e3 | 1,024 | `a9a1bed7` |
| d4.e5 | 1,024 | `099ddf4b` |
| c5.e6 | 1,024 | `49449dab` |
| d6.e7 | 1,024 | `5e409680` |
| c7.e8 | 1,024 | `b331a5ff` |
| d8.rom | 1,024 | `5fe1e731` |
| d9.rom | 1,024 | `338881a8` |
| d10.rom | 1,024 | `f8c59517` |
| d11.rom | 1,024 | `c2e0f066` |
| d12.rom | 1,024 | `275e5dc1` |
| d13.rom | 1,024 | `24ccfcf9` |
| d14.rom | 1,024 | `c0d3ee84` |

### Files for Pacom Invader (set 1) (`pacominv`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| rom_0 | 1,024 | `67e100dd` |
| rom_1 | 1,024 | `442bbe98` |
| rom_2 | 1,024 | `5d5d2f68` |
| rom_3 | 1,024 | `527906b8` |
| rom_4 | 1,024 | `920bb3f0` |
| rom_5 | 1,024 | `3f6980e4` |

### Files for Pacom Invader (set 2) (`pacominva`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 0.bin | 1,024 | `67e100dd` |
| 1.bin | 1,024 | `442bbe98` |
| 2.bin | 1,024 | `5d5d2f68` |
| 3.bin | 1,024 | `527906b8` |
| 4.bin | 1,024 | `920bb3f0` |
| 5.bin | 1,024 | `72972e81` |

### Files for World Invader (`worldinv`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| 0.e1 | 1,024 | `f42045ab` | `worldinv.zip` |
| 1.e2 | 1,024 | `c0a20b43` | `worldinv.zip` |
| 2.e3 | 1,024 | `f0517aa5` | `worldinv.zip` |
| 3.e5 | 1,024 | `07e32db9` | `worldinv.zip` |
| 4.e6 | 1,024 | `3eebf757` | `beaminv.zip` |
| 5.e7 | 1,024 | `1c4f4ef6` | `worldinv.zip` |

<a name="blackholeefg"></a>

## Black Hole (EFG Sanremo)

Core: [BlackHoleEFG](BlackHoleEFG)

### Files for Black Hole (EFG Sanremo) (`blackhol`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 1.1 | 2,048 | `2a3d9d68` |
| 2.2 | 2,048 | `8c680f5b` |
| 3.3 | 2,048 | `57d9f35e` |
| 4.4 | 2,048 | `0c9a1ec7` |
| 5.5 | 2,048 | `b4bfe5ce` |
| 6.6 | 2,048 | `14c185ea` |
| 9 | 2,048 | `bc38b467` |
| 10 | 2,048 | `3374c6b2` |
| 11 | 2,048 | `354fd3d2` |

<a name="blockfever"></a>

## Block Fever

Core: [BlockFever](BlockFever)

### Files for Block Fever (`blockfvr`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| d1_.4 | 1,024 | `c3efd8e7` |
| c1_.3 | 1,024 | `c0540779` |
| b1_.2 | 1,024 | `8ba0436d` |
| a1_.1 | 1,024 | `e6de8867` |
| mr005.9 | 512 | `0b2f27a5` |
| mr006.20 | 512 | `eadec4c5` |

<a name="carjamboree"></a>

## Car Jamboree

Core: [CarJamboree](CarJamboree)

### Files for Car Jamboree (`carjmbre`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| c1 | 4,096 | `62b21739` |
| c2 | 4,096 | `9ab1a0fa` |
| c3 | 4,096 | `bb29e100` |
| c4 | 4,096 | `c63d8f97` |
| c5 | 4,096 | `4d593942` |
| c6 | 4,096 | `fb576963` |
| c7 | 4,096 | `2b8c4511` |
| c8 | 4,096 | `51cc22a7` |
| c15 | 4,096 | `7d7779d1` |
| c10 | 4,096 | `75ddbe56` |
| c9 | 4,096 | `2accb821` |
| c11 | 4,096 | `d90cd126` |
| c12 | 4,096 | `b3bb39d7` |
| c13 | 4,096 | `3004010b` |
| c14 | 4,096 | `fb5f0d31` |
| c.d19 | 32 | `220bceeb` |
| c.d18 | 32 | `7b9ed1b0` |

<a name="catandmouse"></a>

## Cat and Mouse

Core: [CatAndMouse](CatAndMouse)

### Files for Cat and Mouse (type 01 program) (`catnmousa`)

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

### Files for Cat and Mouse (type 02 program) (`catnmous`)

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

### Notes

- Cat and Mouse (type 01 program): marked in MAME as a bad dump: `cnm_82s100.10m`.

<a name="championshipbowling"></a>

## Championship Bowling

Core: [ChampionshipBowling](ChampionshipBowling)

### Files for Championship Bowling (location test) (`champbwla`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| ab_v1.12.u1 | 65,536 | `98db1145` | `champbwla.zip` |
| ab001007.u22 | 131,072 | `1ee9f6b1` | `champbwl.zip` |
| ab001006.u15 | 131,072 | `37baf753` | `champbwl.zip` |
| ab001005.u9 | 131,072 | `b80a9ed6` | `champbwl.zip` |
| ab001004.u7 | 131,072 | `584477b1` | `champbwl.zip` |
| ab001008.u26 | 512 | `30ac8d48` | `champbwl.zip` |
| ab001009.u27 | 512 | `3bbd4bcd` | `champbwl.zip` |
| ab002002.2-2 | 262,144 | `42ebe997` | `champbwl.zip` |
| ab003002.3-2 | 262,144 | `7ede8f28` | `champbwl.zip` |
| ab002003.2-3 | 262,144 | `3051b8c3` | `champbwl.zip` |
| ab003003.3-3 | 262,144 | `ad40ad10` | `champbwl.zip` |
| champbwla.nv | 2,048 | `b8b1a40d` | `champbwla.zip` |

### Files for Championship Bowling (`champbwl`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| ab001001.u1 | 65,536 | `6c6f7675` |
| ab001007.u22 | 131,072 | `1ee9f6b1` |
| ab001006.u15 | 131,072 | `37baf753` |
| ab001005.u9 | 131,072 | `b80a9ed6` |
| ab001004.u7 | 131,072 | `584477b1` |
| ab001008.u26 | 512 | `30ac8d48` |
| ab001009.u27 | 512 | `3bbd4bcd` |
| ab002002.2-2 | 262,144 | `42ebe997` |
| ab003002.3-2 | 262,144 | `7ede8f28` |
| ab002003.2-3 | 262,144 | `3051b8c3` |
| ab003003.3-3 | 262,144 | `ad40ad10` |
| champbwl.nv | 2,048 | `1d46aa8e` |

<a name="chanbara"></a>

## Chanbara

Core: [Chanbara](Chanbara)

### Files for Chanbara (Japan) (`chanbara`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| cp01.16c | 16,384 | `a0c3c24c` |
| cp00-2.17c | 16,384 | `a045e463` |
| cp02.14c | 32,768 | `c2b66cea` |
| cp12.17h | 8,192 | `b87b96de` |
| cp13.15h | 16,384 | `2dc38c3d` |
| cp14.13h | 8,192 | `d31db368` |
| cp05.9c | 16,384 | `df2dc3cb` |
| cp04.10c | 16,384 | `f7dce87b` |
| cp03.12c | 16,384 | `dea247fb` |
| cp08.5c | 16,384 | `4cf35192` |
| cp07.6c | 16,384 | `0e3727f2` |
| cp06.7c | 16,384 | `2f337c08` |
| cp11.1c | 16,384 | `33e6160a` |
| cp10.2c | 16,384 | `bfa324c0` |
| cp09.4c | 16,384 | `3f58b647` |
| cp17.4k | 256 | `cf03706e` |
| cp16.5k | 256 | `5fedc8ba` |
| cp15.6k | 256 | `655936eb` |

<a name="chickenfarm"></a>

## Chicken Farm

Core: [ChickenFarm](ChickenFarm)

### Files for Chicken Farm (Version 2.0) (`cfarm`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| cf-v2-vc8.bin | 524,288 | `93bcf145` |
| cf-v2-vc9.bin | 524,288 | `954421f9` |
| cf-gr1.bin | 1,048,576 | `2241a06e` |
| cf-gr2.bin | 1,048,576 | `31182263` |
| cf-gr4.bin | 1,048,576 | `0883a6f2` |
| cf-gr3.bin | 1,048,576 | `572f45d6` |
| cf-gr6.bin | 1,048,576 | `8709a62c` |
| cf-gr5.bin | 1,048,576 | `6de18621` |
| cf-s-u20.bin | 524,288 | `715a12dd` |
| cf-s-u21.bin | 524,288 | `bc27e3d5` |
| cf-s-u18.bin | 524,288 | `63984658` |

### Notes

- Chicken Farm (Version 2.0): in the MAME zip but not used by the core: `vc-12.jed`, `vc-16.jed`, `vc-22.jed`, `vc-23.jed`, `vc-24.jed`.

<a name="chinesehero"></a>

## Chinese Hero / Dynamic Ski

Core: [ChineseHero](ChineseHero)

### Files for Chinese Hero (older, set 1) (`chinhero2`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| 1.128 | 16,384 | `68e247aa` | `chinhero2.zip` |
| 2.128 | 16,384 | `0346d8c9` | `chinhero2.zip` |
| 3.128 | 16,384 | `a78b8d78` | `chinhero2.zip` |
| 4.128 | 16,384 | `6ab2e836` | `chinhero2.zip` |
| 5.128 | 16,384 | `4e4f3f92` | `chinhero2.zip` |
| ic49.10 | 8,192 | `8c0e43d1` | `chinhero.zip` |
| ic21.11 | 8,192 | `3a37fb45` | `chinhero.zip` |
| ic22.12 | 8,192 | `bc21c002` | `chinhero.zip` |
| ic114.18 | 8,192 | `fc4183a8` | `chinhero.zip` |
| ic113.17 | 8,192 | `d713d7fe` | `chinhero.zip` |
| ic99.13 | 8,192 | `a8e2a3f4` | `chinhero.zip` |
| ic112.16 | 8,192 | `dd5170ca` | `chinhero.zip` |
| ic111.15 | 8,192 | `20f6052e` | `chinhero.zip` |
| ic110.14 | 8,192 | `9bc2d568` | `chinhero.zip` |
| v_ic36_r | 256 | `16ae1692` | `chinhero.zip` |
| v_ic35_g | 256 | `b3d0a074` | `chinhero.zip` |
| v_ic27_b | 256 | `353a2d11` | `chinhero.zip` |
| v_ic28_m | 256 | `7ca273c1` | `chinhero.zip` |
| v_ic69 | 512 | `410d6f86` | `chinhero.zip` |
| v_ic108 | 512 | `d33c02ae` | `chinhero.zip` |
| v_ic12 | 256 | `0de07e89` | `chinhero.zip` |
| v_ic15_p | 256 | `7e0a0581` | `chinhero.zip` |

### Files for Chinese Hero (older, set 2) (`chinhero3`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| 1-11-22.ic2 | 16,384 | `9b24f886` | `chinhero3.zip` |
| 2-11-22.ic3 | 16,384 | `39c66686` | `chinhero3.zip` |
| 3-11-22.ic4 | 8,192 | `2d51135e` | `chinhero3.zip` |
| 4-11-22.ic31 | 16,384 | `6ab2e836` | `chinhero3.zip` |
| 5.128 | 16,384 | `4e4f3f92` | `chinhero3.zip` |
| ic49.10 | 8,192 | `8c0e43d1` | `chinhero.zip` |
| ic21.11 | 8,192 | `3a37fb45` | `chinhero.zip` |
| ic22.12 | 8,192 | `bc21c002` | `chinhero.zip` |
| ic114.18 | 8,192 | `fc4183a8` | `chinhero.zip` |
| ic113.17 | 8,192 | `d713d7fe` | `chinhero.zip` |
| ic99.13 | 8,192 | `a8e2a3f4` | `chinhero.zip` |
| ic112.16 | 8,192 | `dd5170ca` | `chinhero.zip` |
| ic111.15 | 8,192 | `20f6052e` | `chinhero.zip` |
| ic110.14 | 8,192 | `9bc2d568` | `chinhero.zip` |
| v_ic36_r | 256 | `16ae1692` | `chinhero.zip` |
| v_ic35_g | 256 | `b3d0a074` | `chinhero.zip` |
| v_ic27_b | 256 | `353a2d11` | `chinhero.zip` |
| v_ic28_m | 256 | `7ca273c1` | `chinhero.zip` |
| v_ic69 | 512 | `410d6f86` | `chinhero.zip` |
| v_ic108 | 512 | `d33c02ae` | `chinhero.zip` |
| v_ic12 | 256 | `0de07e89` | `chinhero.zip` |
| v_ic15_p | 256 | `7e0a0581` | `chinhero.zip` |

### Files for Chinese Hero (`chinhero`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| ic2.1 | 8,192 | `8974bac4` |
| ic3.2 | 8,192 | `9b7a02fe` |
| ic4.3 | 8,192 | `e86d4195` |
| ic5.4 | 8,192 | `2b629d2c` |
| ic6.5 | 8,192 | `35bf4a4f` |
| ic31.6 | 8,192 | `7c56927b` |
| ic32.7 | 8,192 | `d67b8045` |
| ic47.8 | 8,192 | `3c396062` |
| ic48.9 | 8,192 | `b14f2bab` |
| ic49.10 | 8,192 | `8c0e43d1` |
| ic21.11 | 8,192 | `3a37fb45` |
| ic22.12 | 8,192 | `bc21c002` |
| ic114.18 | 8,192 | `fc4183a8` |
| ic113.17 | 8,192 | `d713d7fe` |
| ic99.13 | 8,192 | `a8e2a3f4` |
| ic112.16 | 8,192 | `dd5170ca` |
| ic111.15 | 8,192 | `20f6052e` |
| ic110.14 | 8,192 | `9bc2d568` |
| v_ic36_r | 256 | `16ae1692` |
| v_ic35_g | 256 | `b3d0a074` |
| v_ic27_b | 256 | `353a2d11` |
| v_ic28_m | 256 | `7ca273c1` |
| v_ic69 | 512 | `410d6f86` |
| v_ic108 | 512 | `d33c02ae` |
| v_ic12 | 256 | `0de07e89` |
| v_ic15_p | 256 | `7e0a0581` |

### Files for Chinese Heroe (Taito) (`chinherot`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| chtaito1.bin | 16,384 | `2bd64de0` | `chinherot.zip` |
| chtaito2.bin | 16,384 | `8fd04da9` | `chinherot.zip` |
| chtaito3.bin | 8,192 | `cd6908e7` | `chinherot.zip` |
| chtaito4.bin | 16,384 | `2a012614` | `chinherot.zip` |
| chtaito5.bin | 16,384 | `4e4f3f92` | `chinherot.zip` |
| chtaito6.bin | 8,192 | `8c0e43d1` | `chinhero.zip` |
| chtaito11.bin | 8,192 | `3a37fb45` | `chinhero.zip` |
| chtaito12.bin | 8,192 | `bc21c002` | `chinhero.zip` |
| chtaito18.bin | 8,192 | `fc4183a8` | `chinhero.zip` |
| chtaito17.bin | 8,192 | `d713d7fe` | `chinhero.zip` |
| chtaito13.bin | 8,192 | `a8e2a3f4` | `chinhero.zip` |
| chtaito16.bin | 8,192 | `dd5170ca` | `chinhero.zip` |
| chtaito15.bin | 8,192 | `20f6052e` | `chinhero.zip` |
| chtaito14.bin | 8,192 | `9bc2d568` | `chinhero.zip` |
| v_ic36_r | 256 | `16ae1692` | `chinhero.zip` |
| v_ic35_g | 256 | `b3d0a074` | `chinhero.zip` |
| v_ic27_b | 256 | `353a2d11` | `chinhero.zip` |
| v_ic28_m | 256 | `7ca273c1` | `chinhero.zip` |
| v_ic69 | 512 | `410d6f86` | `chinhero.zip` |
| v_ic108 | 512 | `d33c02ae` | `chinhero.zip` |
| v_ic12 | 256 | `0de07e89` | `chinhero.zip` |
| v_ic15_p | 256 | `7e0a0581` | `chinhero.zip` |

### Files for Dynamic Ski (`dynamski`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| dynski.1 | 4,096 | `30191160` |
| dynski.2 | 4,096 | `5e08a0b0` |
| dynski.3 | 4,096 | `29cfd740` |
| dynski.4 | 4,096 | `e1d47776` |
| dynski.5 | 4,096 | `e39aba1b` |
| dynski.6 | 4,096 | `95780608` |
| dynski.7 | 4,096 | `b88d328b` |
| dynski.8 | 4,096 | `8db5e691` |
| dynski8.3e | 8,192 | `32c354dc` |
| dynski9.2e | 8,192 | `80a6290c` |
| dynski5.14b | 8,192 | `aa4ac6e2` |
| dynski6.15b | 8,192 | `47e76886` |
| dynski7.14d | 8,192 | `a153dfa9` |
| dynskic.15g | 32 | `9333a5e4` |
| dynskic.15f | 32 | `3869514b` |
| dynski.4g | 256 | `761fe465` |
| dynski.11e | 256 | `e625aa09` |

### Notes

- Chinese Hero (older, set 1); Chinese Hero (older, set 2); Chinese Hero; Chinese Heroe (Taito): in the MAME zip but not used by the core: `v_ic8`, `ic8`, `ic22`, `ic42`.

<a name="cosmicchasm"></a>

## Cosmic Chasm

Core: [CosmicChasm](CosmicChasm)

### Files for Cosmic Chasm (set 1) (`cchasm`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| chasm.u4 | 4,096 | `19244f25` |
| chasm.u12 | 4,096 | `5d702c7d` |
| chasm.u8 | 4,096 | `56a7ce8a` |
| chasm.u16 | 4,096 | `2e192db0` |
| chasm.u3 | 4,096 | `9c71c600` |
| chasm.u11 | 4,096 | `a4eb59a5` |
| chasm.u7 | 4,096 | `8308dd6e` |
| chasm.u15 | 4,096 | `9d3abf97` |
| u2 | 4,096 | `4e076ae7` |
| u10 | 4,096 | `cc9e19ca` |
| chasm.u6 | 4,096 | `a96525d2` |
| chasm.u14 | 4,096 | `8e426628` |
| u1 | 4,096 | `88b71027` |
| chasm.u9 | 4,096 | `d90c9773` |
| chasm.u5 | 4,096 | `e4a58b7d` |
| chasm.u13 | 4,096 | `877e849c` |
| 2732.bin | 4,096 | `715adc4a` |

### Files for Cosmic Chasm (set 2) (`cchasm1`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| chasm.u4 | 4,096 | `19244f25` | `cchasm.zip` |
| chasm.u12 | 4,096 | `5d702c7d` | `cchasm.zip` |
| chasm.u8 | 4,096 | `56a7ce8a` | `cchasm.zip` |
| chasm.u16 | 4,096 | `2e192db0` | `cchasm.zip` |
| chasm.u3 | 4,096 | `9c71c600` | `cchasm.zip` |
| chasm.u11 | 4,096 | `a4eb59a5` | `cchasm.zip` |
| chasm.u7 | 4,096 | `8308dd6e` | `cchasm.zip` |
| chasm.u15 | 4,096 | `9d3abf97` | `cchasm.zip` |
| chasm.u2 | 4,096 | `008b26ef` | `cchasm1.zip` |
| chasm.u10 | 4,096 | `c2c532a3` | `cchasm1.zip` |
| chasm.u6 | 4,096 | `a96525d2` | `cchasm.zip` |
| chasm.u14 | 4,096 | `8e426628` | `cchasm.zip` |
| chasm.u1 | 4,096 | `e02293f8` | `cchasm1.zip` |
| chasm.u9 | 4,096 | `d90c9773` | `cchasm.zip` |
| chasm.u5 | 4,096 | `e4a58b7d` | `cchasm.zip` |
| chasm.u13 | 4,096 | `877e849c` | `cchasm.zip` |
| 2732.bin | 4,096 | `715adc4a` | `cchasm.zip` |

### Notes

- Cosmic Chasm (set 1): in the MAME zip but not used by the core: `pal12l6.u76`, `pal12l6.u77`.

<a name="countersteer"></a>

## Counter Steer

Core: [CounterSteer](CounterSteer)

### Files for Counter Steer (Japan) (`cntsteer`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| by02 | 16,384 | `b6fdd7fd` |
| by01 | 16,384 | `932423a5` |
| by12 | 16,384 | `278e7fed` |
| by11 | 16,384 | `00624e34` |
| by10 | 16,384 | `9227a9ce` |
| by00 | 8,192 | `740e4896` |
| by09 | 8,192 | `273eddae` |
| by03 | 16,384 | `d9537d33` |
| by04 | 16,384 | `4f4e9d6f` |
| by05 | 16,384 | `592481a7` |
| by06 | 16,384 | `9366e9d5` |
| by07 | 16,384 | `8321e332` |
| by08 | 16,384 | `a24bcfef` |
| by13 | 16,384 | `d38e94fd` |
| by15 | 16,384 | `b0c9de83` |
| by17 | 16,384 | `8aff285f` |
| by19 | 16,384 | `7eff6d02` |
| by14 | 8,192 | `4db6c146` |
| by16 | 8,192 | `adede1e6` |
| by18 | 8,192 | `1e9ce047` |
| by20 | 8,192 | `e2198c9e` |
| by21.j4 | 256 | `10e2cab4` |
| by22.j5 | 256 | `8676ad80` |
| by23.j6 | 256 | `08dfd511` |

<a name="dai3wakusei"></a>

## Dai 3 Wakusei / Warp-1 / Runaway

Core: [Dai3Wakusei](Dai3Wakusei)

### Files for Dai 3 Wakusei (Japan) (`dai3wksi`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| tvg_13.6 | 2,048 | `8e8b40b1` |
| tvg_14.7 | 2,048 | `d48cbabe` |
| tvg_15.8 | 2,048 | `cf44bd60` |
| tvg_16.9 | 1,024 | `ae723f56` |

### Files for Runaway (Sun Electronics, Japan) (`runaways`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| gf10 | 2,048 | `3d8ace0a` |
| gf11 | 2,048 | `a67b889f` |
| gf12 | 2,048 | `10350c4c` |

### Files for Warp-1 (Japan, Taito license) (`warp1t`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| tvg_23.6 | 2,048 | `2025a316` | `warp1t.zip` |
| tvg_24.7 | 2,048 | `6cca323d` | `warp1.zip` |
| tvg_25.8 | 2,048 | `5aa6eb1e` | `warp1.zip` |
| tvg_26.9 | 1,024 | `6bf25327` | `warp1t.zip` |

### Files for Warp-1 (Japan, bootleg) (`warp1bl`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 0 | 1,024 | `d4383a9a` |
| 1 | 1,024 | `6005eddc` |
| 2 | 1,024 | `76ea7ebc` |
| 3 | 1,024 | `0c34ef33` |
| 4 | 1,024 | `41ffad36` |
| 5 | 1,024 | `f67a1e1d` |
| 6 | 1,024 | `44e9327f` |

### Files for Warp-1 (Japan) (`warp1`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| tvg_23.6 | 2,048 | `c956b3a8` |
| tvg_24.7 | 2,048 | `6cca323d` |
| tvg_25.8 | 2,048 | `5aa6eb1e` |
| tvg_26.9 | 1,024 | `840c1a75` |

<a name="daifugo"></a>

## Dai-Fugo

Core: [Daifugo](Daifugo)

### Files for Daifugo (Japan) (`daifugo`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| ca2_1.1c | 8,192 | `cef063a1` |
| ca2_2.1d | 8,192 | `29e17bb9` |
| ca2_3.1e | 8,192 | `570dc665` |
| ca2_4.1h | 4,096 | `85a1707c` |
| ca1_5.7c | 8,192 | `36f08de2` |
| ca1_6.7d | 8,192 | `c70b8f3d` |
| ca1_7.7e | 8,192 | `12a6ba09` |
| tbp18s030.7l | 32 | `bd674823` |
| tbp24s10.6k | 256 | `6bd28c7a` |

### Notes

- Daifugo (Japan): in the MAME zip but not used by the core: `iomcu.bin`.

<a name="darwin4078"></a>

## Darwin 4078

Core: [Darwin4078](Darwin4078)

### Files for Darwin 4078 (Japan) (`darwin`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| darw_04.rom | 16,384 | `0eabf21c` |
| darw_05.rom | 32,768 | `e771f864` |
| darw_07.rom | 32,768 | `97ac052c` |
| darw_06.rom | 32,768 | `2a9fb208` |
| darw_09.rom | 8,192 | `067b4cf5` |
| darw_03.rom | 32,768 | `57d0350d` |
| darw_02.rom | 32,768 | `559a71ab` |
| darw_01.rom | 32,768 | `15a16973` |
| darw_10.rom | 32,768 | `487a014c` |
| darw_11.rom | 32,768 | `548ce2d1` |
| darw_12.rom | 32,768 | `faba5fef` |
| df.12 | 256 | `89b952ef` |
| df.13 | 256 | `d595e91d` |
| darw_08.rom | 32,768 | `6b580d58` |

### Notes

- Darwin 4078 (Japan): in the MAME zip but not used by the core: `1-pal16r4pc.bin`, `2-pal16r4pc.bin`, `3-pal16r4pc.bin`.

<a name="cedarmagnet"></a>

## A Day In Space / War Mission

Core: [CedarMagnet](CedarMagnet)

**BIOS and chip files:** `cedmag.zip` with `magnet-master-vid-e03.bin` (8,192 bytes, CRC `86c4a4f0`)

### Files for A Day In Space (31/03/87) (`mag_day`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| magnet-master-vid-e03.bin | 8,192 | `86c4a4f0` |
| adayinspace 31_3_87.img | 983,040 | `bc65302d` |

### Files for War Mission (WM 09/04/87) (`mag_wara`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| magnet-master-vid-e03.bin | 8,192 | `86c4a4f0` |
| war mission wm 9_4_87.img | 983,040 | `6296ea6f` |

### Files for War Mission (WM 04/06/87) (`mag_war`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| magnet-master-vid-e03.bin | 8,192 | `86c4a4f0` |
| war mission wm 4_6_87.img | 983,040 | `7c813520` |

<a name="dday"></a>

## D-Day (Jaleco)

Core: [DDay](DDay)

### Files for D-Day (Jaleco, set 1) (`ddayjlc`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 1 | 8,192 | `dbfb8772` |
| 2 | 8,192 | `f40ea53e` |
| 3 | 8,192 | `0780ef60` |
| 4 | 8,192 | `75991a24` |
| 11 | 8,192 | `fe4de019` |
| 16 | 8,192 | `a167fe9a` |
| 17 | 8,192 | `13ffe662` |
| 18 | 8,192 | `debe6531` |
| 19 | 8,192 | `5816f947` |
| 14 | 4,096 | `2c0e9bbe` |
| 15 | 4,096 | `a6eeaa50` |
| 12 | 4,096 | `7f7afe80` |
| 13 | 4,096 | `f169b93f` |
| 5 | 8,192 | `299b05f2` |
| 6 | 8,192 | `38ae2616` |
| 7 | 8,192 | `4210f6ef` |
| 8 | 8,192 | `91a32130` |
| 9 | 8,192 | `ccb82f09` |
| 10 | 8,192 | `5452aba1` |
| 4l.bin | 256 | `2c3fa534` |
| 5p.bin | 256 | `4fd96b26` |
| 4m.bin | 256 | `e0ab9a8f` |
| 5n.bin | 256 | `61d85970` |
| 3l.bin | 256 | `da6fe846` |

### Files for D-Day (Jaleco, set 2) (`ddayjlca`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| 1a | 8,192 | `d8e4f3d4` | `ddayjlca.zip` |
| 2 | 8,192 | `f40ea53e` | `ddayjlc.zip` |
| 3 | 8,192 | `0780ef60` | `ddayjlc.zip` |
| 4 | 8,192 | `75991a24` | `ddayjlc.zip` |
| 11 | 8,192 | `fe4de019` | `ddayjlc.zip` |
| 16 | 8,192 | `a167fe9a` | `ddayjlc.zip` |
| 17 | 8,192 | `13ffe662` | `ddayjlc.zip` |
| 18 | 8,192 | `debe6531` | `ddayjlc.zip` |
| 19 | 8,192 | `5816f947` | `ddayjlc.zip` |
| 14 | 4,096 | `2c0e9bbe` | `ddayjlc.zip` |
| 15 | 4,096 | `a6eeaa50` | `ddayjlc.zip` |
| 12 | 4,096 | `7f7afe80` | `ddayjlc.zip` |
| 13 | 4,096 | `f169b93f` | `ddayjlc.zip` |
| 5 | 8,192 | `299b05f2` | `ddayjlc.zip` |
| 6 | 8,192 | `38ae2616` | `ddayjlc.zip` |
| 7 | 8,192 | `4210f6ef` | `ddayjlc.zip` |
| 8 | 8,192 | `91a32130` | `ddayjlc.zip` |
| 9 | 8,192 | `ccb82f09` | `ddayjlc.zip` |
| 10 | 8,192 | `5452aba1` | `ddayjlc.zip` |
| 4l.bin | 256 | `2c3fa534` | `ddayjlc.zip` |
| 5p.bin | 256 | `4fd96b26` | `ddayjlc.zip` |
| 4m.bin | 256 | `e0ab9a8f` | `ddayjlc.zip` |
| 5n.bin | 256 | `61d85970` | `ddayjlc.zip` |
| 3l.bin | 256 | `da6fe846` | `ddayjlc.zip` |

<a name="thedeep"></a>

## The Deep / Run Deep

Core: [TheDeep](TheDeep)

### Files for Run Deep (`rundeep`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| 3 | 32,768 | `c9c9e194` | `rundeep.zip` |
| 9 | 65,536 | `931f4e67` | `rundeep.zip` |
| dp-12.rom | 32,768 | `c4e848c4` | `thedeep.zip` |
| dp-14 | 4,096 | `0b886dad` | `thedeep.zip` |
| dp-08.rom | 65,536 | `c5624f6b` | `thedeep.zip` |
| dp-07.rom | 65,536 | `c76768c1` | `thedeep.zip` |
| dp-06.rom | 65,536 | `98adea78` | `thedeep.zip` |
| dp-05.rom | 65,536 | `76ea7dd1` | `thedeep.zip` |
| dp-03.rom | 65,536 | `6bf5d819` | `thedeep.zip` |
| dp-01.rom | 65,536 | `e56be2fe` | `thedeep.zip` |
| dp-04.rom | 65,536 | `4db02c3c` | `thedeep.zip` |
| dp-02.rom | 65,536 | `1add423b` | `thedeep.zip` |
| 11 | 16,384 | `5d29e4b9` | `rundeep.zip` |
| fi-2 | 512 | `f305c8d5` | `thedeep.zip` |
| fi-3 | 512 | `f61a9686` | `thedeep.zip` |

### Files for The Deep (Japan) (`thedeep`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| dp-10.rom | 32,768 | `7480b7a5` |
| dp-09.rom | 65,536 | `c630aece` |
| dp-12.rom | 32,768 | `c4e848c4` |
| dp-14 | 4,096 | `0b886dad` |
| dp-08.rom | 65,536 | `c5624f6b` |
| dp-07.rom | 65,536 | `c76768c1` |
| dp-06.rom | 65,536 | `98adea78` |
| dp-05.rom | 65,536 | `76ea7dd1` |
| dp-03.rom | 65,536 | `6bf5d819` |
| dp-01.rom | 65,536 | `e56be2fe` |
| dp-04.rom | 65,536 | `4db02c3c` |
| dp-02.rom | 65,536 | `1add423b` |
| dp-11.rom | 16,384 | `196e23d1` |
| fi-2 | 512 | `f305c8d5` |
| fi-3 | 512 | `f61a9686` |

### Notes

- Run Deep; The Deep (Japan): in the MAME zip but not used by the core: `fi-1`.

<a name="discoboy"></a>

## Disco Boy / DJ Girl

Core: [DiscoBoy](DiscoBoy)

### Files for DJ Girl (Promat license) (`djgirl`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| djgirl.u2 | 65,536 | `95912ee3` | `djgirl.zip` |
| djgirl.u18 | 131,072 | `05f0daaf` | `djgirl.zip` |
| djgirl.u28 | 65,536 | `7c2ed174` | `discoboy.zip` |
| djgirl.u45 | 65,536 | `c266c6df` | `discoboy.zip` |
| djgirl.u94 | 65,536 | `c436f1e5` | `djgirl.zip` |
| djgirl.u124 | 262,144 | `0b0bf653` | `djgirl.zip` |
| djgirl.u95 | 65,536 | `ddea540e` | `djgirl.zip` |
| djgirl.u125 | 262,144 | `fcac2cb8` | `djgirl.zip` |
| djgirl.u80 | 65,536 | `74f18c8b` | `djgirl.zip` |
| djgirl.u81 | 65,536 | `077ccd1c` | `djgirl.zip` |
| djgirl.u78 | 65,536 | `746bcf74` | `djgirl.zip` |
| djgirl.u79 | 65,536 | `a17e04f8` | `djgirl.zip` |
| djgirl.u50 | 262,144 | `02a52a90` | `djgirl.zip` |
| djgirl.u5 | 262,144 | `39abacac` | `djgirl.zip` |
| djgirl.u46 | 262,144 | `3853d794` | `djgirl.zip` |
| djgirl.u49 | 262,144 | `b3f580c5` | `djgirl.zip` |

### Files for Disco Boy (Promat license) (`discoboyp`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| discob.u2 | 65,536 | `7f07afd1` | `discoboyp.zip` |
| discob.u18 | 131,072 | `05f0daaf` | `discoboyp.zip` |
| discob.u28 | 65,536 | `7c2ed174` | `discoboy.zip` |
| discob.u45 | 65,536 | `c266c6df` | `discoboy.zip` |
| discob.u94 | 65,536 | `c436f1e5` | `discoboyp.zip` |
| discob.u124 | 262,144 | `0b0bf653` | `discoboyp.zip` |
| discob.u95 | 65,536 | `ddea540e` | `discoboyp.zip` |
| discob.u125 | 262,144 | `fcac2cb8` | `discoboyp.zip` |
| discob.u80 | 65,536 | `48a7ebdf` | `discoboyp.zip` |
| discob.u81 | 65,536 | `9ca358e1` | `discoboyp.zip` |
| discob.u78 | 65,536 | `2b39eb08` | `discoboyp.zip` |
| discob.u79 | 65,536 | `77ffc6bf` | `discoboyp.zip` |
| discob.u50 | 262,144 | `ea7231db` | `discoboyp.zip` |
| discob.u5 | 262,144 | `afeefecc` | `discoboyp.zip` |
| discob.u46 | 262,144 | `835c513b` | `discoboyp.zip` |
| discob.u49 | 262,144 | `9f884db4` | `discoboyp.zip` |

### Files for Disco Boy (`discoboy`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| u2 | 65,536 | `44a4fefa` |
| u18 | 131,072 | `88d1282d` |
| 2.u28 | 65,536 | `7c2ed174` |
| 1.u45 | 65,536 | `c266c6df` |
| 5.u94 | 65,536 | `dbd20836` |
| 6.u124 | 262,144 | `e20d41f8` |
| 7.u95 | 65,536 | `1d5617a2` |
| 8.u125 | 262,144 | `30be1340` |
| u80 | 65,536 | `4cc642ae` |
| u81 | 65,536 | `9e04274e` |
| u78 | 65,536 | `04571f70` |
| u79 | 65,536 | `646f0f83` |
| u50 | 131,072 | `1557ca92` |
| u5 | 131,072 | `a07df669` |
| u46 | 131,072 | `764ffde4` |
| u49 | 131,072 | `0b6c0d8d` |

<a name="divebomber"></a>

## Dive Bomber Squad

Core: [DiveBomber](DiveBomber)

### Files for Kyuukoukabakugekitai - Dive Bomber Squad (Japan, prototype) (`divebomb`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| u20.27256 | 32,768 | `89a30c82` |
| u21.27256 | 32,768 | `3896d3f6` |
| u19.27256 | 32,768 | `16e26fb9` |
| u9.27512 | 65,536 | `c842f831` |
| u10.27512 | 65,536 | `c77f3574` |
| u11.27512 | 65,536 | `8d46be7d` |
| u22.27256 | 32,768 | `f816f9c5` |
| u23.27256 | 32,768 | `d2600570` |
| u15.27c100 | 131,072 | `ccba7fa0` |
| u16.27c100 | 131,072 | `16891fef` |
| u17.27c100 | 131,072 | `f4cbc97f` |
| u18.27c100 | 131,072 | `91ab9d89` |
| u1.27512 | 65,536 | `99af1e18` |
| u2.27512 | 65,536 | `99c8d516` |
| u3.27512 | 65,536 | `5ab4af3c` |
| u5.27512 | 65,536 | `6726d022` |
| u6.27512 | 65,536 | `756b8a12` |
| u7.27512 | 65,536 | `01c07d84` |
| u8.27512 | 65,536 | `5b9e7caa` |
| u35.mb7122.bin | 1,024 | `e890259d` |
| u36.mb7122.bin | 1,024 | `0c1ecdb5` |
| u37.mb7122.bin | 1,024 | `55c17465` |
| u29.mb7122.bin | 1,024 | `8b3d60d2` |
| u30.mb7122.bin | 1,024 | `0aeb1a88` |
| u31.mb7122.bin | 1,024 | `75cf5f3d` |
| u34.mb7122.bin | 1,024 | `e0e2d93b` |
| u33.mb7122.bin | 1,024 | `4df75f4f` |
| u32.mb7122.bin | 1,024 | `e2e4b443` |
| u83.mb7114.bin | 256 | `d216110d` |
| u82.mb7114.bin | 256 | `52637774` |
| u81.mb7114.bin | 256 | `c59b0857` |

<a name="dynamictrial7"></a>

## Dynamic Trial 7

Core: [DynamicTrial7](DynamicTrial7)

### Files for DT7 (prototype) (`dt7`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| main.11 | 524,288 | `01646c22` |
| 2.21 | 524,288 | `a08e25ed` |
| 3a.49 | 524,288 | `ba8e378c` |
| 3b.50 | 524,288 | `a9e4c6c7` |
| 3c.51 | 524,288 | `ffc6fa95` |
| 3d.52 | 524,288 | `3faaa3e7` |
| 4a.30 | 524,288 | `53627ea6` |
| 4b.31 | 524,288 | `a7e20eb4` |
| 4c.32 | 524,288 | `ad0fc76a` |
| 4d.33 | 524,288 | `280f97af` |
| 7text.115 | 32,768 | `7fb47a44` |
| 3a.68 | 524,288 | `ba8e378c` |
| 3b.69 | 524,288 | `a9e4c6c7` |
| 3c.70 | 524,288 | `ffc6fa95` |
| 3d.71 | 524,288 | `3faaa3e7` |
| 4a.87 | 524,288 | `53627ea6` |
| 4b.88 | 524,288 | `a7e20eb4` |
| 4c.89 | 524,288 | `ad0fc76a` |
| 4d.90 | 524,288 | `280f97af` |
| 7text.152 | 32,768 | `7fb47a44` |
| 7adpcm.37 | 262,144 | `aefce555` |
| 7adpcm.43 | 262,144 | `aefce555` |

### Notes

- Dynamic Trial 7: the game file changes 17 bytes after loading, because without that the coins give no credit.

<a name="elfindeltiempo"></a>

## El Fin Del Tiempo

Core: [ElFinDelTiempo](ElFinDelTiempo)

### Files for El Fin Del Tiempo (`efdt`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 22805.b10 | 4,096 | `7e27df91` |
| 22806.b9 | 4,096 | `00cad810` |
| 22807.b8 | 4,096 | `8e51af2b` |
| 22808.b7 | 4,096 | `932bd16d` |
| 22801.a10 | 4,096 | `ea646049` |
| 22802.a9 | 4,096 | `74457952` |
| 1811.d8 | 4,096 | `0ff5d0c2` |
| 1812.d7 | 4,096 | `48e5a4ac` |
| 12822.j3 | 4,096 | `f4d28a60` |
| 12821.j4 | 4,096 | `b7ef75a6` |
| 12820.j5 | 4,096 | `70126c8d` |
| 12819.j6 | 4,096 | `2987b5b6` |
| 12818.j7 | 4,096 | `e0a61419` |
| 12817.j8 | 4,096 | `856a2537` |
| 12816.j9 | 4,096 | `69664044` |
| 12815.j10 | 4,096 | `abe7a7b6` |
| 12814.j11 | 4,096 | `6c06f746` |
| 12813.h10 | 2,048 | `ea03c5a8` |
| ft1-tbp28l22n.bin | 256 | `04d7b68c` |

<a name="equites"></a>

## Equites

Core: [Equites](Equites)

### Files for Bull Fighter (Sega) (`bullfgtrs`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| m_d13.bin | 8,192 | `7c35dd4b` | `bullfgtrs.zip` |
| m_b13.bin | 8,192 | `c4adddce` | `bullfgtrs.zip` |
| m_d12.bin | 8,192 | `5d51be2b` | `bullfgtrs.zip` |
| m_b12.bin | 8,192 | `d98390ef` | `bullfgtrs.zip` |
| m_d10.bin | 8,192 | `21875752` | `bullfgtrs.zip` |
| m_b10.bin | 8,192 | `9d84f678` | `bullfgtrs.zip` |
| hv1vr.bin | 8,192 | `2a8e6fcf` | `bullfgtr.zip` |
| hv2vr.bin | 8,192 | `026e1533` | `bullfgtr.zip` |
| hv3vr.bin | 8,192 | `51ee751c` | `bullfgtr.zip` |
| hv4vr.bin | 8,192 | `62c7a25b` | `bullfgtr.zip` |
| alpha-8303_44801b42.bin | 8,192 | `66adcb37` | `bullfgtr.zip` |
| h.bin | 4,096 | `c6894c9a` | `bullfgtr.zip` |
| hb5vr.bin | 8,192 | `6d05e9f2` | `bullfgtr.zip` |
| hb6vr.bin | 8,192 | `016340ae` | `bullfgtr.zip` |
| hb1vr.bin | 8,192 | `4352d069` | `bullfgtr.zip` |
| hb2vr.bin | 8,192 | `24edfd7d` | `bullfgtr.zip` |
| hb3vr.bin | 8,192 | `4947114e` | `bullfgtr.zip` |
| hb4vr.bin | 8,192 | `fa296cb3` | `bullfgtr.zip` |
| hs5vr.bin | 8,192 | `48394389` | `bullfgtr.zip` |
| hs6vr.bin | 8,192 | `141409ec` | `bullfgtr.zip` |
| hs1vr.bin | 8,192 | `7c69b473` | `bullfgtr.zip` |
| hs2vr.bin | 8,192 | `c3dc713f` | `bullfgtr.zip` |
| hs3vr.bin | 8,192 | `883f93fd` | `bullfgtr.zip` |
| hs4vr.bin | 8,192 | `578ace7b` | `bullfgtr.zip` |
| 24s10n.a3 | 256 | `e8a9d159` | `bullfgtr.zip` |
| 24s10n.a1 | 256 | `3956af86` | `bullfgtr.zip` |
| 24s10n.a2 | 256 | `f50f8ec5` | `bullfgtr.zip` |
| 24s10n.b6 | 256 | `8835a069` | `bullfgtr.zip` |
| 24s10n.b7 | 256 | `8835a069` | `bullfgtr.zip` |
| 24s10n.b9 | 256 | `8835a069` | `bullfgtr.zip` |
| 24s10n.b10 | 256 | `8835a069` | `bullfgtr.zip` |

### Files for Bull Fighter (`bullfgtr`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| hp1vr.bin | 8,192 | `e5887586` |
| hp5vr.bin | 8,192 | `b49fa09f` |
| hp2vr.bin | 8,192 | `845bdf28` |
| hp6vr.bin | 8,192 | `3dfadcf4` |
| hp3vr.bin | 8,192 | `d3a21f8a` |
| hp7vr.bin | 8,192 | `665cc015` |
| hv1vr.bin | 8,192 | `2a8e6fcf` |
| hv2vr.bin | 8,192 | `026e1533` |
| hv3vr.bin | 8,192 | `51ee751c` |
| hv4vr.bin | 8,192 | `62c7a25b` |
| alpha-8303_44801b42.bin | 8,192 | `66adcb37` |
| h.bin | 4,096 | `c6894c9a` |
| hb5vr.bin | 8,192 | `6d05e9f2` |
| hb6vr.bin | 8,192 | `016340ae` |
| hb1vr.bin | 8,192 | `4352d069` |
| hb2vr.bin | 8,192 | `24edfd7d` |
| hb3vr.bin | 8,192 | `4947114e` |
| hb4vr.bin | 8,192 | `fa296cb3` |
| hs5vr.bin | 8,192 | `48394389` |
| hs6vr.bin | 8,192 | `141409ec` |
| hs1vr.bin | 8,192 | `7c69b473` |
| hs2vr.bin | 8,192 | `c3dc713f` |
| hs3vr.bin | 8,192 | `883f93fd` |
| hs4vr.bin | 8,192 | `578ace7b` |
| 24s10n.a3 | 256 | `e8a9d159` |
| 24s10n.a1 | 256 | `3956af86` |
| 24s10n.a2 | 256 | `f50f8ec5` |
| 24s10n.b6 | 256 | `8835a069` |
| 24s10n.b7 | 256 | `8835a069` |
| 24s10n.b9 | 256 | `8835a069` |
| 24s10n.b10 | 256 | `8835a069` |

### Files for Equites (Sega) (`equitess`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| epr-ep1.13d | 8,192 | `c6edf1cd` | `equitess.zip` |
| epr-ep5.13b | 8,192 | `c11f0759` | `equitess.zip` |
| epr-ep2.12d | 8,192 | `0c1bc2e7` | `equites.zip` |
| epr-ep6.12b | 8,192 | `bbed3dcc` | `equites.zip` |
| epr-ep3.10d | 8,192 | `5f2d059a` | `equites.zip` |
| epr-ep7.10b | 8,192 | `a8f6b8aa` | `equites.zip` |
| epr-ep4.9d | 8,192 | `956a06bd` | `equitess.zip` |
| epr-ep8.9b | 8,192 | `4c78d60d` | `equitess.zip` |
| ev1.1m | 8,192 | `43faaf2e` | `equites.zip` |
| ev2.1l | 8,192 | `09e6702d` | `equites.zip` |
| ev3.1k | 8,192 | `10ff140b` | `equites.zip` |
| ev4.1h | 8,192 | `b7917264` | `equites.zip` |
| alpha-8303_44801b42.bin | 8,192 | `66adcb37` | `equites.zip` |
| epr-ep0.3e | 4,096 | `3f5a81c3` | `equitess.zip` |
| eb5.7h | 8,192 | `cbef7da5` | `equites.zip` |
| eb6.8h | 8,192 | `1e5e5475` | `equites.zip` |
| eb1.7f | 8,192 | `9a236583` | `equites.zip` |
| eb2.8f | 8,192 | `f0fb6355` | `equites.zip` |
| eb3.10f | 8,192 | `dbd0044b` | `equites.zip` |
| eb4.11f | 8,192 | `f8f8e600` | `equites.zip` |
| es5.5h | 8,192 | `d5b82e6a` | `equites.zip` |
| es6.4h | 8,192 | `cb4f5da9` | `equites.zip` |
| es1.5f | 8,192 | `cf81a2cd` | `equites.zip` |
| es2.4f | 8,192 | `ae3111d8` | `equites.zip` |
| es3.2f | 8,192 | `3d44f815` | `equites.zip` |
| es4.1f | 8,192 | `16e6d18a` | `equites.zip` |
| bprom.3a | 256 | `2fcdf217` | `equites.zip` |
| bprom.1a | 256 | `d7e6cd1f` | `equites.zip` |
| bprom.2a | 256 | `e3d106e8` | `equites.zip` |
| bprom.6b | 256 | `6294cddf` | `equites.zip` |
| bprom.7b | 256 | `6294cddf` | `equites.zip` |
| bprom.9b | 256 | `6294cddf` | `equites.zip` |
| bprom.10b | 256 | `6294cddf` | `equites.zip` |

### Files for Equites (`equites`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| ep1 | 8,192 | `6a4fe5f7` |
| ep5 | 8,192 | `00faa3eb` |
| epr-ep2.12d | 8,192 | `0c1bc2e7` |
| epr-ep6.12b | 8,192 | `bbed3dcc` |
| epr-ep3.10d | 8,192 | `5f2d059a` |
| epr-ep7.10b | 8,192 | `a8f6b8aa` |
| ep4 | 8,192 | `b636e086` |
| ep8 | 8,192 | `d7ee48b0` |
| ev1.1m | 8,192 | `43faaf2e` |
| ev2.1l | 8,192 | `09e6702d` |
| ev3.1k | 8,192 | `10ff140b` |
| ev4.1h | 8,192 | `b7917264` |
| alpha-8303_44801b42.bin | 8,192 | `66adcb37` |
| ep9 | 4,096 | `0325be11` |
| eb5.7h | 8,192 | `cbef7da5` |
| eb6.8h | 8,192 | `1e5e5475` |
| eb1.7f | 8,192 | `9a236583` |
| eb2.8f | 8,192 | `f0fb6355` |
| eb3.10f | 8,192 | `dbd0044b` |
| eb4.11f | 8,192 | `f8f8e600` |
| es5.5h | 8,192 | `d5b82e6a` |
| es6.4h | 8,192 | `cb4f5da9` |
| es1.5f | 8,192 | `cf81a2cd` |
| es2.4f | 8,192 | `ae3111d8` |
| es3.2f | 8,192 | `3d44f815` |
| es4.1f | 8,192 | `16e6d18a` |
| bprom.3a | 256 | `2fcdf217` |
| bprom.1a | 256 | `d7e6cd1f` |
| bprom.2a | 256 | `e3d106e8` |
| bprom.6b | 256 | `6294cddf` |
| bprom.7b | 256 | `6294cddf` |
| bprom.9b | 256 | `6294cddf` |
| bprom.10b | 256 | `6294cddf` |

### Files for Gekisou (Japan) (`gekisou`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 1.15b | 16,384 | `945fd546` |
| 2.15d | 16,384 | `3c057150` |
| 3.14b | 16,384 | `7c1cf4d0` |
| 4.14d | 16,384 | `c7282391` |
| v1.1l | 16,384 | `dc6af437` |
| v2.1h | 16,384 | `cb12582e` |
| v3.1e | 16,384 | `0ab5e777` |
| alpha-8505_44801c57.bin (bad dump) | 8,192 | `1f5a1405` |
| 0.5c | 4,096 | `7e8bf4d1` |
| 7.18r | 16,384 | `a1918b6c` |
| 5.16r | 16,384 | `88ef550a` |
| 6.15r | 16,384 | `473e3fbf` |
| 10.9r | 16,384 | `11d89c73` |
| 8.8r | 16,384 | `2e0c392c` |
| 9.6r | 16,384 | `56a03b08` |
| 1b.bpr | 256 | `11a1c0aa` |
| 4b.bpr | 256 | `c7ebe52c` |
| 2b.bpr | 256 | `4f5d4141` |
| 2n.bpr | 256 | `c7333120` |
| 3n.bpr | 256 | `c7333120` |
| 4n.bpr | 256 | `c7333120` |
| 5n.bpr | 256 | `c7333120` |

### Files for The Koukou Yakyuu (`kouyakyu`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| epr-6704.bin | 8,192 | `c7ac2292` |
| epr-6707.bin | 8,192 | `9cb2962e` |
| epr-6705.bin | 8,192 | `985327cb` |
| epr-6708.bin | 8,192 | `f8863dc5` |
| epr-6706.bin (bad dump) | 8,192 | `79e94cd2` |
| epr-6709.bin | 8,192 | `f41cb58c` |
| epr-6703.bin | 8,192 | `fbff3a86` |
| epr-6702.bin | 8,192 | `27ddf031` |
| epr-6701.bin | 8,192 | `3c83588a` |
| epr-6700.bin | 8,192 | `ee579266` |
| epr-6699.bin | 8,192 | `9bfa4a72` |
| epr-6698.bin | 8,192 | `7adfd1ff` |
| alpha-8505_44801c57.bin (bad dump) | 8,192 | `1f5a1405` |
| epr-6710.bin | 4,096 | `accda190` |
| epr-6695.bin | 8,192 | `22bea465` |
| epr-6694.bin | 8,192 | `51a7345e` |
| epr-6689.bin | 8,192 | `53bf7587` |
| epr-6688.bin | 8,192 | `ceb76c5b` |
| epr-6687.bin | 8,192 | `9c1f49df` |
| epr-6686.bin | 8,192 | `3d9e516f` |
| epr-6696.bin | 8,192 | `0625f48e` |
| epr-6697.bin | 8,192 | `f18afabe` |
| epr-6690.bin | 8,192 | `a142a11d` |
| epr-6691.bin | 8,192 | `b640568c` |
| epr-6692.bin | 8,192 | `b91d8172` |
| epr-6693.bin | 8,192 | `874e3acc` |
| pr6627.bpr | 256 | `5ec5480d` |
| pr6629.bpr | 256 | `29c7a393` |
| pr6628.bpr | 256 | `8af247a4` |
| pr6630a.bpr | 256 | `d6e202da` |
| pr6630b.bpr | 256 | `d6e202da` |
| pr6630c.bpr | 256 | `d6e202da` |
| pr6630d.bpr | 256 | `d6e202da` |

### Notes

- Bull Fighter (Sega); Bull Fighter: in the MAME zip but not used by the core: `18s030.h3`.
- Equites (Sega); Equites: in the MAME zip but not used by the core: `bprom.3h`.
- Gekisou (Japan): marked in MAME as a bad dump: `alpha-8505_44801c57.bin`.
- Gekisou (Japan): in the MAME zip but not used by the core: `3h.bpr`.
- The Koukou Yakyuu: marked in MAME as a bad dump: `alpha-8505_44801c57.bin`, `epr-6706.bin`.
- The Koukou Yakyuu: in the MAME zip but not used by the core: `pr.bpr`.

<a name="failgate"></a>

## Fail Gate

Core: [FailGate](FailGate)

### Files for Fail Gate (`failgate`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| fail.k19 | 32,768 | `b8ed4b0d` |
| fail.k20 | 65,536 | `893132a0` |
| fail.f6 | 8,192 | `9cb6e402` |
| fail.f7 | 32,768 | `9d74085e` |
| fail.f11 | 8,192 | `845047d0` |
| fail.d16 | 256 | `c784cc55` |
| back1.fail.1c | 262,144 | `de6bb59b` |
| back1.fail.1b | 262,144 | `0421b0f7` |
| back1.fail.2b | 256 | `36eead99` |
| back0.fail.1c | 65,536 | `71aae804` |
| back0.fail.1b | 262,144 | `a80066d6` |
| back0.fail.2b | 256 | `dbb1709f` |
| obj.fail.1a | 131,072 | `b32f1357` |
| obj.fail.2a | 256 | `5d11f0de` |

<a name="fastinvaders"></a>

## Fast Invaders

Core: [FastInvaders](FastInvaders)

### Files for Fast Invaders (6845 version) (`fi6845`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| r1.1a | 512 | `fef96dfe` |
| r1.1b | 512 | `c48c6ebc` |
| r1.2a | 512 | `626a740c` |
| r1.2b | 512 | `fbe9782e` |
| r1.3a | 512 | `6e10de0d` |
| r1.3b | 512 | `ee1bac50` |
| r1.4a | 512 | `7faff8f1` |
| r1.4b | 512 | `205ca0c1` |
| r1.5a | 512 | `9ada6666` |
| r1.5b | 512 | `0f617215` |
| r1.6a | 512 | `75ea69ae` |
| r1.7a | 512 | `6e12538f` |
| r1.7b | 512 | `7270d194` |
| c1.1b | 512 | `9feca88a` |
| c1.2b | 512 | `79fc3963` |
| c1.3b | 512 | `936171e4` |
| c1.1a | 512 | `3bb16f55` |
| c1.2a | 512 | `19828c47` |
| c1.3a | 512 | `284ae4eb` |
| 93427.bin | 256 | `f59c8573` |

### Files for Fast Invaders (8275 version) (`fi8275`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| r2.1a | 512 | `6180d652` | `fi8275.zip` |
| r2.1b | 512 | `f10baf3e` | `fi8275.zip` |
| r2.2a | 512 | `f446ef0d` | `fi8275.zip` |
| r2.2b | 512 | `b97e35a3` | `fi8275.zip` |
| r2.3a | 512 | `988f36da` | `fi8275.zip` |
| r2.3b | 512 | `be7dc34d` | `fi8275.zip` |
| r2.4a | 512 | `199cb227` | `fi8275.zip` |
| r2.4b | 512 | `ca41218a` | `fi8275.zip` |
| r2.5a | 512 | `e8ecf0da` | `fi8275.zip` |
| r2.5b | 512 | `cb2d8029` | `fi8275.zip` |
| r2.6a | 512 | `e4d4cc96` | `fi8275.zip` |
| r2.6b | 512 | `0c96ba4a` | `fi8275.zip` |
| r2.7a | 512 | `c9207fbd` | `fi8275.zip` |
| c2.1f | 512 | `9feca88a` | `fi6845.zip` |
| c2.1g | 512 | `79fc3963` | `fi6845.zip` |
| c2.1h | 512 | `936171e4` | `fi6845.zip` |
| c2.2f | 512 | `3bb16f55` | `fi6845.zip` |
| c2.2g | 512 | `19828c47` | `fi6845.zip` |
| c2.2h | 512 | `284ae4eb` | `fi6845.zip` |
| 93427.bin | 256 | `f59c8573` | `fi6845.zip` |

<a name="fieldcombat"></a>

## Field Combat

Core: [FieldCombat](FieldCombat)

### Files for Field Combat (`fcombat`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| fcombat2.t9 | 16,384 | `30cb0c14` |
| fcombat3.10t | 16,384 | `e8511da0` |
| fcombat1.t5 | 16,384 | `a0cc1216` |
| fcombat7.l11 | 8,192 | `401061b5` |
| fcombat8.d10 | 16,384 | `e810941e` |
| fcombat9.d11 | 16,384 | `f95988e6` |
| fcomba10.d12 | 16,384 | `908f154c` |
| fcombat6.f3 | 16,384 | `97282729` |
| fcombat5.l3 | 16,384 | `96194ca7` |
| fcombat4.p3 | 16,384 | `efe098ab` |
| fcprom_a.c2 | 32 | `7ac480f0` |
| fcprom_d.k12 | 256 | `9a348250` |
| fcprom_c.a9 | 256 | `768ac120` |
| fcprom_b.c4 | 256 | `ac9049f6` |

<a name="fieldgoal"></a>

## Field Goal

Core: [FieldGoal](FieldGoal)

### Files for Field Goal (set 2) (`fgoala`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| mf04.m28 | 2,048 | `acba21bc` | `fgoala.zip` |
| mf03.m31 | 2,048 | `4ce7462d` | `fgoala.zip` |
| mf02.m38 | 2,048 | `5cd889b9` | `fgoala.zip` |
| mf01.m46 | 2,048 | `9b9f5faa` | `fgoala.zip` |
| mf05.m22 | 2,048 | `58082b8b` | `fgoala.zip` |
| tf05.m11 | 1,024 | `925b78ab` | `fgoal.zip` |
| tf06.m4 | 1,024 | `3d2f007b` | `fgoal.zip` |
| tf07.m12 | 1,024 | `0b1d01c4` | `fgoal.zip` |
| tf08.m5 | 1,024 | `5cbc7dfd` | `fgoal.zip` |
| tf09.m13 | 256 | `b0fc4b80` | `fgoal.zip` |
| tf10.m6 | 256 | `7b30b15d` | `fgoal.zip` |

### Files for Field Goal (set 1) (`fgoal`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| tf04.m28 | 2,048 | `45fd7b03` |
| tf03.m31 | 2,048 | `01891c32` |
| tf02.m38 | 2,048 | `c297d509` |
| tf01.m46 | 2,048 | `1b0bfa5c` |
| tf05.m11 | 1,024 | `925b78ab` |
| tf06.m4 | 1,024 | `3d2f007b` |
| tf07.m12 | 1,024 | `0b1d01c4` |
| tf08.m5 | 1,024 | `5cbc7dfd` |
| tf09.m13 | 256 | `b0fc4b80` |
| tf10.m6 | 256 | `7b30b15d` |

<a name="fiveaside"></a>

## Five a Side Soccer

Core: [FiveASide](FiveASide)

### Files for Five a Side Soccer (ver UAA) (`fiveside`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 479uaa01.bin | 524,288 | `1bc4893d` |
| 479uaa02.bin | 524,288 | `ae74a6d0` |
| 479uaa03.bin | 524,288 | `5c0b176f` |
| 479uaa04.bin | 524,288 | `01a3e4cb` |
| 479_a05.bin | 131,072 | `251ae299` |
| 479_a06.bin | 524,288 | `8d6ac8a2` |
| 479_a07.bin | 524,288 | `75835df8` |
| fiveside.nv | 128 | `aad11072` |

<a name="flipperjack"></a>

## Flipper Jack

Core: [FlipperJack](FlipperJack)

### Files for Flipper Jack (`flipjack`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 3.d5 | 8,192 | `123bd992` |
| 4.f5 | 8,192 | `d27e0184` |
| 1.l5 | 8,192 | `4632263b` |
| 2.m5 | 8,192 | `e2bdce13` |
| s.s5 | 8,192 | `34515a7b` |
| cg.l6 | 8,192 | `8d87f6b9` |
| b.h6 | 8,192 | `bbc8fdcc` |
| r.f6 | 8,192 | `8c02fe71` |
| g.d6 | 8,192 | `8624d07f` |
| m3-7611-5.f8 | 256 | `f0248102` |

<a name="ron2"></a>

## Futari Mahjong Ron II

Core: [Ron2](Ron2)

### Files for Futari Mahjong Ron II (set 1) (`ron2`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| r0__1.9h | 4,096 | `82a55ad4` | `ron2.zip` |
| r0__2.9k | 4,096 | `6b654f8b` | `ron2.zip` |
| r0__3.9l | 4,096 | `6a8c1ef0` | `ron2.zip` |
| r0__4.9n | 4,096 | `86340522` | `ron2.zip` |
| r0__5.8h | 4,096 | `3a28ad40` | `ron2.zip` |
| r0_mu.4a | 2,048 | `3491d8d5` | `ron2.zip` |
| r0__b.4k | 2,048 | `8a61cdde` | `ron2.zip` |
| r0_a1.4n | 2,048 | `2d6276f4` | `ron2.zip` |
| r0_a2.4l | 2,048 | `2fe4a54f` | `ron2.zip` |
| 82s123_5.1n | 32 | `869784fa` | `ron2.zip` |
| 82s129_3.2n | 256 | `018ab2a0` | `ron2.zip` |
| 82s129_4.2m | 256 | `f3c05d59` | `ron2.zip` |
| rn_v0.4c, from `ron2a.zip` | 4,096 | `6d6ba272` | `ron2a.zip` |

### Files for Futari Mahjong Ron II (set 2) (`ron2a`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| rn_1.9h | 4,096 | `71191daf` | `ron2a.zip` |
| rn_2.9k | 4,096 | `e018e877` | `ron2a.zip` |
| rn_3.9l | 4,096 | `eff4d1ab` | `ron2a.zip` |
| rn_4.9n | 4,096 | `06418e2f` | `ron2a.zip` |
| rn_5.8h | 4,096 | `61730068` | `ron2a.zip` |
| rn_mu.4a | 2,048 | `3491d8d5` | `ron2.zip` |
| rn_v0.4c | 4,096 | `6d6ba272` | `ron2a.zip` |
| rn_b.4k | 2,048 | `8a61cdde` | `ron2.zip` |
| rn_a1.4n | 2,048 | `2d6276f4` | `ron2.zip` |
| rn_a2.4l | 2,048 | `2fe4a54f` | `ron2.zip` |
| 82s123_5.1n (bad dump) | 32 | `869784fa` | `ron2.zip` |
| 82s129_3.2n (bad dump) | 256 | `018ab2a0` | `ron2.zip` |
| 82s129_4.2m (bad dump) | 256 | `f3c05d59` | `ron2.zip` |

### Notes

- Futari Mahjong Ron II (set 1): in the MAME zip but not used by the core: `r0_v0.4c`, `82s123_1.6b`, `82s123_2.6c`.
- Futari Mahjong Ron II (set 2): marked in MAME as a bad dump: `82s123_5.1n`, `82s129_3.2n`, `82s129_4.2m`.
- Futari Mahjong Ron II (set 2): in the MAME zip but not used by the core: `82s123_1.6b`, `82s123_2.6c`.

<a name="futureflash"></a>

## Future Flash / Laser Base

Core: [FutureFlash](FutureFlash)

### Files for Future Flash (set 1) (`futflash`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| ff.1 | 4,096 | `bcd6b998` |
| ff.2 | 4,096 | `1b1f6953` |
| ff.3 | 4,096 | `30008f04` |
| ff.4 | 4,096 | `e559aa12` |
| ff.5 | 4,096 | `6459073e` |
| ff.6 | 4,096 | `a8b17f49` |
| ff.7 | 4,096 | `9d2148d7` |
| ff.8 | 2,048 | `623f558f` |

### Files for Future Flash (set 2) (`futflasha`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| 1.a8 | 4,096 | `c41fcd92` | `futflasha.zip` |
| 2.a9 | 4,096 | `4375ecb4` | `futflasha.zip` |
| 3.a10 | 4,096 | `da415ea9` | `futflasha.zip` |
| 4.a11 | 4,096 | `16c8fd53` | `futflasha.zip` |
| 5.a12 | 4,096 | `6459073e` | `futflash.zip` |
| 6.b8 | 4,096 | `ddf623ee` | `futflasha.zip` |
| 7.b9 | 4,096 | `9d2148d7` | `futflash.zip` |
| 8.b10 | 2,048 | `a539dd18` | `futflasha.zip` |

### Files for Laser Base (set 2) (`laserbasa`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| 2732.u1 | 4,096 | `f3ab00dc` | `laserbasa.zip` |
| 2732.u2 | 4,096 | `0ba2236c` | `laserbasa.zip` |
| mb8532.u3 | 4,096 | `c58a7745` | `laserbasa.zip` |
| mbm2732.u4 | 4,096 | `00f9d909` | `laserbasa.zip` |
| 2732.u5 | 4,096 | `6459073e` | `futflash.zip` |
| 2732.u6 | 4,096 | `a2dc1e7e` | `laserbasa.zip` |
| 2732.u7 | 4,096 | `9d2148d7` | `futflash.zip` |
| mb8516.u8 | 2,048 | `623f558f` | `futflash.zip` |

### Files for Laser Base (set 1) (`laserbas`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| mb8532.1 | 4,096 | `ef85e0c5` | `laserbas.zip` |
| mb8532.2 | 4,096 | `0ba2236c` | `laserbas.zip` |
| mb8532.3 | 4,096 | `83998e0b` | `laserbas.zip` |
| mb8532.4 | 4,096 | `00f9d909` | `laserbas.zip` |
| lb2532.5 | 4,096 | `6459073e` | `futflash.zip` |
| lb2532.6 | 4,096 | `a2dc1e7e` | `laserbas.zip` |
| mb8532.7 | 4,096 | `9d2148d7` | `futflash.zip` |
| mb8516.8 | 2,048 | `623f558f` | `futflash.zip` |

<a name="galaxia"></a>

## Galaxia / Astro Wars

Core: [Galaxia](Galaxia)

### Files for Astro Wars (set 1) (`astrowar`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| astro.8h | 1,024 | `b0ec246c` |
| astro.10h | 1,024 | `090d360f` |
| astro.11h | 1,024 | `72ab1378` |
| astro.13h | 1,024 | `2dc4c895` |
| astro.8i | 1,024 | `ab87fbfc` |
| astro.10i | 1,024 | `533675c1` |
| astro.11i | 1,024 | `59cf8901` |
| astro.13i | 1,024 | `8d1575e0` |
| astro.11l | 1,024 | `29f52f57` |
| astro.13l | 1,024 | `882cdb87` |
| astro.1d | 1,024 | `6053f834` |
| astro.3d | 1,024 | `822505aa` |

### Files for Astro Wars (set 2) (`astrowara`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 3.8h | 1,024 | `73d45b59` |
| 4.10h | 1,024 | `01c471cf` |
| 5.11h | 1,024 | `2ce443b1` |
| 6.13h | 1,024 | `e085c293` |
| 7.8i | 1,024 | `80078a6c` |
| 8.10i | 1,024 | `9535d0a9` |
| 9.11i | 1,024 | `f3bea168` |
| 10.13i | 1,024 | `c2a07996` |
| 11.11l | 1,024 | `b59423cb` |
| 12.13l | 1,024 | `be0356c2` |
| 1.1d | 1,024 | `c63187ed` |
| 2.3d | 1,024 | `d301503d` |

### Files for Galaxia (set 1) (`galaxia`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| galaxia.8h | 1,024 | `f3b4ffde` |
| galaxia.10h | 1,024 | `6d07fdd4` |
| galaxia.11h | 1,024 | `1520eb3d` |
| galaxia.13h | 1,024 | `1d22219b` |
| galaxia.8i | 1,024 | `45b88599` |
| galaxia.10i | 1,024 | `76bd9fe3` |
| galaxia.11i | 1,024 | `4456808a` |
| galaxia.13i | 1,024 | `cf653b9a` |
| galaxia.11l | 1,024 | `50c6a645` |
| galaxia.13l | 1,024 | `3a9c38c7` |
| galaxia.3d | 1,024 | `1dc30185` |
| galaxia.1d | 1,024 | `2dd50aab` |
| prom.11o | 512 | `ae816417` |

### Files for Galaxia (set 2) (`galaxiaa`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| galaxia.8h | 1,024 | `f3b4ffde` | `galaxia.zip` |
| galaxia.10h | 1,024 | `6d07fdd4` | `galaxia.zip` |
| galaxia.11h | 1,024 | `1520eb3d` | `galaxia.zip` |
| galaxia.13h | 1,024 | `1d22219b` | `galaxia.zip` |
| galaxia.8i | 1,024 | `45b88599` | `galaxia.zip` |
| galaxia.10i | 1,024 | `c0baa654` | `galaxiaa.zip` |
| galaxia.11i | 1,024 | `4456808a` | `galaxia.zip` |
| galaxia.13i | 1,024 | `cf653b9a` | `galaxia.zip` |
| galaxia.11l | 1,024 | `50c6a645` | `galaxia.zip` |
| galaxia.13l | 1,024 | `3a9c38c7` | `galaxia.zip` |
| galaxia.3d | 1,024 | `1dc30185` | `galaxia.zip` |
| galaxia.1d | 1,024 | `2dd50aab` | `galaxia.zip` |
| prom.11o | 512 | `ae816417` | `galaxia.zip` |

### Files for Galaxia (set 3) (`galaxiab`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| galaxia.8h | 1,024 | `f3b4ffde` | `galaxia.zip` |
| galaxia.10h | 1,024 | `6d07fdd4` | `galaxia.zip` |
| galaxia.11h | 1,024 | `5682d56f` | `galaxiab.zip` |
| galaxia.13h | 1,024 | `80dafe84` | `galaxiab.zip` |
| galaxia.8i | 1,024 | `45b88599` | `galaxia.zip` |
| galaxia.10i | 1,024 | `76bd9fe3` | `galaxia.zip` |
| galaxia.11i | 1,024 | `4456808a` | `galaxia.zip` |
| galaxia.13i | 1,024 | `ffe86fdb` | `galaxiab.zip` |
| galaxia.11l | 1,024 | `8e3f5343` | `galaxiab.zip` |
| galaxia.13l | 1,024 | `3a9c38c7` | `galaxia.zip` |
| galaxia.3d | 1,024 | `1dc30185` | `galaxia.zip` |
| galaxia.1d | 1,024 | `2dd50aab` | `galaxia.zip` |
| prom.11o | 512 | `ae816417` | `galaxia.zip` |

<a name="galaxygame"></a>

## Galaxy Game

Core: [GalaxyGame](GalaxyGame)

### Files for Galaxy Game (`galgame`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| sw97.lst | 127,074 | `838018a5` |

<a name="galaxygunners"></a>

## Galaxy Gunners

Core: [GalaxyGunners](GalaxyGunners)

### Files for Galaxy Gunners (1990 year hack) (`galaxygnh`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| 3_en_a.bin | 65,536 | `9e469189` | `galaxygn.zip` |
| 2_eo_a.bin | 65,536 | `9d893ea5` | `galaxygnh.zip` |
| 1_eq_a.bin | 65,536 | `ad0e5b29` | `galaxygn.zip` |
| 31_u10_b.bin | 65,536 | `f5c65a85` | `galaxygn.zip` |
| 4_ck0_b.bin | 65,536 | `b3621119` | `galaxygn.zip` |
| 13_cj0_b.bin | 65,536 | `52b70f3e` | `galaxygn.zip` |
| 22_ci0_b.bin (bad dump) | 65,536 | `ea49fee4` | `galaxygn.zip` |
| 5_ck1_b.bin | 65,536 | `bffe278f` | `galaxygn.zip` |
| 14_cj1_b.bin | 65,536 | `3f7df1e6` | `galaxygn.zip` |
| 23_ci1_b.bin | 65,536 | `4dcbbc99` | `galaxygn.zip` |
| 6_ck2_b.bin | 65,536 | `0306069e` | `galaxygn.zip` |
| 15_cj2_b.bin | 65,536 | `f635aa7e` | `galaxygn.zip` |
| 24_ci2_b.bin | 65,536 | `733f5dcf` | `galaxygn.zip` |
| 7_ck3_b.bin | 65,536 | `c3919bef` | `galaxygn.zip` |
| 16_cj3_b.bin | 65,536 | `ff9a3872` | `galaxygnh.zip` |
| 25_ci3_b.bin | 65,536 | `1d094f95` | `galaxygn.zip` |
| 8_ck4_b.bin | 65,536 | `4a459cb8` | `galaxygn.zip` |
| 17_cj4_b.bin | 65,536 | `ae7a8e1e` | `galaxygn.zip` |
| 26_ci4_b.bin | 65,536 | `c2f310b4` | `galaxygn.zip` |
| 9_ck5_b.bin | 65,536 | `c8d4fbc2` | `galaxygn.zip` |
| 18_cj5_b.bin | 65,536 | `74d3a0df` | `galaxygn.zip` |
| 27_ci5_b.bin | 65,536 | `c2cfd3f9` | `galaxygn.zip` |
| 10_ck6_b.bin | 65,536 | `6e32b549` | `galaxygn.zip` |
| 19_cj6_b.bin | 65,536 | `fcda6efa` | `galaxygn.zip` |
| 28_ci6_b.bin | 65,536 | `4d4fc01c` | `galaxygn.zip` |
| 11_ck7_b.bin | 65,536 | `177a767a` | `galaxygn.zip` |
| 20_cj7_b.bin | 65,536 | `2ba49d47` | `galaxygn.zip` |
| 29_ci7_b.bin | 65,536 | `c1c68148` | `galaxygn.zip` |
| 12_ck8_b.bin | 65,536 | `0fb2d41a` | `galaxygn.zip` |
| 21_cj8_b.bin | 65,536 | `5f1bf8ad` | `galaxygn.zip` |
| 30_ci8_b.bin | 65,536 | `ded7cacf` | `galaxygn.zip` |

### Files for Galaxy Gunners (`galaxygn`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| gg03.bin | 65,536 | `9e469189` |
| gg02.bin | 65,536 | `b87a438f` |
| gg01.bin | 65,536 | `ad0e5b29` |
| gg20.bin | 65,536 | `f5c65a85` |
| gg54.bin | 65,536 | `b3621119` |
| gg38.bin | 65,536 | `52b70f3e` |
| gg22.bin | 65,536 | `ea49fee4` |
| gg55.bin | 65,536 | `bffe278f` |
| gg39.bin | 65,536 | `3f7df1e6` |
| gg23.bin | 65,536 | `4dcbbc99` |
| gg56.bin | 65,536 | `0306069e` |
| gg40.bin | 65,536 | `f635aa7e` |
| gg24.bin | 65,536 | `733f5dcf` |
| gg57.bin | 65,536 | `c3919bef` |
| gg41.bin | 65,536 | `1f2757de` |
| gg25.bin | 65,536 | `1d094f95` |
| gg58.bin | 65,536 | `4a459cb8` |
| gg42.bin | 65,536 | `ae7a8e1e` |
| gg26.bin | 65,536 | `c2f310b4` |
| gg59.bin | 65,536 | `c8d4fbc2` |
| gg43.bin | 65,536 | `74d3a0df` |
| gg27.bin | 65,536 | `c2cfd3f9` |
| gg60.bin | 65,536 | `6e32b549` |
| gg44.bin | 65,536 | `fcda6efa` |
| gg28.bin | 65,536 | `4d4fc01c` |
| gg61.bin | 65,536 | `177a767a` |
| gg45.bin | 65,536 | `2ba49d47` |
| gg29.bin | 65,536 | `c1c68148` |
| gg62.bin | 65,536 | `0fb2d41a` |
| gg46.bin | 65,536 | `5f1bf8ad` |
| gg30.bin | 65,536 | `ded7cacf` |

### Notes

- Galaxy Gunners (1990 year hack): never dumped: `pal10_as_a_palce16v8h-25pc.bin`, `pal11_de_a_tibpal16r4-25cn.bin`, `pal12_dd_a_palce16v8h-25pc.bin`, `pal13_d_a_palce16v8h-25pc.bin`, `pal14_c_a_palce16v8h-25pc.bin`, `pal15_a_a_tibpal16r8-25cn.bin`, `pal16_ag_a_tibpal16r4-25cn.bin`, `pal18_ah_a_tibpal16r4-25cn.bin`, `pal19_ai_a_tibpal16r4-25cn.bin`, `pal1_ae_a_palce16v8h-25pc.bin`, `pal2_ad_a_tibpal16r8-25cn.bin`, `pal3_af_a_palce16v8h-25pc.bin`, `pal5_x_b_pal20l10acns.bin`, `pal6_ar_a_palce16v8h-25pc.bin`, `pal7_dc_a_palce16v8h-25pc.bin`, `pal8_db_a_pal20l8acns.bin`, `pal9_da_a_pal20l8acns.bin`.
- Galaxy Gunners (1990 year hack): marked in MAME as a bad dump: `22_ci0_b.bin`.
- Galaxy Gunners (1990 year hack): in the MAME zip but not used by the core: `pal4_u7_b_palce16v8h-25pc.bin`, `pal17_b_a_palce16v8h-25pc.bin`.

<a name="gemcrush"></a>

## Gemcrush

Core: [Gemcrush](Gemcrush)

### Files for Gemcrush (Japan, prototype) (`gemcrush`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| gcj_00.ic2 | 262,144 | `e1431390` |
| gcj_01.ic10 | 524,288 | `5b9e7a6e` |

<a name="gigas"></a>

## Gigas / Free Kick / Omega

Core: [Gigas](Gigas)

### Files for Counter Run (bootleg set 1) (`countrunb`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| rom_cpu.bin | 65,536 | `f65639ae` | `countrunb.zip` |
| c-run.e1 | 32,768 | `2c3b6f8f` | `countrun.zip` |
| c-run.h1 | 16,384 | `3385b7b5` | `countrun.zip` |
| c-run.j1 | 16,384 | `58dc148d` | `countrun.zip` |
| c-run.l1 | 16,384 | `3201f1e9` | `countrun.zip` |
| c-run.m1 | 16,384 | `1efab3b4` | `countrun.zip` |
| c-run.p1 | 16,384 | `d0bf8d42` | `countrun.zip` |
| c-run.r1 | 16,384 | `4bb4a3e3` | `countrun.zip` |
| 24s10n.8j | 256 | `63c114ad` | `countrun.zip` |
| 24s10n.7j | 256 | `d16f95cc` | `countrun.zip` |
| 24s10n.8k | 256 | `217db2c1` | `countrun.zip` |
| 24s10n.7k | 256 | `8d983949` | `countrun.zip` |
| 24s10n.8h | 256 | `33e87550` | `countrun.zip` |
| 24s10n.7h | 256 | `c77d0077` | `countrun.zip` |

### Files for Counter Run (bootleg set 3) (`countrunb3`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| electric_16.t2 | 65,536 | `14061503` | `countrunb3.zip` |
| electric_9.o2 | 32,768 | `2c3b6f8f` | `countrun.zip` |
| electric_10.m2 | 32,768 | `41cd6adb` | `countrunb3.zip` |
| electric_11.l2 | 32,768 | `2a94c9e3` | `countrunb3.zip` |
| electric_12.g2 | 32,768 | `40492c87` | `countrunb3.zip` |
| electric_13.f2 | 32,768 | `6cb26eda` | `countrunb3.zip` |
| electric_14.d2 | 32,768 | `a2f7502c` | `countrunb3.zip` |
| electric_15.c2 | 32,768 | `39fc7e8d` | `countrunb3.zip` |
| n82s129n.9l | 256 | `63c114ad` | `countrun.zip` |
| n82s129n.8l | 256 | `d16f95cc` | `countrun.zip` |
| n82s129n.9h | 256 | `217db2c1` | `countrun.zip` |
| n82s129n.8h | 256 | `8d983949` | `countrun.zip` |
| n82s129n.9m | 256 | `33e87550` | `countrun.zip` |
| n82s129n.8m | 256 | `c77d0077` | `countrun.zip` |

### Files for Free Kick (NS6201-A 1987.10) (`freekick`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| ns6201-a_1987.10_free_kick.cpu | 53,248 | `6d172850` |
| 11.1e | 32,768 | `a6030ba9` |
| 12.1h | 16,384 | `fb82e486` |
| 13.1j | 16,384 | `3ad78ee2` |
| 14.1l | 16,384 | `0185695f` |
| 15.1m | 16,384 | `0fa7c13c` |
| 16.1p | 16,384 | `2b996e89` |
| 17.1r | 16,384 | `e7894def` |
| 24s10n.8j | 256 | `53a6bc21` |
| 24s10n.7j | 256 | `38dd97d8` |
| 24s10n.8k | 256 | `18e66087` |
| 24s10n.7k | 256 | `bc21797a` |
| 24s10n.8h | 256 | `8aac5fd0` |
| 24s10n.7h | 256 | `a507f941` |

### Files for Free Kick (NS6201-A 1987.9) (`freekicka`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| ns6201-a_1987.9_free_kick.cpu | 53,248 | `acc0a278` | `freekicka.zip` |
| 11.1e | 32,768 | `a6030ba9` | `freekick.zip` |
| 12.1h | 16,384 | `fb82e486` | `freekick.zip` |
| 13.1j | 16,384 | `3ad78ee2` | `freekick.zip` |
| 14.1l | 16,384 | `0185695f` | `freekick.zip` |
| 15.1m | 16,384 | `0fa7c13c` | `freekick.zip` |
| 16.1p | 16,384 | `2b996e89` | `freekick.zip` |
| 17.1r | 16,384 | `e7894def` | `freekick.zip` |
| 24s10n.8j | 256 | `53a6bc21` | `freekick.zip` |
| 24s10n.7j | 256 | `38dd97d8` | `freekick.zip` |
| 24s10n.8k | 256 | `18e66087` | `freekick.zip` |
| 24s10n.7k | 256 | `bc21797a` | `freekick.zip` |
| 24s10n.8h | 256 | `8aac5fd0` | `freekick.zip` |
| 24s10n.7h | 256 | `a507f941` | `freekick.zip` |

### Files for Free Kick (bootleg set 1) (`freekickb1`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| freekbl8.q7 | 65,536 | `4208cfe5` | `freekickb1.zip` |
| 11.1e | 32,768 | `a6030ba9` | `freekick.zip` |
| 12.1h | 16,384 | `fb82e486` | `freekick.zip` |
| 13.1j | 16,384 | `3ad78ee2` | `freekick.zip` |
| 14.1l | 16,384 | `0185695f` | `freekick.zip` |
| 15.1m | 16,384 | `0fa7c13c` | `freekick.zip` |
| 16.1p | 16,384 | `2b996e89` | `freekick.zip` |
| 17.1r | 16,384 | `e7894def` | `freekick.zip` |
| 24s10n.8j | 256 | `53a6bc21` | `freekick.zip` |
| 24s10n.7j | 256 | `38dd97d8` | `freekick.zip` |
| 24s10n.8k | 256 | `18e66087` | `freekick.zip` |
| 24s10n.7k | 256 | `bc21797a` | `freekick.zip` |
| 24s10n.8h | 256 | `8aac5fd0` | `freekick.zip` |
| 24s10n.7h | 256 | `a507f941` | `freekick.zip` |

### Files for Free Kick (bootleg set 2) (`freekickb2`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| 15.bin | 65,536 | `6569f2b0` | `freekickb2.zip` |
| 1.bin | 32,768 | `a6030ba9` | `freekick.zip` |
| 2.bin | 32,768 | `96aeae91` | `freekickb2.zip` |
| 3.bin | 32,768 | `489f538c` | `freekickb2.zip` |
| 4.bin | 32,768 | `73cdb431` | `freekickb2.zip` |
| 5.bin | 32,768 | `7def1c52` | `freekickb2.zip` |
| 6.bin | 32,768 | `59d1b3e7` | `freekickb2.zip` |
| 7.bin | 32,768 | `95c19081` | `freekickb2.zip` |
| 24s10n.8j | 256 | `53a6bc21` | `freekick.zip` |
| 24s10n.7j | 256 | `38dd97d8` | `freekick.zip` |
| 24s10n.8k | 256 | `18e66087` | `freekick.zip` |
| 24s10n.7k | 256 | `bc21797a` | `freekick.zip` |
| 24s10n.8h | 256 | `8aac5fd0` | `freekick.zip` |
| 24s10n.7h | 256 | `a507f941` | `freekick.zip` |

### Files for Free Kick (bootleg set 3) (`freekickb3`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| 1 | 32,768 | `214e1868` | `freekickb3.zip` |
| 2 | 32,768 | `734cdfc7` | `freekickb3.zip` |
| 11.1e | 32,768 | `a6030ba9` | `freekick.zip` |
| 12.1h | 16,384 | `fb82e486` | `freekick.zip` |
| 13.1j | 16,384 | `3ad78ee2` | `freekick.zip` |
| 14.1l | 16,384 | `0185695f` | `freekick.zip` |
| 15.1m | 16,384 | `0fa7c13c` | `freekick.zip` |
| 16.1p | 16,384 | `2b996e89` | `freekick.zip` |
| 17.1r | 16,384 | `e7894def` | `freekick.zip` |
| 24s10n.8j | 256 | `53a6bc21` | `freekick.zip` |
| 24s10n.7j | 256 | `38dd97d8` | `freekick.zip` |
| 24s10n.8k | 256 | `18e66087` | `freekick.zip` |
| 24s10n.7k | 256 | `bc21797a` | `freekick.zip` |
| 24s10n.8h | 256 | `8aac5fd0` | `freekick.zip` |
| 24s10n.7h | 256 | `a507f941` | `freekick.zip` |

### Files for Gigas (MC-8123, 317-5002) (`gigas`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 8.8n | 16,384 | `34ea8262` |
| 7.8r | 32,768 | `43653909` |
| 317-5002.key | 8,192 | `86a7e5f6` |
| 4.3k | 16,384 | `8ed78981` |
| 5.3h | 16,384 | `0645ec2d` |
| 6.3g | 16,384 | `99e9cb27` |
| 1.3p | 16,384 | `d78fae6e` |
| 3.3l | 16,384 | `37df4a4c` |
| 2.3n | 16,384 | `3a46e354` |
| tbp24s10n.3a | 256 | `a784e71f` |
| tbp24s10n.4d | 256 | `376df30c` |
| tbp24s10n.4a | 256 | `4edff5bd` |
| tbp24s10n.3d | 256 | `fe201a4e` |
| tbp24s10n.3b | 256 | `5796cc4a` |
| tbp24s10n.3c | 256 | `28b5ee4c` |

### Files for Gigas (bootleg) (`gigasb`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| g-7.r8 | 32,768 | `daf4e88d` | `gigasb.zip` |
| g-8.t8 | 65,536 | `4ab4c1f1` | `gigasb.zip` |
| g-4.3l | 16,384 | `8ed78981` | `gigas.zip` |
| g-5.3k | 16,384 | `0645ec2d` | `gigas.zip` |
| g-6.3fh | 16,384 | `99e9cb27` | `gigas.zip` |
| g-1.3t | 16,384 | `d78fae6e` | `gigas.zip` |
| g-3.3p | 16,384 | `37df4a4c` | `gigas.zip` |
| g-2.3r | 16,384 | `3a46e354` | `gigas.zip` |
| 1.pr | 256 | `a784e71f` | `gigas.zip` |
| 6.pr | 256 | `376df30c` | `gigas.zip` |
| 5.pr | 256 | `4edff5bd` | `gigas.zip` |
| 4.pr | 256 | `fe201a4e` | `gigas.zip` |
| 2.pr | 256 | `5796cc4a` | `gigas.zip` |
| 3.pr | 256 | `28b5ee4c` | `gigas.zip` |

### Files for Gigas Mark II (MC-8123, 317-5002) (`gigasm2`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 18.8n | 16,384 | `32e83d80` |
| 17.8r | 32,768 | `460dadd2` |
| 317-5002.key | 8,192 | `86a7e5f6` |
| 14.3k | 16,384 | `20b3405f` |
| 15.3h | 16,384 | `d04ecfa8` |
| 16.3g | 16,384 | `33776801` |
| 11.3p | 16,384 | `f64cbd1e` |
| 13.3l | 16,384 | `c228df19` |
| 12.3n | 16,384 | `a6ad9ce2` |
| tbp24s10n.3a | 256 | `a784e71f` |
| tbp24s10n.4d | 256 | `376df30c` |
| tbp24s10n.4a | 256 | `4edff5bd` |
| tbp24s10n.3d | 256 | `fe201a4e` |
| tbp24s10n.3b | 256 | `5796cc4a` |
| tbp24s10n.3c | 256 | `28b5ee4c` |

### Files for Gigas Mark II (bootleg) (`gigasm2b`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| 8.rom | 32,768 | `c00a4a6c` | `gigasm2b.zip` |
| 7.rom | 32,768 | `92bd9045` | `gigasm2b.zip` |
| 9.rom | 32,768 | `a3ef809c` | `gigasm2b.zip` |
| 4.rom | 16,384 | `20b3405f` | `gigasm2.zip` |
| 5.rom | 16,384 | `d04ecfa8` | `gigasm2.zip` |
| 6.rom | 16,384 | `33776801` | `gigasm2.zip` |
| 1.rom | 16,384 | `f64cbd1e` | `gigasm2.zip` |
| 3.rom | 16,384 | `c228df19` | `gigasm2.zip` |
| 2.rom | 16,384 | `a6ad9ce2` | `gigasm2.zip` |
| 1.pr | 256 | `a784e71f` | `gigasm2.zip` |
| 6.pr | 256 | `376df30c` | `gigasm2.zip` |
| 5.pr | 256 | `4edff5bd` | `gigasm2.zip` |
| 4.pr | 256 | `fe201a4e` | `gigasm2.zip` |
| 2.pr | 256 | `5796cc4a` | `gigasm2.zip` |
| 3.pr | 256 | `28b5ee4c` | `gigasm2.zip` |

### Files for Oigas (bootleg) (`oigas`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| rom.7 | 32,768 | `e5bc04cc` | `oigas.zip` |
| rom.8 | 32,768 | `c199060d` | `oigas.zip` |
| g-4 | 16,384 | `8ed78981` | `gigas.zip` |
| g-5 | 16,384 | `0645ec2d` | `gigas.zip` |
| g-6 | 16,384 | `99e9cb27` | `gigas.zip` |
| g-1 | 16,384 | `d78fae6e` | `gigas.zip` |
| g-3 | 16,384 | `37df4a4c` | `gigas.zip` |
| g-2 | 16,384 | `3a46e354` | `gigas.zip` |
| 1.pr | 256 | `a784e71f` | `gigas.zip` |
| 6.pr | 256 | `376df30c` | `gigas.zip` |
| 5.pr | 256 | `4edff5bd` | `gigas.zip` |
| 4.pr | 256 | `fe201a4e` | `gigas.zip` |
| 2.pr | 256 | `5796cc4a` | `gigas.zip` |
| 3.pr | 256 | `28b5ee4c` | `gigas.zip` |

### Files for Omega (earlier) (`omegaa`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| 7.m10 | 16,384 | `6e7d77e1` | `omegaa.zip` |
| 8.n10 | 32,768 | `9bb61910` | `omega.zip` |
| omega.key | 8,192 | `0a63943f` | `omega.zip` |
| 4.f10 | 16,384 | `bf780a8e` | `omega.zip` |
| 5.h10 | 16,384 | `b491647f` | `omega.zip` |
| 6.j10 | 16,384 | `65beba5b` | `omega.zip` |
| 3.d10 | 16,384 | `c678b202` | `omega.zip` |
| 1.a10 | 16,384 | `e0aeada9` | `omega.zip` |
| 2.c10 | 16,384 | `dbc0a47f` | `omega.zip` |
| tbp24s10n.3f | 256 | `75ec7472` | `omega.zip` |
| tbp24s10n.4f | 256 | `5113a114` | `omega.zip` |
| tbp24s10n.3g | 256 | `b6b5d4a0` | `omega.zip` |
| tbp24s10n.4g | 256 | `931bc299` | `omega.zip` |
| tbp24s10n.3e | 256 | `899e089d` | `omega.zip` |
| tbp24s10n.4e | 256 | `28321dd8` | `omega.zip` |

### Files for Omega (`omega`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 17.m10 | 16,384 | `c7de0993` |
| 8.n10 | 32,768 | `9bb61910` |
| omega.key | 8,192 | `0a63943f` |
| 4.f10 | 16,384 | `bf780a8e` |
| 5.h10 | 16,384 | `b491647f` |
| 6.j10 | 16,384 | `65beba5b` |
| 3.d10 | 16,384 | `c678b202` |
| 1.a10 | 16,384 | `e0aeada9` |
| 2.c10 | 16,384 | `dbc0a47f` |
| tbp24s10n.3f | 256 | `75ec7472` |
| tbp24s10n.4f | 256 | `5113a114` |
| tbp24s10n.3g | 256 | `b6b5d4a0` |
| tbp24s10n.4g | 256 | `931bc299` |
| tbp24s10n.3e | 256 | `899e089d` |
| tbp24s10n.4e | 256 | `28321dd8` |

### Files for Perfect Billiard (MC-8123, 317-0030) (`pbillrds`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| epr-10626.8n | 16,384 | `51d725e6` | `pbillrds.zip` |
| epr-10625.8r | 32,768 | `8977c724` | `pbillrds.zip` |
| epr-10627.10n | 16,384 | `2335e6dd` | `pbillrds.zip` |
| 317-0030.key | 8,192 | `9223f06d` | `pbillrds.zip` |
| epr-10622.3h | 16,384 | `23b864ac` | `pbillrds.zip` |
| epr-10623.3h | 16,384 | `3dbfb790` | `pbillrds.zip` |
| epr-10624.3g | 16,384 | `b80032a9` | `pbillrds.zip` |
| epr-10619.3r | 8,192 | `3296b9d9` | `pbillrd.zip` |
| epr-10621.3m | 8,192 | `3dca8e4b` | `pbillrd.zip` |
| epr-10620.3n | 8,192 | `ee76b079` | `pbillrd.zip` |
| pr10628.3a | 256 | `44802169` | `pbillrd.zip` |
| pr10633.4d | 256 | `69ca07cc` | `pbillrd.zip` |
| pr10632.4a | 256 | `145f950a` | `pbillrd.zip` |
| pr10631.3d | 256 | `43d24e17` | `pbillrd.zip` |
| pr10629.3b | 256 | `7fdc872c` | `pbillrd.zip` |
| pr10630.3c | 256 | `cc1657e5` | `pbillrd.zip` |

### Files for Perfect Billiard (MC-8123, 317-5008) (`pbillrdsa`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| 20 | 16,384 | `da020258` | `pbillrdsa.zip` |
| 17 | 32,768 | `9bb3d467` | `pbillrdsa.zip` |
| 19 | 16,384 | `2335e6dd` | `pbillrdsa.zip` |
| 317-5008.key | 8,192 | `9223f06d` | `pbillrdsa.zip` |
| pb.4 | 16,384 | `2f4d4dd3` | `pbillrd.zip` |
| pb.5 | 16,384 | `9dfccbd3` | `pbillrd.zip` |
| pb.6 | 16,384 | `b5c3f6f6` | `pbillrd.zip` |
| 1 | 16,384 | `c8ed651e` | `pbillrdsa.zip` |
| 3 | 16,384 | `5282fc86` | `pbillrdsa.zip` |
| 2 | 16,384 | `e9f73f5b` | `pbillrdsa.zip` |
| 82s129.3a | 256 | `44802169` | `pbillrd.zip` |
| 82s129.4d | 256 | `69ca07cc` | `pbillrd.zip` |
| 82s129.4a | 256 | `145f950a` | `pbillrd.zip` |
| 82s129.3d | 256 | `43d24e17` | `pbillrd.zip` |
| 82s129.3b | 256 | `7fdc872c` | `pbillrd.zip` |
| 82s129.3c | 256 | `cc1657e5` | `pbillrd.zip` |

### Files for Perfect Billiard (bootleg) (`pbillrdbl`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| 7-27128.8n | 32,768 | `f9ef8bcd` | `pbillrdbl.zip` |
| 8-27256.8r | 65,536 | `63e85ec6` | `pbillrdbl.zip` |
| 9-27256.10n | 32,768 | `7ae4866f` | `pbillrdbl.zip` |
| 4-2764-128.3j | 16,384 | `23b864ac` | `pbillrdbl.zip` |
| 5-2764-128.3h | 16,384 | `3dbfb790` | `pbillrdbl.zip` |
| 6-2764-128.3f | 16,384 | `b80032a9` | `pbillrdbl.zip` |
| 1-27125-64.3r | 8,192 | `3296b9d9` | `pbillrd.zip` |
| 3-27128-64.3m | 8,192 | `3dca8e4b` | `pbillrd.zip` |
| 2-27128-64.3n | 8,192 | `ee76b079` | `pbillrd.zip` |
| dm74s287n.3a | 256 | `44802169` | `pbillrd.zip` |
| dm74s287n.4d | 256 | `69ca07cc` | `pbillrd.zip` |
| dm74s287n.4a | 256 | `145f950a` | `pbillrd.zip` |
| dm74s287n.3d | 256 | `43d24e17` | `pbillrd.zip` |
| dm74s287n.3b | 256 | `7fdc872c` | `pbillrd.zip` |
| dm74s287n.3c | 256 | `cc1657e5` | `pbillrd.zip` |

### Files for Perfect Billiard (`pbillrd`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| pb.18 | 16,384 | `9e6275ac` |
| pb.7 | 32,768 | `dd438431` |
| pb.9 | 16,384 | `089ce80a` |
| pb.4 | 16,384 | `2f4d4dd3` |
| pb.5 | 16,384 | `9dfccbd3` |
| pb.6 | 16,384 | `b5c3f6f6` |
| 10619.3r | 8,192 | `3296b9d9` |
| 10621.3m | 8,192 | `3dca8e4b` |
| 10620.3n | 8,192 | `ee76b079` |
| 82s129.3a | 256 | `44802169` |
| 82s129.4d | 256 | `69ca07cc` |
| 82s129.4a | 256 | `145f950a` |
| 82s129.3d | 256 | `43d24e17` |
| 82s129.3b | 256 | `7fdc872c` |
| 82s129.3c | 256 | `cc1657e5` |

### Notes

- Free Kick (bootleg set 1): never dumped: `pal16l8.q10.bin`, `pal16l8.r1.bin`, `pal16l8.s1.bin`.
- Free Kick (bootleg set 3): in the MAME zip but not used by the core: `n82s123an`.
- Oigas (bootleg): never dumped: `8748.bin`.

<a name="gomoku"></a>

## Gomoku Narabe Renju

Core: [Gomoku](Gomoku)

### Files for Gomoku Narabe Renju (`gomoku`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| rj_1.7a | 4,096 | `ed20d539` |
| rj_2.7c | 4,096 | `26a28516` |
| rj_3.7d | 4,096 | `d05db072` |
| rj_4.7f | 4,096 | `6e3d1c18` |
| rj_5.4e | 2,048 | `eaf541b4` |
| rj_6.4r | 4,096 | `ed26ae36` |
| rj_7.3c | 4,096 | `d1ed1365` |
| rj_prom.1m | 32 | `5da2f2bd` |
| rj_prom.1l | 32 | `fe4ef393` |
| rj_prom.8n | 256 | `9ba43222` |
| rj_prom.7p | 256 | `5b5464f8` |
| rj_prom.7r | 256 | `3004585a` |

### Notes

- Gomoku Narabe Renju: in the MAME zip but not used by the core: `rj_prom.9k`.

<a name="grandcross"></a>

## Grand Cross

Core: [GrandCross](GrandCross)

### Files for Grand Cross (v1.02F) (`gcpinbal`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 2_excellent.u43 | 524,288 | `d174bd7f` |
| 3_excellent.u45 | 524,288 | `0511ad56` |
| 4_excellent.u46 | 524,288 | `e0f3a1b4` |
| u1 | 1,048,576 | `afa459bb` |
| u6 | 1,048,576 | `c3f024e5` |
| 1_excellent.u10 | 131,072 | `79321550` |
| u13 | 2,097,152 | `62f3952f` |
| u55 | 524,288 | `b3063351` |
| u56 | 2,097,152 | `092b2c0f` |

### Files for Power Flipper Pinball Shooting (v1.33) (`pwrflip`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| p.f_1.33.u43 | 524,288 | `d760c987` |
| p.f.u45 | 524,288 | `6ad1a457` |
| p.f.u46 | 524,288 | `e0f3a1b4` |
| u1 | 1,048,576 | `afa459bb` |
| u6 | 1,048,576 | `c3f024e5` |
| p.f.u10 | 131,072 | `50e34549` |
| u13 | 2,097,152 | `62f3952f` |
| u55 | 524,288 | `b3063351` |
| u56 | 2,097,152 | `092b2c0f` |

### Notes

- Grand Cross (v1.02F); Power Flipper Pinball Shooting (v1.33): never dumped: `a.u72`, `b.u73`.

<a name="blockchallenger"></a>

## G.T. Block Challenger / TV Game 8080

Core: [BlockChallenger](BlockChallenger)

### Files for G.T. Block Challenger (`blockch`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 1.62 | 1,024 | `94edc2dc` |
| 2.61 | 1,024 | `e29d4d60` |
| 3.60 | 1,024 | `9b15f0fc` |
| 4.59 | 1,024 | `edf84910` |

### Files for TV Game 8080 (`tvgm8080`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 1 | 1,024 | `1665afec` |
| 2 | 1,024 | `86314a5e` |
| 3 | 1,024 | `7c8d1319` |
| 4 | 1,024 | `bf3423a8` |

<a name="gundealer"></a>

## Gun Dealer

Core: [GunDealer](GunDealer)

### Files for Gun Dealer (Japan) (`gundealrt`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| 1.3j | 65,536 | `1d951292` | `gundealrt.zip` |
| 3.6p | 65,536 | `01f99de2` | `gundealr.zip` |
| 2.6b | 131,072 | `508ed0d0` | `gundealrt.zip` |

### Files for Gun Dealer (Yam! Yam!? hardware, set 1) (`gundealrbl`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| 29.2.am27c512.f10 | 65,536 | `7981751e` | `gundealrbl.zip` |
| 30.3.am27c512.d16 | 65,536 | `01f99de2` | `gundealr.zip` |
| 22.1.d27c010.a16 | 131,072 | `7874ec41` | `gundealr.zip` |

### Files for Gun Dealer (Yam! Yam!? hardware, set 2) (`gundealrbl2`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| gd2.512 | 65,536 | `91be1d98` | `gundealrbl2.zip` |
| gd3.512 | 65,536 | `01f99de2` | `gundealr.zip` |
| gd1.010 | 131,072 | `7cbb2b1e` | `gundealrbl2.zip` |

### Files for Gun Dealer (alt card set) (`gundealra`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| gundeala.1.3j | 65,536 | `d87e24f1` |
| gundeala.3.6p | 65,536 | `836cf1a3` |
| gundeala.2.6b | 131,072 | `4b5fb53c` |

### Files for Gun Dealer (`gundealr`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 1.3j | 65,536 | `5797e830` |
| 3.6p | 65,536 | `01f99de2` |
| 2.6b | 131,072 | `7874ec41` |

### Notes

- Gun Dealer (Japan); Gun Dealer (alt card set); Gun Dealer: never dumped: `82s129.7i`, `82s135.7l`.
- Gun Dealer (Yam! Yam!? hardware, set 1): never dumped: `ep320pc.jed`.
- Gun Dealer (Yam! Yam!? hardware, set 1): in the MAME zip but not used by the core: `4.82s129.7e`.

<a name="halleyscomet"></a>

## Halley's Comet

Core: [HalleysComet](HalleysComet)

### Files for Halley's Comet '87 (`halleysc87`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| a62-17.30 | 16,384 | `fa2a58a6` | `halleysc87.zip` |
| a62-18.31 | 16,384 | `f3a078e6` | `halleysc87.zip` |
| a62-19.52 | 16,384 | `e8bb695c` | `halleysc87.zip` |
| a62-20.50 | 16,384 | `59ed52cd` | `halleysc87.zip` |
| a62_13.5 | 8,192 | `7ce290db` | `halleysc.zip` |
| a62_14.4 | 8,192 | `ea74b1a2` | `halleysc.zip` |
| a62_12.78 | 16,384 | `c5834a7a` | `halleysc.zip` |
| a62_10.77 | 16,384 | `3ae7231e` | `halleysc.zip` |
| a62_08.80 | 16,384 | `b9210dbe` | `halleysc.zip` |
| a62_06.79 | 16,384 | `600be9ca` | `halleysc87.zip` |
| a62_11.89 | 16,384 | `d0e9974e` | `halleysc.zip` |
| a62_09.88 | 16,384 | `e93ef281` | `halleysc.zip` |
| a62_07.91 | 16,384 | `64c95e8b` | `halleysc.zip` |
| a62_05.90 | 16,384 | `c3c877ef` | `halleysc.zip` |

### Files for Halley's Comet (Japan) (`halleyscja`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| a62_01.30 | 16,384 | `a5e82b3e` | `halleysc.zip` |
| a62_02.31 | 16,384 | `25f5bcd3` | `halleysc.zip` |
| a62_03.52 | 16,384 | `8e90a97b` | `halleyscja.zip` |
| a62_04.50 | 16,384 | `fad74dfe` | `halleysc.zip` |
| a62_13.5 | 8,192 | `7ce290db` | `halleysc.zip` |
| a62_14.4 | 8,192 | `ea74b1a2` | `halleysc.zip` |
| a62_12.78 | 16,384 | `c5834a7a` | `halleysc.zip` |
| a62_10.77 | 16,384 | `3ae7231e` | `halleysc.zip` |
| a62_08.80 | 16,384 | `b9210dbe` | `halleysc.zip` |
| a62_06.79 | 16,384 | `600be9ca` | `halleyscja.zip` |
| a62_11.89 | 16,384 | `d0e9974e` | `halleysc.zip` |
| a62_09.88 | 16,384 | `e93ef281` | `halleysc.zip` |
| a62_07.91 | 16,384 | `64c95e8b` | `halleysc.zip` |
| a62_05.90 | 16,384 | `c3c877ef` | `halleysc.zip` |

### Files for Halley's Comet (Japan, prototype) (`halleyscjp`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| p_0_19f8.30 | 16,384 | `10acefe8` | `halleyscjp.zip` |
| p_1_87b4.31 | 16,384 | `1fe05cff` | `halleyscjp.zip` |
| p_2_aaaa.52 | 16,384 | `de4a14f0` | `halleyscjp.zip` |
| p_3_0341.50 | 16,384 | `b4b2b4f1` | `halleyscjp.zip` |
| s1_3d02.5 | 8,192 | `7ce290db` | `halleysc.zip` |
| s2_213d.4 | 8,192 | `ea74b1a2` | `halleysc.zip` |
| ic-78_3441.78 | 16,384 | `c5834a7a` | `halleysc.zip` |
| ic-77_a097.77 | 16,384 | `3ae7231e` | `halleysc.zip` |
| ic-80_7f98.80 | 16,384 | `b9210dbe` | `halleysc.zip` |
| ic-79_9383.79 | 16,384 | `600be9ca` | `halleyscjp.zip` |
| ic-89_ef2b.89 | 16,384 | `d0e9974e` | `halleysc.zip` |
| ic-88_a03d.88 | 16,384 | `e93ef281` | `halleysc.zip` |
| ic-91_8b4c.91 | 16,384 | `64c95e8b` | `halleysc.zip` |
| ic-90_057c.90 | 16,384 | `c3c877ef` | `halleysc.zip` |

### Files for Halley's Comet (Japan, rev 1) (`halleyscj`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| a62_01.30 | 16,384 | `a5e82b3e` | `halleysc.zip` |
| a62_02.31 | 16,384 | `25f5bcd3` | `halleysc.zip` |
| a62_03-1.52 | 16,384 | `e2fffbe4` | `halleyscj.zip` |
| a62_04.50 | 16,384 | `fad74dfe` | `halleysc.zip` |
| a62_13.5 | 8,192 | `7ce290db` | `halleysc.zip` |
| a62_14.4 | 8,192 | `ea74b1a2` | `halleysc.zip` |
| a62_12.78 | 16,384 | `c5834a7a` | `halleysc.zip` |
| a62_10.77 | 16,384 | `3ae7231e` | `halleysc.zip` |
| a62_08.80 | 16,384 | `b9210dbe` | `halleysc.zip` |
| a62_06.79 | 16,384 | `600be9ca` | `halleyscj.zip` |
| a62_11.89 | 16,384 | `d0e9974e` | `halleysc.zip` |
| a62_09.88 | 16,384 | `e93ef281` | `halleysc.zip` |
| a62_07.91 | 16,384 | `64c95e8b` | `halleysc.zip` |
| a62_05.90 | 16,384 | `c3c877ef` | `halleysc.zip` |

### Files for Halley's Comet (US) (`halleysc`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| a62_01.30 | 16,384 | `a5e82b3e` |
| a62_02.31 | 16,384 | `25f5bcd3` |
| a62-15.52 | 16,384 | `e65d8312` |
| a62_04.50 | 16,384 | `fad74dfe` |
| a62_13.5 | 8,192 | `7ce290db` |
| a62_14.4 | 8,192 | `ea74b1a2` |
| a62_12.78 | 16,384 | `c5834a7a` |
| a62_10.77 | 16,384 | `3ae7231e` |
| a62_08.80 | 16,384 | `b9210dbe` |
| a62-16.79 | 16,384 | `1165a622` |
| a62_11.89 | 16,384 | `d0e9974e` |
| a62_09.88 | 16,384 | `e93ef281` |
| a62_07.91 | 16,384 | `64c95e8b` |
| a62_05.90 | 16,384 | `c3c877ef` |

### Notes

- Halley's Comet '87; Halley's Comet (Japan); Halley's Comet (Japan, prototype); Halley's Comet (Japan, rev 1); Halley's Comet (US): in the MAME zip but not used by the core: `a26-13.109`, `a26-13.110`, `a26-13.111`.

<a name="hyhoo"></a>

## Hayaoshi Taisen Quiz Hyhoo 1 and 2

Core: [Hyhoo](Hyhoo)

### Files for Hayaoshi Taisen Quiz Hyhoo (Japan) (`hyhoo`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| hyhoo.1 | 32,768 | `c2852861` |
| hyhoo.2 | 65,536 | `1fffcc84` |
| hy1506-1.1i | 524,288 | `42c9fa34` |
| hy1506-1.2i | 524,288 | `4c14972f` |
| hy1506-1.3i | 524,288 | `4a18c783` |
| hy1506-1.4i | 524,288 | `df26de46` |
| hyhoo.3 | 65,536 | `b641c5a6` |

### Files for Hayaoshi Taisen Quiz Hyhoo 2 (Japan) (`hyhoo2`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| hyhoo2.2 | 32,768 | `d8733cdc` |
| hyhoo2.1 | 32,768 | `4a1d9493` |
| hyhoo2.3 | 65,536 | `d7e82b23` |
| hy1506-1.1i | 524,288 | `42c9fa34` |
| hy1506-1.2i | 524,288 | `4c14972f` |
| hy1506-1.3i | 524,288 | `4a18c783` |
| hy1506-1.4i | 524,288 | `df26de46` |
| hyhoo2.s01 | 65,536 | `20f93ff0` |
| hyhoo2.s02 | 65,536 | `82a2b590` |
| hyhoo2.s03 | 65,536 | `a921b5ba` |
| hyhoo2.s04 | 65,536 | `ea389c82` |
| hyhoo2.s05 | 65,536 | `89ca44fa` |
| hyhoo2.s06 | 65,536 | `f9bebf40` |
| hyhoo2.s07 | 65,536 | `3a219376` |
| hyhoo2.s08 | 65,536 | `ac008d3f` |
| hyhoo2.s09 | 65,536 | `5b364a79` |
| hyhoo2.s10 | 65,536 | `944b01bb` |
| hyhoo2.s11 | 65,536 | `5f4e455b` |
| hyhoo2.s12 | 65,536 | `92a07b8a` |

<a name="himeshikibu"></a>

## Himeshikibu / Android

Core: [Himeshikibu](Himeshikibu)

### Files for Android (prototype, early build) (`androidpo`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| mitsubishi__ad1__m5l27256k.toppcb.k1 | 32,768 | `25ab85eb` |
| mitsubishi__ad-3__m5l27256k.toppcb.g1 | 32,768 | `6cf5f48a` |
| mitsubishi__ad2__m5l27256k.toppcb.j1 | 32,768 | `e41426be` |
| mitsubishi__ad-4__m5l27256k.toppcb.n6 | 32,768 | `13c38fe4` |
| mitsubishi__ad-5__m5l27512k.toppcb.f5 | 65,536 | `4c72a930` |
| mitsubishi__ad-6__m5l27512k.botpcb.def9 | 65,536 | `5e42984e` |
| mitsubishi__ad-7__m5l27512k.botpcb.bc9 | 65,536 | `611ff400` |

### Files for Android (prototype, later build) (`androidp`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| andr1.bin | 32,768 | `fff04130` |
| andr3.bin | 32,768 | `112d5123` |
| andr4.bin | 32,768 | `65f5e98b` |
| andr5.bin | 65,536 | `0a0b44c0` |
| andr6.bin | 65,536 | `122b7dd1` |
| andr7.bin | 65,536 | `fc0f9234` |

### Files for Himeshikibu (Japan) (`himesiki`)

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

### Notes

- Android (prototype, early build): in the MAME zip but not used by the core: `ricoh_7a2_19__epl10p8bp_japan_i.f1.jed`, `ricoh_7a2_19__epl10p8bp_japan_m.j3.jed`.

<a name="imolagp"></a>

## Imola Grand Prix

Core: [ImolaGP](ImolaGP)

### Files for Imola Grand Prix (set 1) (`imolagp`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 03.bin | 2,048 | `a8be1c83` |
| 01.bin | 2,048 | `aa6fc1ea` |
| 04.bin | 2,048 | `c45c459c` |
| 02.bin | 2,048 | `a80e193b` |
| 12.bin | 2,048 | `f9658100` |
| 08.bin | 2,048 | `3a23a90e` |
| 11.bin | 2,048 | `5252e22e` |
| 07.bin | 2,048 | `ce3459ff` |
| 10.bin | 2,048 | `a043ded9` |
| 06.bin | 2,048 | `3ff5997d` |
| 09.bin | 2,048 | `b5eb210e` |
| 05.bin | 2,048 | `f59e426e` |

### Files for Imola Grand Prix (set 2) (`imolagpo`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| yd.bin | 2,048 | `5eb61bb7` |
| yc.bin | 2,048 | `f7468a3b` |
| yb.bin | 2,048 | `9f21506e` |
| ya.bin | 2,048 | `23fbcf14` |
| xx.bin | 1,024 | `059d6294` |
| xm.bin | 1,024 | `64ebb7de` |
| xc.bin | 1,024 | `397fd1f3` |
| xi.bin | 1,024 | `ef54efa2` |
| xy.bin | 1,024 | `fea8e31e` |
| xd.bin | 1,024 | `0c601fc9` |
| xs.bin | 1,024 | `5d15ac52` |
| xa.bin | 1,024 | `a95f5461` |
| xp.bin | 1,024 | `4b6d63ef` |
| xo.bin | 1,024 | `c1d7f67c` |
| xr.bin | 1,024 | `8a8667aa` |
| xe.bin | 1,024 | `e0e81120` |

<a name="indy800"></a>

## Indy 800

Core: [Indy800](Indy800)

### Files for Indy 800 (`indy800`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 003186.p6 | 512 | `b3443354` |
| 003187.f7 | 32 | `01dca5b9` |

### Notes

- Indy 800: never dumped: `003188.e5`, `003189.f4`.
- Indy 800: 288 bytes come from the game file itself, not from a zip (two PROMs that were never dumped, recreated from the manual).

<a name="joinem"></a>

## Joinem / Uncle Poo / Super Triv / Lover Boy

Core: [Joinem](Joinem)

### Files for Joinem (`joinem`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| join1.r0 | 8,192 | `b5b2e2cc` |
| join2.r2 | 8,192 | `bcf140e6` |
| join3.r4 | 8,192 | `fe04e4d4` |
| join7.s0 | 4,096 | `bb8a7814` |
| join4.p3 | 4,096 | `4964c82c` |
| join5.p2 | 4,096 | `ae78fa89` |
| join6.p1 | 4,096 | `2b533261` |
| l82s129.11n | 256 | `7b724211` |
| h82s129.12n | 256 | `2e81c5ff` |

### Files for Lover Boy (`loverboy`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| lover.r0 | 8,192 | `ffec4e41` |
| lover.r2 | 8,192 | `04052262` |
| lover.r4 | 8,192 | `ce5f3b49` |
| lover.r6 | 4,096 | `839d79b7` |
| lover.s0 | 4,096 | `ec38111c` |
| lover.p3 | 8,192 | `1a519c8f` |
| lover.p2 | 8,192 | `e465372f` |
| lover.p1 | 8,192 | `cda0d87e` |
| color.n11 | 512 | `cf4a16ae` |
| color.n12 | 512 | `4b11ac21` |

### Files for Super Triv (English questions) (`striv`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| s.triv_p1.2f | 4,096 | `dcf5da6e` |
| s.triv_p2.3f | 4,096 | `921610ba` |
| pr3.5f (bad dump) | 4,096 | `c36f0e21` |
| s.triv_cp4.6f | 4,096 | `0dc98a97` |
| s.triv_c3.7e | 4,096 | `2f4b0570` |
| s.triv_c2.6e | 4,096 | `e21bd3ab` |
| s.triv_c1.5e | 4,096 | `2c2c7282` |
| s.triv_sound.5a | 4,096 | `b7ddf84f` |
| s.triv.5a | 4,096 | `8f982a9c` |
| s.triv.4a | 4,096 | `8f982a9c` |
| s.triv.2a | 4,096 | `7ad4358e` |
| s.triv.1a | 4,096 | `8f60229b` |
| s.triv_ts0.u6 | 32,768 | `796849da` |
| s.triv_ts1.u7 | 32,768 | `059d4900` |
| s.triv_ts2.u8 | 32,768 | `184159aa` |
| s.triv_ta0.u9 | 32,768 | `c4eb7f2e` |
| s.triv_ta1.u10 | 32,768 | `3d9a136f` |
| s.triv_ta2.u11 | 32,768 | `8fa557b2` |
| s.triv_te0.u12 | 32,768 | `3f5d1c4b` |
| s.triv_te1.u13 | 32,768 | `6ae2bf3a` |
| s.triv_tg0.u14 | 32,768 | `8fc9c76d` |
| s.triv_tg1.u15 | 32,768 | `981a2a43` |

### Files for Super Triv (French questions) (`strivf`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| pr1.f2 | 4,096 | `dcf5da6e` | `striv.zip` |
| pr2.4f | 4,096 | `921610ba` | `striv.zip` |
| pr3.5f | 4,096 | `c36f0e21` | `striv.zip` |
| pr4.6f | 4,096 | `0dc98a97` | `striv.zip` |
| bc3.7e | 4,096 | `83f03885` | `strivf.zip` |
| bc2.6e | 4,096 | `75f18361` | `strivf.zip` |
| bc1.5e | 4,096 | `0d150385` | `strivf.zip` |
| snd.5a | 4,096 | `b7ddf84f` | `striv.zip` |
| chr3.5a | 4,096 | `8f982a9c` | `striv.zip` |
| chr2.4a | 4,096 | `8f982a9c` | `striv.zip` |
| chr1.2a | 4,096 | `7ad4358e` | `striv.zip` |
| chr0.1a | 4,096 | `8f60229b` | `striv.zip` |
| rom.u6 | 32,768 | `a32d7a28` | `strivf.zip` |
| rom.u7 | 32,768 | `bc44ae18` | `strivf.zip` |
| tbfd2.u8 | 32,768 | `9572984a` | `strivf.zip` |
| tbfd3.u9 | 32,768 | `d904a2f1` | `strivf.zip` |
| tbfl0.u10 | 32,768 | `680264a2` | `strivf.zip` |
| tbfl1.u11 | 32,768 | `33e99d00` | `strivf.zip` |
| tbfl2.u12 | 32,768 | `2e7a941f` | `strivf.zip` |
| tbft0.u13 | 32,768 | `7d2e5e89` | `strivf.zip` |
| tbft1.u14 | 32,768 | `d36246cf` | `strivf.zip` |
| tbfd1.u15 | 32,768 | `745db398` | `strivf.zip` |

### Files for Uncle Poo (`unclepoo`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 01.f17 | 8,192 | `92fb238c` |
| 02.f14 | 8,192 | `b99214ef` |
| 03.f11 | 8,192 | `a136af97` |
| 04.f09 | 8,192 | `c4bcd414` |
| 08.c15 | 4,096 | `fd84106b` |
| 07.h04 | 8,192 | `e2f73e99` |
| 06.j04 | 8,192 | `94b5f676` |
| 05.k04 | 8,192 | `64026934` |
| diatec_l.bin | 256 | `b04d466a` |
| diatec_h.bin | 256 | `938601b1` |

### Notes

- Super Triv (English questions): marked in MAME as a bad dump: `pr3.5f`.
- Super Triv (French questions): in the MAME zip but not used by the core: `tbfd0.u21`.
- Lover Boy: the game file changes 2 bytes after loading for its unknown protection, as MAME does.

<a name="jollyjogger"></a>

## Jolly Jogger / Frog & Spiders

Core: [JollyJogger](JollyJogger)

### Files for Frog & Spiders (bootleg?) (`fspiderb`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 1.5l | 4,096 | `3679cab1` |
| 2.8b | 4,096 | `6e543acf` |
| 3.8c | 4,096 | `f74f83d9` |
| 4.8e | 4,096 | `26add629` |
| 5.8f | 4,096 | `0457de7b` |
| 6.8h | 4,096 | `329d4716` |
| 7.8j | 4,096 | `a7d8fc3c` |
| 8.1c | 4,096 | `4e39abad` |
| 9.2c | 4,096 | `04dd1604` |
| 10.5h | 4,096 | `d4bce323` |
| 11.7h | 4,096 | `7ab56309` |
| 82s123.1f | 32 | `cda6001a` |

### Files for Jolly Jogger (`jollyjgr`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| kd14.8a | 4,096 | `404cfa2b` |
| kd15.8b | 4,096 | `4cdc4c8b` |
| kd16.8c | 4,096 | `a2fa3500` |
| kd17.8d | 4,096 | `a5ab8c89` |
| kd18.8e | 4,096 | `8547c9a7` |
| kd19.8f | 4,096 | `2d0ed544` |
| kd20.8h | 4,096 | `017a0e5a` |
| kd21.8j | 4,096 | `e4faed01` |
| kd09.1c | 2,048 | `ecafd535` |
| kd10.2c | 2,048 | `e40fc594` |
| kd11.5h | 2,048 | `d686245c` |
| kd12.7h | 2,048 | `d69cbb4e` |
| kd13.1f | 4,096 | `4f4e4e13` |

<a name="joshivolleyball"></a>

## Joshi Volleyball

Core: [JoshiVolleyball](JoshiVolleyball)

### Files for Joshi Volleyball (`josvolly`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| aa2-1.2c | 8,192 | `27f740a5` |
| aa1-2.2d | 8,192 | `3e02e3e1` |
| aa0-3.2e | 8,192 | `72843ffe` |
| aa1-4.2f | 8,192 | `22c1466e` |
| aa3-12.2h | 4,096 | `3796bbf6` |
| aa0-13.2j | 8,192 | `58cc89ac` |
| aa0-14.4j | 8,192 | `436fe91f` |
| aa003.bin | 1,024 | `68b399d9` |
| aa008.bin | 1,024 | `68b399d9` |
| aa0-10.9n | 8,192 | `207c4f42` |
| aa1-11.9p | 4,096 | `c130464a` |
| aa0-6.9e | 8,192 | `c2c2401a` |
| aa0-7.9f | 8,192 | `da836231` |
| aa0-8.9h | 8,192 | `a0426d57` |
| a1.10k | 256 | `09f7b56a` |
| a2.9k | 256 | `852eceac` |
| a3.9j | 256 | `1312718b` |
| a4.8c | 256 | `1dcec967` |

### Notes

- Joshi Volleyball: in the MAME zip but not used by the core: `003.4e`, `004.4d`, `005.3h`.

<a name="joyfulroad"></a>

## Joyful Road / Munch Mobile

Core: [JoyfulRoad](JoyfulRoad)

### Files for Joyful Road (Japan) (`joyfulr`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| m1j.10e | 8,192 | `1fe86e25` |
| m2j.10d | 8,192 | `b144b9a6` |
| mu.2j | 8,192 | `420adbd4` |
| s1.10a | 4,096 | `c0bcc301` |
| s2.10b | 4,096 | `96aa11ca` |
| b1.2c | 4,096 | `8ce3a403` |
| b2.2b | 4,096 | `0df28913` |
| f1j.1g | 8,192 | `93c3c17e` |
| f2j.3g | 8,192 | `b3fb5bd2` |
| f3j.5g | 8,192 | `772a7527` |
| h | 8,192 | `332584de` |
| a2001.clr | 256 | `1b16b907` |

### Files for Munch Mobile (US) (`mnchmobl`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| m1.10e | 8,192 | `a4bebc6a` | `mnchmobl.zip` |
| m2.10d | 8,192 | `f502d466` | `mnchmobl.zip` |
| mu.2j | 8,192 | `420adbd4` | `joyfulr.zip` |
| s1.10a | 4,096 | `c0bcc301` | `joyfulr.zip` |
| s2.10b | 4,096 | `96aa11ca` | `joyfulr.zip` |
| b1.2c | 4,096 | `8ce3a403` | `joyfulr.zip` |
| b2.2b | 4,096 | `0df28913` | `joyfulr.zip` |
| f1.1g | 8,192 | `b75411d4` | `mnchmobl.zip` |
| f2.3g | 8,192 | `539a43ba` | `mnchmobl.zip` |
| f3.5g | 8,192 | `ec996706` | `mnchmobl.zip` |
| h | 8,192 | `332584de` | `joyfulr.zip` |
| a2001.clr | 256 | `1b16b907` | `joyfulr.zip` |

<a name="koikoi"></a>

## Koi Koi / Koi Koi Part 2

Core: [KoiKoi](KoiKoi)

### Files for Koi Koi (`koikoi`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| ic56 | 4,096 | `52cad277` |
| ic55 | 4,096 | `d171dd19` |
| ic54 | 4,096 | `b2b90632` |
| ka.ic33 | 4,096 | `181fb265` |
| kb.ic26 | 4,096 | `6b416ee1` |
| kc.ic18 | 4,096 | `016d9b11` |
| prom.ic23 | 256 | `de68cb19` |

### Files for Koi Koi Part 2 (`koikoip2`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| ic56 | 4,096 | `bdc68f9d` |
| ic55 | 4,096 | `fe09248a` |
| ic54 | 4,096 | `925fc57c` |
| ic33 | 4,096 | `9e4d563b` |
| ic26 | 4,096 | `79cb1e93` |
| ic18 | 4,096 | `c209362d` |
| prom.ic23 | 256 | `f1d169a6` |

### Notes

- Koi Koi; Koi Koi Part 2: never dumped: `prom.x`.
- Koi Koi; Koi Koi Part 2: in the MAME zip but not used by the core: `pal16r8-10_pink.ic9`, `pal16r8-10_green.ic15`, `pal16r8a_yellow.ic8`, `pal16r8a_brown.ic11`, `pal16r8a_red.ic10`.

<a name="ladyfrog"></a>

## Lady Frog / Touche Me

Core: [LadyFrog](LadyFrog)

### Files for Lady Frog (`ladyfrog`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 2.107 | 65,536 | `fa4466e6` |
| 1.115 | 32,768 | `b0932498` |
| 3.32 | 65,536 | `8a27fc0a` |
| 4.33 | 65,536 | `e1a137d3` |
| 5.34 | 65,536 | `7816925f` |
| 6.8 | 65,536 | `61b3baaa` |
| 7.9 | 65,536 | `88aaff58` |
| 8.10 | 65,536 | `8c73baa1` |

### Files for Touche Me (set 1) (`toucheme`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 2.ic107 | 65,536 | `26f4580b` |
| 1.ic115 | 32,768 | `902589aa` |
| 3.ic32 | 65,536 | `223b4435` |
| 4.ic33 | 65,536 | `96dcc2f3` |
| 5.ic34 | 65,536 | `b8667a6b` |
| 6.ic8 | 65,536 | `d257382f` |
| 7.ic9 | 65,536 | `feb1b974` |
| 8.ic10 | 65,536 | `fc6808bf` |

### Files for Touche Me (set 2, harder) (`touchemea`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| 2.ic107 | 65,536 | `4e72312d` | `touchemea.zip` |
| 1.ic115 | 32,768 | `902589aa` | `toucheme.zip` |
| 3.ic32 | 65,536 | `223b4435` | `toucheme.zip` |
| 4.ic33 | 65,536 | `96dcc2f3` | `toucheme.zip` |
| 5.ic34 | 65,536 | `b8667a6b` | `toucheme.zip` |
| 6.ic8 | 65,536 | `d257382f` | `toucheme.zip` |
| 7.ic9 | 65,536 | `feb1b974` | `toucheme.zip` |
| 8.ic10 | 65,536 | `fc6808bf` | `toucheme.zip` |

<a name="looping"></a>

## Looping / Sky Bumper

Core: [Looping](Looping)

### Files for Looping (Europe) (`looping`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| loop551.bin | 4,096 | `d6bb6db6` |
| loop552.bin | 4,096 | `bc32956d` |
| loop553.bin | 4,096 | `5f8b9aed` |
| loop554b.bin | 4,096 | `381a9625` |
| loop555.bin | 4,096 | `0ef4c922` |
| loop556.bin | 4,096 | `3419a5d5` |
| loop557.bin | 4,096 | `d430e287` |
| loopc13.bin | 4,096 | `ff9ac4ec` |
| loopa13.bin | 4,096 | `1de29f25` |
| loopa11.bin | 4,096 | `61c74c79` |
| cop420-njd_n | 1,024 | `d47fecec` |
| loopaa8.bin | 2,048 | `ef3284ac` |
| loopaa6.bin | 2,048 | `c434c14c` |
| loopvp1.bin | 32 | `6a0c7d87` |

### Files for Looping (US, set 1) (`loopingu`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| vli3.5a | 8,192 | `1ac3ccdf` | `loopingu.zip` |
| vli1.2a | 8,192 | `97755fd4` | `loopingu.zip` |
| l056-6.9a | 8,192 | `548afa52` | `loopingu.zip` |
| vli9-5.8a | 8,192 | `5d122f86` | `loopingu.zip` |
| i-o.13c | 2,048 | `21e9350c` | `loopingu.zip` |
| i-o.13a | 4,096 | `1de29f25` | `looping.zip` |
| i-o.11a | 4,096 | `61c74c79` | `looping.zip` |
| cop420 | 1,024 | `d47fecec` | `looping.zip` |
| log2.8a | 2,048 | `ef3284ac` | `looping.zip` |
| log1-9-3.6a | 2,048 | `c434c14c` | `looping.zip` |
| 18s030.11b | 32 | `6a0c7d87` | `looping.zip` |

### Files for Looping (US, set 2) (`loopingua`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| vli3.5a | 8,192 | `1ac3ccdf` | `loopingua.zip` |
| vli-4-3 | 4,096 | `f32cae2b` | `loopingua.zip` |
| vli-8-4 | 4,096 | `611e1dbf` | `loopingua.zip` |
| l056-6.9a | 8,192 | `548afa52` | `loopingua.zip` |
| vli9-5.8a | 8,192 | `5d122f86` | `loopingua.zip` |
| i-o-v2.13c | 2,048 | `09765ebe` | `loopingua.zip` |
| i-o.13a | 4,096 | `1de29f25` | `looping.zip` |
| i-o.11a | 4,096 | `61c74c79` | `looping.zip` |
| cop420 | 1,024 | `d47fecec` | `looping.zip` |
| log2.8a | 2,048 | `ef3284ac` | `looping.zip` |
| log1-9-3.6a | 2,048 | `c434c14c` | `looping.zip` |
| 18s030.11b | 32 | `6a0c7d87` | `looping.zip` |

### Files for Looping (US, set 3) (`loopingub`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| lo12-1.2a | 4,096 | `711873ed` | `loopingub.zip` |
| lo12-2.4a | 4,096 | `7427edf2` | `loopingub.zip` |
| vli-4-3.5a | 4,096 | `f32cae2b` | `loopingub.zip` |
| vli-2-4.7a | 4,096 | `ebf41af1` | `loopingub.zip` |
| lo56-5.8a | 4,096 | `b377386d` | `loopingub.zip` |
| lo56-6.9a | 4,096 | `2b85355f` | `loopingub.zip` |
| vli-3-7.10a | 4,096 | `bd7a2106` | `loopingub.zip` |
| 2v-v.13c | 4,096 | `ff9ac4ec` | `looping.zip` |
| v-2.13a | 4,096 | `1de29f25` | `looping.zip` |
| 11a | 4,096 | `61c74c79` | `looping.zip` |
| cop420-njd_n | 1,024 | `d47fecec` | `looping.zip` |
| 8a | 2,048 | `ef3284ac` | `looping.zip` |
| 6a | 2,048 | `c434c14c` | `looping.zip` |
| tbp18s030.11b | 32 | `6a0c7d87` | `looping.zip` |

### Files for Looping (US, set 4) (`loopinguc`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| lo401.a2 | 4,096 | `55106ad6` | `loopinguc.zip` |
| lo402.a4 | 4,096 | `f257b6da` | `loopinguc.zip` |
| lo403.a5 | 4,096 | `984cfdd7` | `loopinguc.zip` |
| lo404.a7 | 4,096 | `5c88d100` | `loopinguc.zip` |
| lo405.a8 | 4,096 | `cf091131` | `loopinguc.zip` |
| lo406.a9 | 4,096 | `601708bd` | `loopinguc.zip` |
| lo407.a10 | 4,096 | `587f2320` | `loopinguc.zip` |
| lo40a.c13 | 4,096 | `ff9ac4ec` | `looping.zip` |
| lo40a.a13 | 4,096 | `1de29f25` | `looping.zip` |
| lo40a.a11 | 4,096 | `61c74c79` | `looping.zip` |
| cop420-njd_n | 1,024 | `d47fecec` | `looping.zip` |
| video.a8 | 2,048 | `ef3284ac` | `looping.zip` |
| video.a6 | 2,048 | `c434c14c` | `looping.zip` |
| tbp18s030.b11 | 32 | `6a0c7d87` | `looping.zip` |

### Files for Sky Bumper (`skybump`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| cpu.5a | 8,192 | `dca38df0` |
| cpu.2a | 8,192 | `6bcc211a` |
| cpu.9a | 8,192 | `c7a50797` |
| cpu.8a | 8,192 | `a718c6f2` |
| snd.13c | 2,048 | `21e9350c` |
| snd.13a | 4,096 | `1de29f25` |
| snd.11a | 4,096 | `61c74c79` |
| cop420 | 1,024 | `d47fecec` |
| vid.8a | 2,048 | `459ccc55` |
| vid.6a | 2,048 | `12ebbe74` |
| vid.clr | 32 | `6a0c7d87` |

### Notes

- Looping (US, set 4): never dumped: `looping.b6`.

<a name="madalien"></a>

## Mad Alien

Core: [MadAlien](MadAlien)

### Files for Mad Alien (set 1) (`madalien`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| m7.3f | 2,048 | `4d12f89d` |
| m6.3hj | 2,048 | `1bc4a57b` |
| m5.3k | 2,048 | `8db99572` |
| m4.3l | 2,048 | `fba671af` |
| m3.4f | 2,048 | `1aad640d` |
| m2.4hj | 2,048 | `cbd533a0` |
| m1.4k | 2,048 | `ad654b1d` |
| m0.4l | 2,048 | `cf7aa787` |
| m8.4de | 1,024 | `cfd19dab` |
| m9.3de | 1,024 | `48f30f24` |
| ma-.2bc | 1,024 | `aab16446` |
| mf.4h | 1,024 | `e9cba773` |
| mc.3k | 1,024 | `2daadfb7` |
| md.3l | 1,024 | `3ee1287a` |
| me.3m | 1,024 | `45a5c201` |
| mb-.5cd | 2,048 | `cb801e49` |
| mg.7e | 32 | `3395b31f` |

### Files for Mad Alien (set 2) (`madaliena`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| mk-6.c4 | 2,048 | `90be68af` | `madaliena.zip` |
| mj-6.4e | 2,048 | `aba10cbb` | `madaliena.zip` |
| m7-6.3f | 2,048 | `c3af484c` | `madaliena.zip` |
| m6-6.3hj | 2,048 | `78ca5a87` | `madaliena.zip` |
| m5-6.3k | 2,048 | `070e81ea` | `madaliena.zip` |
| m4-6.3l | 2,048 | `98225cb0` | `madaliena.zip` |
| m3-6.4f | 2,048 | `52fea0fc` | `madaliena.zip` |
| m2-6.4hj | 2,048 | `dba6c4f6` | `madaliena.zip` |
| m1-6.4k | 2,048 | `06991af6` | `madaliena.zip` |
| m0-6.4l | 2,048 | `57752b47` | `madaliena.zip` |
| m8-1.4de | 1,024 | `46162e7e` | `madaliena.zip` |
| m9-1.3de | 1,024 | `4175f5c4` | `madaliena.zip` |
| ma-.2bc | 1,024 | `aab16446` | `madalien.zip` |
| mf.4h | 2,048 | `5c1e1602` | `madaliena.zip` |
| mc.3k | 2,048 | `75072223` | `madaliena.zip` |
| me.3l | 2,048 | `740f606d` | `madaliena.zip` |
| md.3m | 2,048 | `7813dd11` | `madaliena.zip` |
| mb-.5cd | 2,048 | `cb801e49` | `madalien.zip` |
| prom.7e | 32 | `e622396a` | `madaliena.zip` |

### Files for Mad Alien (set 2, alt gfx) (`madalienb`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| mk-6.c4 | 2,048 | `90be68af` | `madalienb.zip` |
| mj-6.4e | 2,048 | `aba10cbb` | `madalienb.zip` |
| m7-6.3f | 2,048 | `c3af484c` | `madalienb.zip` |
| m6-6.3hj | 2,048 | `78ca5a87` | `madalienb.zip` |
| m5-6.3k | 2,048 | `070e81ea` | `madalienb.zip` |
| m4-6.3l | 2,048 | `98225cb0` | `madalienb.zip` |
| m3-6.4f | 2,048 | `52fea0fc` | `madalienb.zip` |
| m2-6.4hj | 2,048 | `dba6c4f6` | `madalienb.zip` |
| m1-6.4k | 2,048 | `06991af6` | `madalienb.zip` |
| m0-6.4l | 2,048 | `57752b47` | `madalienb.zip` |
| m8-1.4de | 1,024 | `46162e7e` | `madalienb.zip` |
| m9-1.3de | 1,024 | `4175f5c4` | `madalienb.zip` |
| ma-.2bc | 1,024 | `aab16446` | `madalien.zip` |
| mf-1.4h | 1,024 | `9b04c446` | `madalienb.zip` |
| mc-1.3k (bad dump) | 1,024 | `2710c47e` | `madalienb.zip` |
| me-1.3l | 1,024 | `7328a425` | `madalienb.zip` |
| md-1.3m | 1,024 | `b5329929` | `madalienb.zip` |
| mb-.5cd | 2,048 | `cb801e49` | `madalien.zip` |
| prom.7e | 32 | `e622396a` | `madalienb.zip` |

### Notes

- Mad Alien (set 2, alt gfx): marked in MAME as a bad dump: `mc-1.3k`.

<a name="jongbou"></a>

## Mahjong Block Jongbou 1 and 2

Core: [Jongbou](Jongbou)

### Files for Mahjong Block Jongbou (Japan) (`jongbou`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| p2.a13 | 65,536 | `ee59e67a` |
| p1.a15 | 65,536 | `1ab6803e` |
| p7.i1 | 32,768 | `88d74794` |
| p6.l15 | 65,536 | `1facee65` |
| p5.k15 | 65,536 | `db0ad6bb` |
| p4.j15 | 65,536 | `56842cfa` |
| r.k2 | 256 | `0563235a` |
| g.k1 | 256 | `81fc51f2` |
| b.k3 | 256 | `6dfeba56` |
| h.l9 | 256 | `e6e93b0b` |
| l.l10 | 256 | `51676dac` |
| p3.i15 | 8,192 | `8c09cd2a` |

### Files for Mahjong Block Jongbou 2 (Japan) (`jongbou2`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| j.b1_ver.2.13a.27c512 | 65,536 | `22e18446` |
| j.b2_ver.2.16a.27c512 | 65,536 | `c30d0030` |
| j.b7.1i.27256 | 32,768 | `88d74794` |
| j.b6.16l.27c512 | 65,536 | `71c53f95` |
| j.b5.16k.27c512 | 65,536 | `d68b6412` |
| j.b24.16j.27c512 | 65,536 | `7dad0bda` |
| 2.l2.82s129a | 256 | `aa5c9b97` |
| 1.l1.82s129a | 256 | `15e45cf2` |
| 3.l3.82s129a | 256 | `90de80ca` |
| 4.l9.82s129a | 256 | `a2c6204a` |
| 5.l10.82s129a | 256 | `f7cdebee` |
| j.b3.16i.2764 | 8,192 | `d13a1c02` |

### Notes

- Mahjong Block Jongbou (Japan); Mahjong Block Jongbou 2 (Japan): never dumped: `alpha.mcu`.

<a name="mahjongsatsujinjiken"></a>

## Mahjong Satsujin Jiken / Telephone Mahjong

Core: [MahjongSatsujinJiken](MahjongSatsujinJiken)

### Files for Mahjong Satsujin Jiken (Japan 881017) (`msjiken`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| msjn_11.bin | 65,536 | `723499ef` |
| msjn_12.bin | 65,536 | `810e299e` |
| msjn_01.bin | 65,536 | `42dc6211` |
| msjn_02.bin | 65,536 | `3bc29b14` |
| msjn_03.bin | 65,536 | `442c838d` |
| msjn_04.bin | 65,536 | `42aff870` |
| msjn_05.bin | 65,536 | `50735648` |
| msjn_06.bin | 65,536 | `76b72d64` |
| msjn_07.bin | 65,536 | `aabd0c75` |
| msjn_08.bin | 65,536 | `c87ef18a` |
| msjn_10r.bin | 65,536 | `274700d2` |
| msjn_10.bin | 65,536 | `4c1deff9` |
| msjn_04r.bin | 65,536 | `cac5a5cf` |
| msjn_05r.bin | 65,536 | `a2200fb2` |
| msjn_06r.bin | 65,536 | `528061b1` |
| msjn_07r.bin | 65,536 | `d2d2dae6` |
| msjn_08r.bin | 65,536 | `dec0e799` |
| msjn_09r.bin | 65,536 | `552167d9` |
| msjn_09.bin | 65,536 | `df62249e` |

### Files for Telephone Mahjong (Japan 890111) (`telmahjn`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| telm_03.bin | 65,536 | `851bff09` |
| telm_02.bin | 65,536 | `5b278b68` |
| telm_01.bin | 65,536 | `06f00282` |
| telm_04.bin | 65,536 | `54114564` |
| telm_05.bin | 65,536 | `369b2c83` |
| telm_06.bin | 65,536 | `790e8016` |
| telm_07.bin | 65,536 | `55ee68e8` |
| telm_08.bin | 65,536 | `f0928fb0` |
| telm_09.bin | 65,536 | `ecc99d13` |
| telm_10.bin | 65,536 | `2036f1bd` |
| telm_11.bin | 65,536 | `1cc59a34` |
| telm_12.bin | 65,536 | `ea719867` |
| telm_13.bin | 65,536 | `e23049d2` |
| telm_14.bin | 65,536 | `61e773c0` |
| telm_15.bin | 65,536 | `c062cf30` |
| telm_16.bin | 65,536 | `ceb37abd` |
| telm_17.bin | 65,536 | `5e0cab0c` |
| telm_18.bin | 65,536 | `8ca01f4e` |
| telm_19.bin | 65,536 | `07362f98` |
| telm_m1.bin | 262,144 | `2199e3e9` |

<a name="marinedate"></a>

## Marine Date

Core: [MarineDate](MarineDate)

### Files for Marine Date (`marinedt`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| mg01.3d | 2,048 | `ad09f04d` |
| mg02.4d | 2,048 | `555a2b0f` |
| mg03.5d | 2,048 | `2abc79b3` |
| mg04.6d | 2,048 | `be928364` |
| mg05.7d | 2,048 | `44cd114a` |
| mg06.9d | 2,048 | `a7e2c69b` |
| mg07.10d | 2,048 | `b85d1f9a` |
| mg11.1f | 2,048 | `50d66dd7` |
| mg10.3f | 2,048 | `b41251e3` |
| mg09.4f | 2,048 | `f4c349ca` |
| mg12.6c | 4,096 | `7c6486d5` |
| mg13.6h | 4,096 | `17817044` |
| mg14.2a | 32 | `f75f4e3a` |
| mg15.1a | 32 | `cd3ab489` |
| mg16.4e | 32 | `92c868bc` |
| mg17.bpr | 32 | `13261a02` |

<a name="epostristar"></a>

## Megadon / Eeekk! and other Epos games

Core: [EposTristar](EposTristar)

### Files for Beastie Feastie (`beastf`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| u_1__beastie__feastie__b09084.m5l2764k.u1 | 8,192 | `820d4019` |
| u_2__beastie__feastie__b09084.m5l2764k.u2 | 8,192 | `967405d8` |
| u_3__beastie__feastie__b09084.m5l2764k.u3 | 8,192 | `3edb5381` |
| u_4__beastie__feastie__b09084.m5l2764k.u4 | 8,192 | `c8cd9640` |
| beastf.nv | 4,096 | `98017b09` |

### Files for Catapult (`catapult`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| co3223.u10 | 4,096 | `50abcfd2` |
| co3223.u09 | 4,096 | `fd5a9a1c` |
| co3223.u08 (bad dump) | 4,096 | `4bfc36f3` |
| co3223.u07 | 4,096 | `4113bb99` |
| co3223.u06 | 4,096 | `966bb9f5` |
| co3223.u05 | 4,096 | `65f9fb9a` |
| co3223.u04 | 4,096 | `648453bc` |
| co3223.u11 | 2,048 | `08fb8c28` |
| co3223.u66 | 32 | `e7de76a7` |

### Files for Eeekk! (`eeekk`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| u10_e12063.u10 | 4,096 | `edd05de2` |
| u9_e12063.u9 | 4,096 | `6f57114a` |
| u8_e12063.u8 | 4,096 | `bcb0ebbd` |
| u7_e12063.u7 | 4,096 | `a0df8f77` |
| u6_e12063.u6 | 4,096 | `61953b0a` |
| u5_e12063.u5 | 4,096 | `4c22c6d9` |
| u4_e12063.u4 | 4,096 | `3d341208` |
| u11_e12063.u11 | 2,048 | `417faff0` |
| 74s288.u66 | 32 | `f2078c38` |

### Files for IGMO (`igmo`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| u10_igmo_i05134.u10 | 4,096 | `a9f691a4` |
| u9_igmo_i05134.u9 | 4,096 | `3c133c97` |
| u8_igmo_i05134.u8 | 4,096 | `5692f8d8` |
| u7_igmo_i05134.u7 | 4,096 | `630ae2ed` |
| u6_igmo_i05134.u6 | 4,096 | `d3f20e1d` |
| u5_igmo_i05134.u5 | 4,096 | `e26bb391` |
| u4_igmo_i05134.u4 | 4,096 | `762a4417` |
| u11_igmo_i05134.u11 | 2,048 | `8c675837` |
| 82s123.u66 | 32 | `1ba03ffe` |

### Files for Megadon (`megadon`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 2732u10b.bin | 4,096 | `af8fbe80` |
| 2732u09b.bin | 4,096 | `097d1e73` |
| 2732u08b.bin | 4,096 | `526784da` |
| 2732u07b.bin | 4,096 | `5b060910` |
| 2732u06b.bin | 4,096 | `8ac8af6d` |
| 2732u05b.bin | 4,096 | `052bb603` |
| 2732u04b.bin | 4,096 | `9b8b7e92` |
| 2716u11b.bin | 2,048 | `599b8b61` |
| 74s288.bin | 32 | `c779ea99` |

### Files for Revenger '84 (newer) (`revngr84`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| u_1__revenger__r06254__=c=_epos_corp.m5l2764k.u1 | 8,192 | `308f231f` |
| u_2__revenger__r06254__=c=_epos_corp.m5l2764k.u2 | 8,192 | `e80bbfb4` |
| u_3__revenger__r06254__=c=_epos_corp.m5l2764k.u3 | 8,192 | `d9270929` |
| u_4__revenger__r06254__=c=_epos_corp.m5l2764k.u4 | 8,192 | `d6e6cfa8` |
| revngr84.nv | 4,096 | `a4417770` |

### Files for Revenger '84 (older) (`revenger`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| r06124.u1 (bad dump) | 8,192 | `fad1a2a5` | `revenger.zip` |
| r06124.u2 (bad dump) | 8,192 | `a8e0ee7b` | `revenger.zip` |
| r06124.u3 (bad dump) | 8,192 | `cca414a5` | `revenger.zip` |
| r06124.u4 (bad dump) | 8,192 | `0b81c303` | `revenger.zip` |
| revngr84.nv | 4,096 | `a4417770` | `revngr84.zip` |

### Files for Super Glob (`suprglob`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| u10 | 4,096 | `c0141324` |
| u9 | 4,096 | `58be8128` |
| u8 | 4,096 | `6d088c16` |
| u7 | 4,096 | `b2768203` |
| u6 | 4,096 | `976c8f46` |
| u5 | 4,096 | `340f5290` |
| u4 | 4,096 | `173bd589` |
| u11 | 2,048 | `d45b740d` |
| 82s123.u66 | 32 | `f4f6ddc5` |

### Files for The Dealer (`dealer`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| u1.bin | 8,192 | `e06f3563` |
| u2.bin | 8,192 | `726bbbd6` |
| u3.bin | 8,192 | `ab721455` |
| u4.bin | 8,192 | `ddb903e4` |
| dealer.nv | 4,096 | `a6f88459` |

### Files for The Glob (earlier) (`theglob2`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| 611293.u10 | 4,096 | `870af7ce` | `theglob2.zip` |
| 611293.u9 | 4,096 | `a3679782` | `theglob2.zip` |
| 611293.u8 | 4,096 | `67499d1a` | `theglob2.zip` |
| 611293.u7 | 4,096 | `55e53aac` | `theglob2.zip` |
| 611293.u6 | 4,096 | `c64ad743` | `theglob2.zip` |
| 611293.u5 | 4,096 | `f93c3203` | `theglob2.zip` |
| 611293.u4 | 4,096 | `ceea0018` | `theglob2.zip` |
| 611293.u11 | 2,048 | `6ac83f9b` | `theglob2.zip` |
| 82s123.u66 | 32 | `f4f6ddc5` | `suprglob.zip` |

### Files for The Glob (set 3) (`theglob3`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| theglob3.u10 | 4,096 | `969cfaf6` | `theglob3.zip` |
| theglob3.u9 | 4,096 | `8e6c010a` | `theglob3.zip` |
| theglob3.u8 | 4,096 | `1c1ca5c8` | `theglob3.zip` |
| theglob3.u7 | 4,096 | `a54b9d22` | `theglob3.zip` |
| theglob3.u6 | 4,096 | `5a6f82a9` | `theglob3.zip` |
| theglob3.u5 | 4,096 | `72f935db` | `theglob3.zip` |
| theglob3.u4 | 4,096 | `81db53ad` | `theglob3.zip` |
| theglob3.u11 | 2,048 | `0e2e6359` | `theglob3.zip` |
| 82s123.u66 | 32 | `f4f6ddc5` | `suprglob.zip` |

### Files for The Glob (`theglob`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| globu10.bin | 4,096 | `08fdb495` | `theglob.zip` |
| globu9.bin | 4,096 | `827cd56c` | `theglob.zip` |
| globu8.bin | 4,096 | `d1219966` | `theglob.zip` |
| globu7.bin | 4,096 | `b1649da7` | `theglob.zip` |
| globu6.bin | 4,096 | `b3457e67` | `theglob.zip` |
| globu5.bin | 4,096 | `89d582cd` | `theglob.zip` |
| globu4.bin | 4,096 | `7ee9fdeb` | `theglob.zip` |
| globu11.bin | 2,048 | `9e05dee3` | `theglob.zip` |
| 82s123.u66 | 32 | `f4f6ddc5` | `suprglob.zip` |

### Notes

- Catapult: marked in MAME as a bad dump: `co3223.u08`.
- Revenger '84 (newer); Revenger '84 (older): in the MAME zip but not used by the core: `dm74s288n.u60`.
- Revenger '84 (older): marked in MAME as a bad dump: `r06124.u1`, `r06124.u2`, `r06124.u3`, `r06124.u4`.

<a name="merlinsmoneymaze"></a>

## Merlin's Money Maze

Core: [MerlinsMoneyMaze](MerlinsMoneyMaze)

### Files for Merlin's Money Maze (`merlinmm`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| merlinmm.ic2 | 16,384 | `ea5b6590` |
| merlinmm.7h | 8,192 | `f7d535aa` |
| merl_sp.12c | 8,192 | `517ecd57` |
| merlinmm.3j | 32 | `d56e91f4` |
| pingpong.5h | 256 | `8456046a` |
| pingpong.11j | 256 | `09d96b08` |

<a name="metalfreezer"></a>

## Metal Freezer

Core: [MetalFreezer](MetalFreezer)

**BIOS and chip files:** `t5182.zip` with `t5182.rom` (8,192 bytes, CRC `d354c8fc`)

### Files for Metal Freezer (Japan) (`metlfrzr`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 1.15j | 32,768 | `f59b5fa2` |
| 2.14j | 65,536 | `21ecc248` |
| 3.4h | 32,768 | `36f88e54` |
| 10.5a | 65,536 | `3313e74a` |
| 12.7a | 65,536 | `6da5fda9` |
| 11.6a | 65,536 | `fa6490b8` |
| 13.9a | 65,536 | `a4f689ec` |
| 14.13a | 65,536 | `a9cd5225` |
| 16.11a | 65,536 | `92f2cb49` |
| 15.12a | 65,536 | `ce5c4c8b` |
| 17.10a | 65,536 | `3fec33f7` |
| t5182.rom, from `t5182.zip` | 8,192 | `d354c8fc` |

### Notes

- Metal Freezer (Japan): in the MAME zip but not used by the core: `n8s129a.7f`, `n82s135n.9c`, `pld3.14h.bin`, `pld8.4d.bin`.

<a name="miconkit"></a>

## Micon-Kit Part II / Space Micon Kit

Core: [MiconKit](MiconKit)

### Files for Micon-Kit Part II (`micon2`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| ufo_no_0 | 1,024 | `3eb5a299` |
| ufo_no_1 | 1,024 | `e796338e` |
| ufo_no_2 | 1,024 | `bf246cd7` |
| ufo_no_3 | 1,024 | `0e93b4f0` |

### Files for Space Micon Kit (`smiconk`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 1.1a | 1,024 | `927dfbb8` |
| 2.1b | 1,024 | `1d0f1474` |
| 3.1c | 1,024 | `b89cb388` |
| 4.1d | 1,024 | `a5897e6e` |
| 5.1e | 1,024 | `98db7810` |

<a name="mightyguy"></a>

## Mighty Guy

Core: [MightyGuy](MightyGuy)

### Files for Mighty Guy (`mightguy`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 1.2b | 16,384 | `bc8e4557` |
| 2.4b | 16,384 | `fb73d684` |
| 3.5b | 16,384 | `b14b6ab8` |
| 11.15b | 16,384 | `576183ea` |
| 10.ic2 | 32,768 | `1a5d2bb1` |
| 10.15g | 8,192 | `17874300` |
| 4.15c | 16,384 | `84d29e76` |
| 5.16c | 16,384 | `f7bb8d82` |
| 6.3g | 8,192 | `6ff88615` |
| 7.8g | 32,768 | `e79ea66f` |
| 8.3e | 8,192 | `29f6eb44` |
| 9.8e | 32,768 | `b9f64c6f` |
| clr.13d | 256 | `c4cf0bdd` |
| clr.14d | 256 | `5b3b8a9b` |
| clr.15d | 256 | `6c072a64` |
| clr.19d | 256 | `19b66ac6` |
| 2e | 256 | `d9c45126` |

### Notes

- Mighty Guy: in the MAME zip but not used by the core: `13b`.

<a name="minigolf"></a>

## Mini Golf

Core: [MiniGolf](MiniGolf)

### Files for Mini Golf (Atari, prototype) (`mgolf`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 33496-01.e1 | 2,048 | `9ea98f39` |
| 33497-01.j1 | 2,048 | `0f34962b` |
| 33498-01.c2 | 2,048 | `413b616e` |
| 33499-01.k1 | 2,048 | `e4566326` |
| 33500-01.e2 | 2,048 | `50bb1eb6` |
| 33501-01.m2 | 2,048 | `a66a6ff2` |
| 33502-01.j2 | 2,048 | `2177b041` |
| 33503-01.k2 | 2,048 | `db6ccbf6` |
| 33524-01.h8 | 512 | `bd0e3bb3` |
| 33525-01.f8 | 512 | `7b2bac96` |
| 33526-01.f5 | 256 | `feee59ad` |
| 33527-01.e5 | 256 | `d482bdf2` |

### Notes

- Mini Golf (Atari, prototype): in the MAME zip but not used by the core: `33756-01.m7`.

<a name="monkeymagic"></a>

## Monkey Magic

Core: [MonkeyMagic](MonkeyMagic)

### Files for Monkey Magic (`mmagic`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 1ai.2a | 1,024 | `ec772e2e` |
| 2ai.3a | 1,024 | `e5d482ca` |
| 3ai.4a | 1,024 | `e8d38deb` |
| 4ai.45a | 1,024 | `3048bd6c` |
| 5ai.5a | 1,024 | `2cab8f04` |
| 6h.6hi | 512 | `b6321b6f` |
| 7h.7hi | 512 | `9ec0e82c` |
| 6j.6jk | 512 | `7ce83302` |
| 7j.7jk | 512 | `b7eb8e1c` |

<a name="nightmare"></a>

## Night Mare

Core: [NightMare](NightMare)

### Files for Night Mare (Spain) (`nightmare`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| nm1-ia1.ic11 | 8,192 | `5d648f62` |
| nm1-ib1.ic12 | 8,192 | `c10695f7` |
| nm1-ic1.ic13 | 8,192 | `a3117246` |
| scl-1a1.ic5 | 8,192 | `4bba61af` |
| eeprom.ic7 | 64 | `7824e1f8` |

<a name="ohpaipee"></a>

## Oh! Paipee

Core: [OhPaipee](OhPaipee)

### Files for Oh! Paipee (Japan 890227) (`ohpaipee`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 02.3h | 65,536 | `2b6c9afc` |
| 01.2k | 65,536 | `6ea76e01` |
| 03.8c | 65,536 | `33b12763` |
| 04.8d | 65,536 | `303fcf10` |
| 05.8f | 65,536 | `ce394575` |
| 06.8f | 65,536 | `9d943b6e` |
| 07.8h | 65,536 | `40c25d2f` |
| 08.8j | 65,536 | `65520a0e` |
| 09.8k | 65,536 | `3f4940f9` |
| 10.8l | 65,536 | `325c80ff` |
| 11.8m | 65,536 | `d779661b` |

### Notes

- Oh! Paipee (Japan 890227): in the MAME zip but not used by the core: `4i.bin`.

<a name="panicroad"></a>

## Panic Road

Core: [PanicRoad](PanicRoad)

**BIOS and chip files:** `t5182.zip` with `t5182.rom` (8,192 bytes, CRC `d354c8fc`)

### Files for Panic Road (Germany) (`panicrg`)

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

### Files for Panic Road (Japan) (`panicr`)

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

<a name="parallelturn"></a>

## Parallel Turn

Core: [ParallelTurn](ParallelTurn)

### Files for Parallel Turn (`pturn`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| prom4.8d | 8,192 | `d3ae0840` |
| prom6.8b | 8,192 | `65f09c56` |
| prom5.7d | 8,192 | `de48afb4` |
| prom7.7b | 8,192 | `bfaeff9f` |
| prom9.5n | 4,096 | `8b4d944e` |
| prom1.8k | 4,096 | `10aba36d` |
| prom2.7k | 4,096 | `b8a4d94e` |
| prom3.6k | 4,096 | `9f51185b` |
| prom11.16f | 4,096 | `129122c6` |
| prom12.16h | 4,096 | `69b09323` |
| prom13.16k | 4,096 | `e9f67599` |
| prom14.16l | 8,192 | `ffaa0b8a` |
| prom15.16m | 8,192 | `41445155` |
| prom16.16p | 8,192 | `94814c5d` |
| prom_red.3p | 256 | `505fd8c2` |
| prom_grn.4p | 256 | `6a00199d` |
| prom_blu.4r | 256 | `7b4c5788` |
| prom10.16d | 8,192 | `a96e3c95` |

<a name="pinbo"></a>

## Pinbo / Lasso

Core: [Pinbo](Pinbo)

### Files for Lasso (`lasso`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| wm3 | 8,192 | `f93addd6` |
| wm4 | 8,192 | `77719859` |
| wmc | 4,096 | `8b4eb242` |
| wmb | 4,096 | `4658bcb9` |
| wma | 4,096 | `2e7de3e9` |
| wm5 | 4,096 | `7dc3ff07` |
| wm1 | 8,192 | `7db77256` |
| wm2 | 8,192 | `9e7d0b6f` |
| 82s123.69 | 32 | `1eabb04d` |
| 82s123.70 | 32 | `09060f8c` |

### Files for Pinbo (bootleg) (`pinbos`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| b4.bin | 8,192 | `d9452d4f` | `pinbos.zip` |
| b5.bin | 8,192 | `f80b204c` | `pinbos.zip` |
| b6.bin | 8,192 | `ae967d83` | `pinbos.zip` |
| b7.bin | 8,192 | `7a584b4e` | `pinbos.zip` |
| b8.bin | 8,192 | `32d1df14` | `pinbos.zip` |
| rom6.a1 | 16,384 | `74fe8e98` | `pinbo.zip` |
| rom8.c1 | 16,384 | `5a800fe7` | `pinbo.zip` |
| rom7.d1 | 16,384 | `327a3c21` | `pinbo.zip` |
| red.l10 | 256 | `e6c9ba52` | `pinbo.zip` |
| green.k10 | 256 | `1bf2d335` | `pinbo.zip` |
| blue.n10 | 256 | `e41250ad` | `pinbo.zip` |

### Files for Pinbo (set 1) (`pinbo`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| rom2.b7 | 8,192 | `9a185338` |
| rom3.e7 | 8,192 | `1cd1b3bd` |
| rom4.h7 | 8,192 | `ba043fa7` |
| rom5.j7 | 8,192 | `e71046c4` |
| rom1.s8 | 8,192 | `ca45a1be` |
| rom6.a1 | 16,384 | `74fe8e98` |
| rom8.c1 | 16,384 | `5a800fe7` |
| rom7.d1 | 16,384 | `327a3c21` |
| red.l10 | 256 | `e6c9ba52` |
| green.k10 | 256 | `1bf2d335` |
| blue.n10 | 256 | `e41250ad` |

### Files for Pinbo (set 2) (`pinboa`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| rom2.b7 | 8,192 | `9a185338` | `pinbo.zip` |
| 6.bin | 8,192 | `f80b204c` | `pinboa.zip` |
| 5.bin | 8,192 | `c57fe503` | `pinboa.zip` |
| 4.bin | 8,192 | `d632b598` | `pinboa.zip` |
| 8.bin | 8,192 | `32d1df14` | `pinboa.zip` |
| rom6.a1 | 16,384 | `74fe8e98` | `pinbo.zip` |
| rom8.c1 | 16,384 | `5a800fe7` | `pinbo.zip` |
| 2.bin | 16,384 | `33cac92e` | `pinboa.zip` |
| red.l10 | 256 | `e6c9ba52` | `pinbo.zip` |
| green.k10 | 256 | `1bf2d335` | `pinbo.zip` |
| blue.n10 | 256 | `e41250ad` | `pinbo.zip` |

<a name="pingpongking"></a>

## Ping-Pong King

Core: [PingPongKing](PingPongKing)

### Files for Ping-Pong King (`ppking`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| q1_1.a1 | 8,192 | `b74b2718` |
| q1_2.b1 | 8,192 | `1b1e4cd4` |
| q0_3.c1 | 8,192 | `6a7acf8e` |
| q0_4.d1 | 8,192 | `b83eb6d5` |
| q0_5.e1 | 16,384 | `4d2007e2` |
| q0_17.6f | 8,192 | `f7fe0d24` |
| q0_16.6e | 8,192 | `b1e32588` |
| q0_19.5n | 8,192 | `4bcf896d` |
| q0_18.5m | 8,192 | `89ba64f8` |
| q0_15.1r | 8,192 | `fbd33219` |
| q0_12.1j | 8,192 | `b1a44482` |
| q0_13.1k | 8,192 | `468f35e6` |
| q0_14.1m | 8,192 | `eed04a7f` |
| q0_6.k1 | 8,192 | `bb3d666c` |
| q0_7.l1 | 8,192 | `16a2550e` |
| q0_8.m1 | 8,192 | `41235b22` |
| q0_9.p1 | 8,192 | `74cc94b2` |
| q0_10.r1 | 8,192 | `af438cc6` |

### Notes

- Ping-Pong King: in the MAME zip but not used by the core: `q1`, `q2`.

<a name="popper"></a>

## Popper

Core: [Popper](Popper)

### Files for Popper (`popper`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| p1 | 8,192 | `56881b70` |
| p2 | 8,192 | `a054d9d2` |
| p3 | 8,192 | `6201928a` |
| p0 | 4,096 | `ef5f7c5b` |
| p4 | 8,192 | `86203349` |
| p5 | 8,192 | `a21ac194` |
| p6 | 8,192 | `d99fa790` |
| p.m3 | 32 | `713217aa` |
| p.m4 | 32 | `384de5c1` |

<a name="thepredators"></a>

## The Predators

Core: [ThePredators](ThePredators)

### Files for The Predators (prototype) (`predtors`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| u218.bin | 32,768 | `5ed16dc8` |
| u219.bin | 32,768 | `752c326b` |
| u220.bin | 32,768 | `e1371d17` |
| u237.bin | 32,768 | `8714876b` |
| u201.bin | 32,768 | `2ea40e11` |
| u203.bin | 32,768 | `9982e4bd` |
| u202.bin | 32,768 | `8deefb05` |
| u204.bin | 32,768 | `0a24750a` |
| u221.bin | 32,768 | `ce8d42ed` |
| u223.bin | 32,768 | `9b66c1ca` |
| u222.bin | 32,768 | `b795c4c2` |
| u224.bin | 32,768 | `bdba0ed9` |
| u240.bin | 32,768 | `3828b6bc` |
| u280.bin | 512 | `835d733a` |
| u281.bin | 512 | `700b24c1` |
| u282.bin | 512 | `a5005f9a` |
| u283.bin | 512 | `8368a869` |
| io_slave | 4,096 | `ccd186b0` |
| hawk_u84.bin | 32,768 | `49bf0180` |
| hawk_u83.bin | 32,768 | `c34704ce` |
| hawk_u95.bin | 32,768 | `49bf0180` |
| hawk_u96.bin | 32,768 | `c34704ce` |
| falcon_u84.bin | 32,768 | `49bf0180` |
| falcon_u83.bin | 32,768 | `c34704ce` |
| falcon_u95.bin | 32,768 | `49bf0180` |
| falcon_u96.bin | 32,768 | `c34704ce` |
| eagle_u84.bin | 32,768 | `49bf0180` |
| eagle_u83.bin | 32,768 | `c34704ce` |
| eagle_u95.bin | 32,768 | `49bf0180` |
| eagle_u96.bin | 32,768 | `c34704ce` |
| condor_u84.bin | 32,768 | `49bf0180` |
| condor_u83.bin | 32,768 | `c34704ce` |
| condor_u95.bin | 32,768 | `49bf0180` |
| condor_u96.bin | 32,768 | `c34704ce` |
| hawk_u77.bin | 32 | `c9bc35f1` |
| hawk_u78.bin | 32 | `3fb02480` |
| falcon_u77.bin | 32 | `c9bc35f1` |
| falcon_u78.bin | 32 | `3fb02480` |
| eagle_u77.bin | 32 | `c9bc35f1` |
| eagle_u78.bin | 32 | `3fb02480` |
| condor_u77.bin | 32 | `c9bc35f1` |
| condor_u78.bin | 32 | `3fb02480` |
| hawk_u4.bin | 512 | `f8aeaa23` |
| hawk_u5.bin | 512 | `f8aeaa23` |
| falcon_u4.bin | 512 | `f8aeaa23` |
| falcon_u5.bin | 512 | `f8aeaa23` |
| eagle_u4.bin | 512 | `f8aeaa23` |
| eagle_u5.bin | 512 | `f8aeaa23` |
| condor_u4.bin | 512 | `f8aeaa23` |
| condor_u5.bin | 512 | `f8aeaa23` |

<a name="tryout"></a>

## Pro Baseball Skill Tryout

Core: [Tryout](Tryout)

### Files for Pro Baseball Skill Tryout (Japan) (`tryout`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| ch10-1.bin | 16,384 | `d046231b` |
| ch11.bin | 16,384 | `4d00b6f0` |
| ch12.bin | 16,384 | `bcd221be` |
| ch00-1.bin | 16,384 | `8b33d968` |
| ch13.bin | 16,384 | `a9619c58` |
| ch09.bin | 16,384 | `9c5e275b` |
| ch08.bin | 16,384 | `88396abb` |
| ch07.bin | 16,384 | `901b5f5e` |
| ch06.bin | 16,384 | `d937e326` |
| ch05.bin | 16,384 | `27f0e7be` |
| ch04.bin | 16,384 | `019e0b75` |
| ch03.bin | 16,384 | `b87e2464` |
| ch02.bin | 16,384 | `62369772` |
| ch01.bin | 16,384 | `ee6d57b5` |
| ch14.bpr | 32 | `8ce19925` |

<a name="progressivemusictrivia"></a>

## Progressive Music Trivia / Super Trivia Master

Core: [ProgressiveMusicTrivia](ProgressiveMusicTrivia)

### Files for Progressive Music Trivia (Question set 1) (`promutrv`)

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

### Files for Progressive Music Trivia (Question set 2) (`promutrva`)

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

### Files for Progressive Music Trivia (Question set 3) (`promutrvb`)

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

### Files for Progressive Music Trivia (Question set 4) (`promutrvc`)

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

### Files for Super Trivia Master (`strvmstr`)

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

### Notes

- Progressive Music Trivia (Question set 3); Progressive Music Trivia (Question set 4): in the MAME zip but not used by the core: `pal16l8a-ep-0.u10`, `pal16l8a-ep-0.u9`.
- Super Trivia Master: marked in MAME as a bad dump: `stm64.prm`.
- Super Trivia Master: in the MAME zip but not used by the core: `stm63.prm`.

<a name="puzzlestar"></a>

## Puzzle Star / Sexy Boom

Core: [PuzzleStar](PuzzleStar)

### Files for Puzzle Star (Sang Ho Soft) (`pzlestar`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| rom01.bin | 131,072 | `0b327a3b` |
| rom02.bin | 131,072 | `dc859437` |
| rom03.bin | 131,072 | `f92b5624` |
| rom04.bin | 131,072 | `929e7491` |
| rom05.bin | 131,072 | `8c6f71e5` |
| rom06.bin | 131,072 | `84599227` |
| rom08.bin | 131,072 | `18d2bfe2` |
| rom07.bin | 131,072 | `6f64cc35` |
| rom09.bin | 131,072 | `19a31115` |
| rom10.bin | 131,072 | `c003328b` |
| rom11.bin | 131,072 | `d36c1f92` |
| rom12.bin | 131,072 | `baa82727` |
| rom13.bin | 131,072 | `8b4b6a2c` |

### Files for Sexy Boom (`sexyboom`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| rom1.bin | 131,072 | `7827a079` |
| rom2.bin | 131,072 | `7028aa61` |
| rom3.bin | 131,072 | `340edac9` |
| rom4.bin | 131,072 | `25f76d7f` |
| rom5.bin | 131,072 | `3a3dda85` |
| rom6.bin | 131,072 | `d0428a82` |
| rom7.bin | 131,072 | `2d2e4df2` |
| rom8.bin | 131,072 | `283ba870` |
| rom9.bin | 131,072 | `a78310f4` |
| rom10.bin | 131,072 | `b20fabd2` |
| rom11.bin | 131,072 | `e4aa16bc` |
| rom12.bin | 131,072 | `cd8b6b5d` |

<a name="quantum"></a>

## Quantum

Core: [Quantum](Quantum)

### Files for Quantum (prototype) (`quantump`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| quantump.2e | 8,192 | `176d73d3` | `quantump.zip` |
| quantump.3e | 8,192 | `12fc631f` | `quantump.zip` |
| quantump.2f | 8,192 | `b64fab48` | `quantump.zip` |
| quantump.3f | 8,192 | `a52a9433` | `quantump.zip` |
| quantump.2hj | 8,192 | `5b29cba3` | `quantump.zip` |
| quantump.3hj | 8,192 | `c64fc03a` | `quantump.zip` |
| quantump.2k | 8,192 | `854f9c09` | `quantump.zip` |
| quantump.3k | 8,192 | `1aac576c` | `quantump.zip` |
| quantump.2l | 8,192 | `1285b5e7` | `quantump.zip` |
| quantump.3l | 8,192 | `e19de844` | `quantump.zip` |
| 136002-125.6h | 256 | `5903af03` | `quantum.zip` |

### Files for Quantum (rev 1) (`quantum1`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| 136016-101.2e | 8,192 | `5af0bd5b` | `quantum1.zip` |
| 136016-106.3e | 8,192 | `f9724666` | `quantum1.zip` |
| 136016-102.2f | 8,192 | `408d34f4` | `quantum.zip` |
| 136016-107.3f | 8,192 | `63154484` | `quantum.zip` |
| 136016-103.2hj | 8,192 | `948f228b` | `quantum1.zip` |
| 136016-108.3hj | 8,192 | `e4c48e4e` | `quantum1.zip` |
| 136016-104.2k | 8,192 | `bf271e5c` | `quantum.zip` |
| 136016-109.3k | 8,192 | `d2894424` | `quantum.zip` |
| 136016-105.2l | 8,192 | `13ec512c` | `quantum.zip` |
| 136016-110.3l | 8,192 | `acb50363` | `quantum.zip` |
| 136002-125.6h | 256 | `5903af03` | `quantum.zip` |

### Files for Quantum (rev 2) (`quantum`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 136016-201.2e | 8,192 | `7e7be63a` |
| 136016-206.3e | 8,192 | `2d8f5759` |
| 136016-102.2f | 8,192 | `408d34f4` |
| 136016-107.3f | 8,192 | `63154484` |
| 136016-203.2hj | 8,192 | `bdc52fad` |
| 136016-208.3hj | 8,192 | `dab4066b` |
| 136016-104.2k | 8,192 | `bf271e5c` |
| 136016-109.3k | 8,192 | `d2894424` |
| 136016-105.2l | 8,192 | `13ec512c` |
| 136016-110.3l | 8,192 | `acb50363` |
| 136002-125.6h | 256 | `5903af03` |

### Notes

- Quantum (prototype); Quantum (rev 1); Quantum (rev 2): in the MAME zip but not used by the core: `cf2038n.1b`.

<a name="quasar"></a>

## Quasar

Core: [Quasar](Quasar)

### Files for Quasar (set 1) (`quasar`)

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

### Files for Quasar (set 2) (`quasara`)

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

<a name="quizpunch"></a>

## Quiz Punch 1 and 2

Core: [QuizPunch](QuizPunch)

### Files for Quiz Punch (`quizpun`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 15.u111 | 32,768 | `0ffe42d9` |
| 11.u117 | 65,536 | `13541476` |
| 12.u118 | 65,536 | `678b57c1` |
| 13.u119 | 65,536 | `9c0ee0de` |
| 14.u120 | 65,536 | `21c11262` |
| 05.u22 | 65,536 | `515f337e` |
| 68705p5.bin | 2,048 | `2e52bc67` |
| 04.u21 | 65,536 | `fa8d64f4` |
| 03.u20 | 65,536 | `8dda8167` |
| 09.u29 | 65,536 | `b9f28569` |
| 10.u30 | 65,536 | `db5762c0` |
| 06.u26 | 8,192 | `6d071b6d` |
| 07.u27 | 32,768 | `0f8b516e` |
| 08.u28 | 8,192 | `51c0c5cb` |
| 01.u1 | 65,536 | `58506040` |
| 02.u2 | 65,536 | `9294a19c` |

### Files for Quiz Punch II (`quizpun2`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| u111 | 32,768 | `14bdaffc` |
| u117 | 65,536 | `e9d1d05e` |
| u118 (bad dump) | 65,536 | `1f232707` |
| u119 | 65,536 | `c73b82f7` |
| u120 | 65,536 | `700648b8` |
| u22 | 65,536 | `f40768b5` |
| u2a | 8,192 | `13afc2bd` |
| u21 | 65,536 | `8ac86759` |
| u20 | 65,536 | `67640a46` |
| u29 | 65,536 | `cd8ff05b` |
| u30 | 65,536 | `8612b443` |
| u26 | 8,192 | `151de8af` |
| u27 | 8,192 | `2afdafea` |
| u28 | 8,192 | `c8bd85ad` |
| u1 | 65,536 | `58506040` |
| u2 | 65,536 | `9294a19c` |

### Notes

- Quiz Punch II: marked in MAME as a bad dump: `u118`.

<a name="r2dtank"></a>

## R2D Tank

Core: [R2DTank](R2DTank)

### Files for R2D Tank (`r2dtank`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| r2d1.1c | 2,048 | `20606a0f` |
| r2d2.1a | 4,096 | `7561c67f` |
| r2d3.2c | 4,096 | `fc53c538` |
| r2d4.2a | 4,096 | `56636225` |
| r2d5.7l | 2,048 | `c49bed15` |

<a name="redlineracer"></a>

## Redline Racer

Core: [RedlineRacer](RedlineRacer)

### Files for Redline Racer (2 players) (`redlin2p`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 02-13932-01.u23t | 65,536 | `ecdf0fbe` |
| 02-13931-01.u22t | 65,536 | `16d01978` |
| 02-13907-01.u3 | 16,384 | `b760d63e` |
| 02-13908-01.u4 | 16,384 | `a30739d3` |
| 02-13909-01.u5 | 16,384 | `aaf16ad7` |
| 02-13910-01.u6 | 16,384 | `d03469eb` |
| 02-13911-01.u7 | 16,384 | `8ee1f547` |
| 02-13912-01.u8 | 16,384 | `e5b57eac` |
| 02-13913-01.u9 | 16,384 | `02886071` |
| u17t | 65,536 | `8d26f221` |
| u28t | 65,536 | `7aa21b2c` |
| 02-13930-01.u93 | 16,384 | `0721f42e` |
| 02-13929-01.u94 | 16,384 | `1522e7b2` |
| 02-13928-01.u95 | 16,384 | `c321b5d1` |
| 02-13920-01.u70 | 16,384 | `f343d34a` |
| 02-13921-01.u92 | 16,384 | `c9ba8d41` |
| 02-13922-01.u69 | 16,384 | `276cfba0` |
| 02-13923-01.u91 | 16,384 | `4a88ea34` |
| 02-13924-01.u68 | 16,384 | `3995cb7e` |
| 02-13926-01.u67 | 16,384 | `daa30add` |
| 02-13927-01.u89 | 16,384 | `30e60fb5` |
| eeprom-redlin2p.bin | 128 | `e632970c` |

### Notes

- Redline Racer (2 players): never dumped: `pal16l8-2601.25t`.
- Redline Racer (2 players): in the MAME zip but not used by the core: `pl20x10-0501.u21`.

<a name="rockntread"></a>

## Rock'n Tread / Rock'n 2 / 3 / 4

Core: [RocknTread](RocknTread)

### Files for Rock'n 3 (Japan) (`rockn3`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| rock_n_3_vj-98344_1_v1.0 | 524,288 | `abc6ab4a` |
| rock_n_3_vj-98344_4_v1.0 | 524,288 | `3ecba46e` |
| rock_n_3_vj-98344_8_v1.0 | 2,097,152 | `468bf696` |
| rock_n_3_vj-98344_9_v1.0 | 2,097,152 | `8a61fc18` |
| rock_n_3_vj-98344_13_v1.0 | 2,097,152 | `e01bf471` |
| rock_n_3_vj-98344_6_v1.0 | 2,097,152 | `4e146de5` |
| rock_n_3_vj-98344_10_v1.0 | 524,288 | `8100039e` |
| mr99029-01.ic28 | 4,194,304 | `e2f69042` |
| mr99029-02.ic1 | 4,194,304 | `b328b18f` |
| mr99029-03.ic2 | 4,194,304 | `f46438e3` |
| mr99029-04.ic3 | 4,194,304 | `b979e887` |
| mr99029-05.ic4 | 4,194,304 | `0bb2c212` |
| mr99029-06.ic5 | 4,194,304 | `3116e437` |
| mr99029-07.ic6 | 4,194,304 | `26b37ef6` |
| mr99029-08.ic7 | 4,194,304 | `1dd3f4e3` |
| mr99029-09.ic8 | 4,194,304 | `a1b03d67` |
| mr99029-10.ic10 | 4,194,304 | `35107aac` |
| mr99029-11.ic11 | 4,194,304 | `059ec592` |
| mr99029-12.ic12 | 4,194,304 | `84d4badb` |
| mr99029-13.ic13 | 4,194,304 | `4527a9b7` |
| mr99029-14.ic14 | 4,194,304 | `bfa4b7ce` |
| mr99029-15.ic15 | 4,194,304 | `a2ccd2ce` |
| mr99029-16.ic16 | 4,194,304 | `95baf678` |
| mr99029-17.ic17 | 4,194,304 | `5883c84b` |
| mr99029-18.ic19 | 4,194,304 | `f92098ce` |
| mr99029-19.ic20 | 4,194,304 | `dbb2c228` |
| mr99029-20.ic21 | 4,194,304 | `9efdae1c` |
| mr99029-21.ic22 | 4,194,304 | `5f301b83` |

### Files for Rock'n 4 (Japan, prototype) (`rockn4`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| rock_n_4_vj-98344_1.bin | 524,288 | `c666caea` |
| rock_n_4_vj-98344_4.bin | 524,288 | `cc94e557` |
| rock_n_4_vj-98344_8.bin | 2,097,152 | `5eeae537` |
| rock_n_4_vj-98344_9.bin | 2,097,152 | `3fedddc9` |
| rock_n_4_vj-98344_13.bin | 2,097,152 | `ead41e79` |
| rock_n_4_vj-98344_6.bin | 2,097,152 | `eb16fc67` |
| rock_n_4_vj-98344_10.bin | 1,048,576 | `37d50259` |
| sound00 | 4,194,304 | `918ea8eb` |
| sound01 | 4,194,304 | `c548e51e` |
| sound02 | 4,194,304 | `ffda0253` |
| sound03 | 4,194,304 | `1f813af5` |
| sound04 | 4,194,304 | `035c4ff3` |
| sound05 | 4,194,304 | `0f01f7b0` |
| sound06 | 4,194,304 | `31574b1c` |
| sound07 | 4,194,304 | `388e2c91` |
| sound08 | 4,194,304 | `6e7e3f23` |
| sound09 | 4,194,304 | `39fa512f` |

### Files for Rock'n Tread (Japan) (`rockn`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| rock_n_1_vj-98344_1.bin | 524,288 | `4cf79e58` |
| rock_n_1_vj-98344_4.bin | 524,288 | `caa33f79` |
| rock_n_1_vj-98344_8.bin | 2,097,152 | `fa3f6f9c` |
| rock_n_1_vj-98344_9.bin | 2,097,152 | `3d12a688` |
| rock_n_1_vj-98344_13.bin | 2,097,152 | `261b99a0` |
| rock_n_1_vj-98344_6.bin | 1,048,576 | `5551717f` |
| rock_n_1_vj-98344_10.bin | 524,288 | `918663a8` |
| sound00 | 4,194,304 | `c354f753` |
| sound01 | 4,194,304 | `5b42999e` |
| sound02 | 4,194,304 | `8306f302` |
| sound03 | 4,194,304 | `3fda842c` |
| sound04 | 4,194,304 | `86d4f289` |
| sound05 | 4,194,304 | `f8dbf47d` |
| sound06 | 4,194,304 | `525aff97` |
| sound07 | 4,194,304 | `5bd8bb95` |
| sound08 | 4,194,304 | `304c1643` |
| sound09 | 4,194,304 | `78c22c56` |
| sound10 | 4,194,304 | `d5e8d8a5` |
| sound11 | 4,194,304 | `569ef4dd` |
| sound12 | 4,194,304 | `aae8d59c` |
| sound13 | 4,194,304 | `9ec1459b` |
| sound14 | 4,194,304 | `b26f9a81` |

### Files for Rock'n Tread (Japan, alternate) (`rockna`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| rock_n_1_vj-98344_1 | 524,288 | `6078fa48` | `rockna.zip` |
| rock_n_1_vj-98344_4 | 524,288 | `c8310bd0` | `rockna.zip` |
| rock_n_1_vj-98344_8.bin | 2,097,152 | `fa3f6f9c` | `rockn.zip` |
| rock_n_1_vj-98344_9.bin | 2,097,152 | `3d12a688` | `rockn.zip` |
| rock_n_1_vj-98344_13.bin | 2,097,152 | `261b99a0` | `rockn.zip` |
| rock_n_1_vj-98344_6.bin | 1,048,576 | `5551717f` | `rockn.zip` |
| rock_n_1_vj-98344_10.bin | 524,288 | `918663a8` | `rockn.zip` |
| sound00 | 4,194,304 | `c354f753` | `rockn.zip` |
| sound01 | 4,194,304 | `5b42999e` | `rockn.zip` |
| sound02 | 4,194,304 | `8306f302` | `rockn.zip` |
| sound03 | 4,194,304 | `3fda842c` | `rockn.zip` |
| sound04 | 4,194,304 | `86d4f289` | `rockn.zip` |
| sound05 | 4,194,304 | `f8dbf47d` | `rockn.zip` |
| sound06 | 4,194,304 | `525aff97` | `rockn.zip` |
| sound07 | 4,194,304 | `5bd8bb95` | `rockn.zip` |
| sound08 | 4,194,304 | `304c1643` | `rockn.zip` |
| sound09 | 4,194,304 | `78c22c56` | `rockn.zip` |
| sound10 | 4,194,304 | `d5e8d8a5` | `rockn.zip` |
| sound11 | 4,194,304 | `569ef4dd` | `rockn.zip` |
| sound12 | 4,194,304 | `aae8d59c` | `rockn.zip` |
| sound13 | 4,194,304 | `9ec1459b` | `rockn.zip` |
| sound14 | 4,194,304 | `b26f9a81` | `rockn.zip` |

### Files for Rock'n Tread 2 (Japan) (`rockn2`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| rock_n_2_vj-98344_1_v1.0 | 524,288 | `854b5a45` |
| rock_n_2_vj-98344_4_v1.0 | 524,288 | `4665bbd2` |
| rock_n_2_vj-98344_8_v1.0 | 2,097,152 | `673ce2c2` |
| rock_n_2_vj-98344_9_v1.0 | 2,097,152 | `9d3968cf` |
| rock_n_2_vj-98344_13_v1.0 | 2,097,152 | `e35c55b3` |
| rock_n_2_vj-98344_6_v1.0 | 2,097,152 | `241d7449` |
| rock_n_2_vj-98344_10_v1.0 | 524,288 | `ae74d5b3` |
| sound00 | 4,194,304 | `4e9611a3` |
| sound01 | 4,194,304 | `ec600f13` |
| sound02 | 4,194,304 | `8306f302` |
| sound03 | 4,194,304 | `3fda842c` |
| sound04 | 4,194,304 | `86d4f289` |
| sound05 | 4,194,304 | `f8dbf47d` |
| sound06 | 4,194,304 | `06f7bd63` |
| sound07 | 4,194,304 | `22f042f6` |
| sound08 | 4,194,304 | `dd294d8e` |
| sound09 | 4,194,304 | `8fedee6e` |
| sound10 | 4,194,304 | `01292f11` |
| sound11 | 4,194,304 | `20dc76ba` |
| sound12 | 4,194,304 | `11fff0bc` |
| sound13 | 4,194,304 | `2367dd18` |
| sound14 | 4,194,304 | `75ced8c0` |
| sound15 | 4,194,304 | `aeaca380` |
| sound16 | 4,194,304 | `21d50e32` |
| sound17 | 4,194,304 | `de785a2a` |
| sound18 | 4,194,304 | `18cabb1e` |
| sound19 | 4,194,304 | `33c89e53` |
| sound20 | 4,194,304 | `89c1b088` |
| sound21 | 4,194,304 | `13db74bd` |

<a name="rotaryfighter"></a>

## Rotary Fighter / Space Stranger

Core: [RotaryFighter](RotaryFighter)

### Files for Rotary Fighter (`rotaryf`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| krf-1.bin | 1,024 | `f7b2d3e6` |
| krf-2.bin | 1,024 | `be9f047a` |
| krf-3.bin | 1,024 | `c7629eb6` |
| krf-4.bin | 1,024 | `b4703093` |
| krf-5.bin | 1,024 | `ae233f07` |
| krf-6.bin | 1,024 | `e28b3713` |

### Files for Space Stranger 2 (`sstrangr2`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 4764.09 | 8,192 | `d88f86cc` |
| 2708.10 | 1,024 | `eba304c1` |
| 2708.15 | 1,024 | `c176a89d` |

### Files for Space Stranger (`sstrangr`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| hss-01.58 | 1,024 | `feec7600` |
| hss-02.59 | 1,024 | `7281ff0b` |
| hss-03.60 | 1,024 | `a09ec572` |
| hss-04.61 | 1,024 | `ec411aca` |
| hss-05.62 | 1,024 | `7b1b81dd` |
| hss-06.63 | 1,024 | `de383625` |
| hss-07.64 | 1,024 | `2e41d0f0` |
| hss-08.65 | 1,024 | `bd14d0b0` |

<a name="safarirally"></a>

## Safari Rally

Core: [SafariRally](SafariRally)

### Files for Safari Rally (Japan) (`safarirj`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| rl-01.9 | 1,024 | `cf7703c9` | `safarir.zip` |
| rl-02.1 | 1,024 | `1013ecd3` | `safarir.zip` |
| rl-03.10 | 1,024 | `84545894` | `safarir.zip` |
| rl-04.2 | 1,024 | `5dd12f96` | `safarir.zip` |
| rl-05.11 | 1,024 | `935ed469` | `safarirj.zip` |
| rl-06.3 | 1,024 | `24c1cd42` | `safarir.zip` |
| rl-08.43 | 1,024 | `d6a50aac` | `safarirj.zip` |
| rl-07.40 | 1,024 | `ba525203` | `safarir.zip` |

### Files for Safari Rally (World) (`safarir`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| rl-01.9 | 1,024 | `cf7703c9` |
| rl-02.1 | 1,024 | `1013ecd3` |
| rl-03.10 | 1,024 | `84545894` |
| rl-04.2 | 1,024 | `5dd12f96` |
| rl-09.11 | 1,024 | `d066b382` |
| rl-06.3 | 1,024 | `24c1cd42` |
| rl-10.43 | 1,024 | `c04466c6` |
| rl-07.40 | 1,024 | `ba525203` |

<a name="skyfox"></a>

## Sky Fox / Exerizer

Core: [SkyFox](SkyFox)

### Files for Exerizer (Japan) (`exerizer`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| 1.2v | 32,768 | `5df72a5d` | `exerizer.zip` |
| 2.3v | 32,768 | `e15e0263` | `skyfox.zip` |
| 9.5n | 32,768 | `0b283bf5` | `skyfox.zip` |
| 3-1.7w | 65,536 | `3a17a929` | `skyfox.zip` |
| 4.7u | 65,536 | `358053bb` | `skyfox.zip` |
| 5-1.7t | 65,536 | `c1215a6e` | `skyfox.zip` |
| 6.7s | 65,536 | `cc37e15d` | `skyfox.zip` |
| 7.7p | 65,536 | `c9bbfe5c` | `exerizer.zip` |
| 8.7n | 65,536 | `0e3edc49` | `skyfox.zip` |
| 10.5e | 32,768 | `19f58f9c` | `skyfox.zip` |
| r.1c | 256 | `79913c7f` | `skyfox.zip` |
| g.1b | 256 | `fb73d434` | `skyfox.zip` |
| b.1d | 256 | `60d2ab41` | `skyfox.zip` |

### Files for Exerizer (bootleg) (`exerizerb`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| 1-a | 32,768 | `5df72a5d` | `exerizerb.zip` |
| skyfox2.bin | 32,768 | `e15e0263` | `skyfox.zip` |
| skyfox9.bin | 32,768 | `0b283bf5` | `skyfox.zip` |
| 1-c | 65,536 | `450e9381` | `exerizerb.zip` |
| skyfox4.bin | 65,536 | `358053bb` | `skyfox.zip` |
| 1-e | 65,536 | `50a38c60` | `exerizerb.zip` |
| skyfox6.bin | 65,536 | `cc37e15d` | `skyfox.zip` |
| 1-g | 65,536 | `c9bbfe5c` | `exerizerb.zip` |
| skyfox8.bin | 65,536 | `0e3edc49` | `skyfox.zip` |
| skyfox10.bin | 32,768 | `19f58f9c` | `skyfox.zip` |
| sfoxrprm.bin | 256 | `79913c7f` | `skyfox.zip` |
| sfoxgprm.bin | 256 | `fb73d434` | `skyfox.zip` |
| sfoxbprm.bin | 256 | `60d2ab41` | `skyfox.zip` |

### Files for Sky Fox (`skyfox`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| skyfox1.bin | 32,768 | `b4d4bb6f` |
| skyfox2.bin | 32,768 | `e15e0263` |
| skyfox9.bin | 32,768 | `0b283bf5` |
| skyfox3.bin | 65,536 | `3a17a929` |
| skyfox4.bin | 65,536 | `358053bb` |
| skyfox5.bin | 65,536 | `c1215a6e` |
| skyfox6.bin | 65,536 | `cc37e15d` |
| skyfox7.bin | 65,536 | `fa2ab5b4` |
| skyfox8.bin | 65,536 | `0e3edc49` |
| skyfox10.bin | 32,768 | `19f58f9c` |
| sfoxrprm.bin | 256 | `79913c7f` |
| sfoxgprm.bin | 256 | `fb73d434` |
| sfoxbprm.bin | 256 | `60d2ab41` |

<a name="spacebugger"></a>

## Space Bugger

Core: [SpaceBugger](SpaceBugger)

### Files for Space Bugger (set 2) (`sbuggera`)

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

### Notes

- Space Bugger (set 2): marked in MAME as a bad dump: `bug_d10.u32`.

<a name="spaceforce"></a>

## Space Force / Meteoroids

Core: [SpaceForce](SpaceForce)

### Files for Meteoroids (`meteor`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| vm1 | 2,048 | `894fe9b1` |
| vm2 | 2,048 | `28685a68` |
| vm3 | 2,048 | `c88fb12a` |
| vm4 | 2,048 | `c5b073b9` |
| vm6 | 2,048 | `9969ec43` |
| vm7 | 2,048 | `39f43ac2` |
| vm8 | 2,048 | `a0508de3` |
| vm5 | 2,048 | `b14ccd57` |
| rm1v | 2,048 | `d621fe96` |
| rm2v | 2,048 | `b3981251` |
| gm1v | 2,048 | `d44617e8` |
| gm2v | 2,048 | `0997d945` |
| bm1v | 2,048 | `cc97c890` |
| bm2v | 2,048 | `2858cf5c` |

### Files for Meteors (`meteors`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| 1hz1_2.1ab | 2,048 | `86de2a63` | `meteors.zip` |
| 2hz1_2.1cd | 2,048 | `7ef2c421` | `meteors.zip` |
| 3hz1_2.2ab | 2,048 | `6d631f33` | `meteors.zip` |
| 4hz1_2.2cd | 2,048 | `48cb5acc` | `meteors.zip` |
| 6hz1_2.3cd | 2,048 | `39541265` | `meteors.zip` |
| 7hz1_2.4ab | 2,048 | `e718e807` | `meteors.zip` |
| mbv21_2.4cd | 2,048 | `f805c3cd` | `spcforce.zip` |
| vms.10l | 2,048 | `b14ccd57` | `meteors.zip` |
| rm1h1_2.6st | 2,048 | `409fef31` | `meteors.zip` |
| rm2h1_2.7st | 2,048 | `b3981251` | `meteors.zip` |
| gm1h1_2.6pr | 2,048 | `0b85c282` | `meteors.zip` |
| gm2h1_2.7pr | 2,048 | `0997d945` | `meteors.zip` |
| bm1h1_2.6nm | 2,048 | `f9501c8e` | `meteors.zip` |
| bm2h1_2.7nm | 2,048 | `2858cf5c` | `meteors.zip` |

### Files for Space Force (set 2) (`spcforc2`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| spacefor.1a | 2,048 | `ef6fdccb` | `spcforc2.zip` |
| spacefor.1c | 2,048 | `44bd1cdd` | `spcforc2.zip` |
| spacefor.2a | 2,048 | `fcbc7df7` | `spcforc2.zip` |
| vm4 | 2,048 | `c5b073b9` | `spcforc2.zip` |
| spacefor.3c | 2,048 | `9fd52301` | `spcforc2.zip` |
| spacefor.4a | 2,048 | `89aefc0a` | `spcforc2.zip` |
| m8v4f.4c | 2,048 | `f805c3cd` | `spcforce.zip` |
| vm5.k10 | 2,048 | `8820913c` | `spcforce.zip` |
| spacefor.6s | 2,048 | `848ae522` | `spcforc2.zip` |
| rm2v1.7s | 2,048 | `fbbfa05a` | `spcforce.zip` |
| spacefor.6p | 2,048 | `95446911` | `spcforc2.zip` |
| gm2v1.7p | 2,048 | `0cd89ce2` | `spcforce.zip` |
| bm1v2.6m | 2,048 | `130869ce` | `spcforce.zip` |
| bm2v1.7m | 2,048 | `472f0a9b` | `spcforce.zip` |

### Files for Space Force (set 1) (`spcforce`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| m1v4f.1a | 2,048 | `7da0d1ed` |
| m2v4f.1c | 2,048 | `25605bff` |
| m3v5f.2a | 2,048 | `6f879366` |
| m4v5f.2c | 2,048 | `7fbfabfa` |
| m6v4f.3c | 2,048 | `12128e9e` |
| m7v4f.4a | 2,048 | `978ad452` |
| m8v4f.4c | 2,048 | `f805c3cd` |
| vm5.k10 | 2,048 | `8820913c` |
| rm1v2.6s | 2,048 | `8e3490d7` |
| rm2v1.7s | 2,048 | `fbbfa05a` |
| gm1v2.6p | 2,048 | `4f574920` |
| gm2v1.7p | 2,048 | `0cd89ce2` |
| bm1v2.6m | 2,048 | `130869ce` |
| bm2v1.7m | 2,048 | `472f0a9b` |

<a name="spaceguerrilla"></a>

## Space Guerrilla

Core: [SpaceGuerrilla](SpaceGuerrilla)

### Files for Space Guerrilla (`spaceg`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 1.9a | 1,024 | `d6f80b0e` |
| 2.8a | 1,024 | `708b8eec` |
| 3.9b | 1,024 | `7f0b5cb4` |
| 4.8b | 1,024 | `8b40a154` |
| 5.9c | 1,024 | `5279241c` |
| 6.8c | 1,024 | `9b84fe3a` |
| 7.9d | 1,024 | `95279b25` |
| 8.8d | 1,024 | `6a824383` |
| 13.9g | 1,024 | `dccc386f` |
| 14.8g | 1,024 | `dc9a10c2` |
| 15.9h | 1,024 | `55e2950d` |
| 16.8h | 1,024 | `567259c4` |
| 74s288.6a | 32 | `ae1f4acd` |
| 74s288.6b | 32 | `ae1f4acd` |

<a name="specialforces"></a>

## Special Forces 1 and 2

Core: [SpecialForces](SpecialForces)

### Files for Special Forces - Kung Fu Commando (`spclforc`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 27128.8f | 16,384 | `1e9b8d26` |
| 2716.3n | 2,048 | `68c28bcb` |
| 2716.3p | 2,048 | `dfb18c81` |
| 2732.7c | 4,096 | `c1ea2b17` |
| 2732.7d | 4,096 | `fe5501f0` |
| 2732.7e | 4,096 | `f6a113bd` |
| 2732.7f | 4,096 | `42857a7a` |
| 82s126.2e | 256 | `b3751a25` |
| 82s126.2f | 256 | `1026d438` |
| 82s126.2n | 256 | `9735998d` |

### Files for Special Forces II (`spcfrcii`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| spfc2.8f | 16,384 | `87f9bb6c` |
| spfc2.3n | 2,048 | `7aba051a` |
| spfc2.3p | 2,048 | `efeed826` |
| spfc2.7c | 4,096 | `c1ea2b17` |
| spfc2.7d | 4,096 | `fe5501f0` |
| spfc2.7e | 4,096 | `f6a113bd` |
| spfc2.7f | 4,096 | `42857a7a` |
| spfc2.2e | 256 | `b3751a25` |
| spfc2.2f | 256 | `1026d438` |
| spfc2.2n | 256 | `9735998d` |

### Notes

- Special Forces - Kung Fu Commando; Special Forces II: never dumped: `pls153h.bin`.
- Special Forces - Kung Fu Commando; Special Forces II: in the MAME zip but not used by the core: `82s147.prm`.

<a name="strikebowling"></a>

## Strike Bowling

Core: [StrikeBowling](StrikeBowling)

### Files for Strike Bowling (`sbowling`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| kb01.6h | 4,096 | `dd5d411a` |
| kb02.5h | 4,096 | `75d3c45f` |
| kb03.3h | 4,096 | `955fbfb8` |
| kb05.9k | 2,048 | `4b4d9569` |
| kb06.7k | 2,048 | `d89ba78b` |
| kb07.6k | 2,048 | `9fb5db1a` |
| kb04.10k | 4,096 | `1c27adc1` |
| kb08.7m | 1,024 | `e949e441` |
| kb09.6m | 1,024 | `e29191a6` |

<a name="stuntair"></a>

## Stunt Air

Core: [StuntAir](StuntAir)

### Files for Stunt Air (`stuntair`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| stuntair.a0 | 8,192 | `f61c4a1d` |
| stuntair.a1 | 8,192 | `1546f041` |
| stuntair.a3 | 8,192 | `63d00b97` |
| stuntair.a4 | 8,192 | `01fe2697` |
| stuntair.a6 | 8,192 | `6704d05c` |
| stuntair.e14 | 8,192 | `641fc9db` |
| stuntair.a9 | 8,192 | `bfd861f5` |
| stuntair.a11 | 8,192 | `421fef4c` |
| stuntair.a12 | 8,192 | `e6ee7489` |
| stuntair.a13 | 8,192 | `bfdc0d38` |
| stuntair.a15 | 8,192 | `4531cab5` |
| dm74s287n.11m | 256 | `d330ff90` |
| dm74s287n.11l | 256 | `6c98f964` |
| dm74s288n.7a | 32 | `5779e751` |

<a name="superfreekick"></a>

## Super Free Kick

Core: [SuperFreeKick](SuperFreeKick)

### Files for Hec's Spinkick (`spinkick`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| spinkick.r2 | 32,768 | `1dcaec5e` | `sfkick.zip` |
| spinkick.r3 | 32,768 | `e86a194a` | `spinkick.zip` |
| spinkick.r4 | 32,768 | `ee1b344e` | `sfkick.zip` |
| spinkick.r5 | 32,768 | `8e8bd9cf` | `sfkick.zip` |
| spinkick.r6 | 32,768 | `7a91ac4b` | `sfkick.zip` |
| spinkick.r7 | 32,768 | `8cd94c63` | `sfkick.zip` |
| spinkick.r1 | 32,768 | `2f5e3b7a` | `sfkick.zip` |

### Files for Super Free Kick (set 2) (`sfkicka`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| c145.bin | 32,768 | `1dcaec5e` | `sfkick.zip` |
| c146.bin | 32,768 | `57afc4c6` | `sfkicka.zip` |
| c147.bin | 32,768 | `ee1b344e` | `sfkick.zip` |
| c149.bin | 32,768 | `2edbf61f` | `sfkicka.zip` |
| c150.bin | 32,768 | `20412918` | `sfkicka.zip` |
| c151.bin | 32,768 | `8cd94c63` | `sfkick.zip` |
| c130.bin | 32,768 | `2f5e3b7a` | `sfkick.zip` |

### Files for Super Free Kick (set 1) (`sfkick`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| sfkick2.a7 | 32,768 | `1dcaec5e` |
| sfkick3.c7 | 32,768 | `639d3cf2` |
| sfkick4.d7 | 32,768 | `ee1b344e` |
| sfkick5.h7 | 32,768 | `8e8bd9cf` |
| sfkick6.j7 | 32,768 | `7a91ac4b` |
| sfkick7.l7 | 32,768 | `8cd94c63` |
| sfkick1.c5 | 32,768 | `2f5e3b7a` |

<a name="superpaintnpuzzle"></a>

## Super Paint 'N Puzzle

Core: [SuperPaintNPuzzle](SuperPaintNPuzzle)

### Files for Paint 'N Puzzle Super (`pntnpuzls`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| u8.u8 | 32,768 | `269c2aed` |
| u7.u7 | 32,768 | `39ca5f74` |
| pnp_1.1d_font_even.u6 | 262,144 | `c6af5a61` |
| pnp_1.1d_font_odd.u5 | 262,144 | `6c0aa161` |

<a name="superpinballaction"></a>

## Super Pinball Action

Core: [SuperPinballAction](SuperPinballAction)

### Files for Super Pinball Action (Japan) (`spbactnj`)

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

### Files for Super Pinball Action (US) (`spbactn`)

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

<a name="superrider"></a>

## Super Rider

Core: [SuperRider](SuperRider)

### Files for Super Rider (`suprridr`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| sr8 | 4,096 | `4a1f0a6c` |
| sr7 | 4,096 | `523ee717` |
| sr4 | 4,096 | `300370ae` |
| sr5 | 4,096 | `c5bca683` |
| sr6 | 4,096 | `563bab28` |
| sr3 | 4,096 | `4b9d2ec5` |
| sr2 | 4,096 | `6fe18e1d` |
| sr1 | 4,096 | `f2ae64b3` |
| 1 | 4,096 | `caf12fa2` |
| 2 | 4,096 | `2b3c638e` |
| 3 | 4,096 | `2abdb5f4` |
| sr9 | 4,096 | `1c5dba78` |
| sr10 | 4,096 | `a57ac8d0` |
| sr11 | 4,096 | `aa7ec7b2` |
| sr15 | 4,096 | `744f3405` |
| sr16 | 4,096 | `3e1a876b` |
| sr12 | 4,096 | `81494fe8` |
| sr13 | 4,096 | `63e94648` |
| sr14 | 4,096 | `277a70af` |
| clr.1b | 32 | `87a79fe8` |
| clr.9c | 32 | `10d63240` |
| clr.8a | 32 | `917eabcd` |

<a name="superspeedrace"></a>

## Super Speed Race

Core: [SuperSpeedRace](SuperSpeedRace)

### Files for Super Speed Race (`sspeedr`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| ssr0000.pgm | 2,048 | `bfc7069a` |
| ssr0800.pgm | 2,048 | `ec46b59a` |
| ssrm762a.f3 | 2,048 | `de4653a9` |
| ssrm762b.j3 | 2,048 | `ef6a1cd6` |
| ssrm762c.l3 | 2,048 | `ebaad3ee` |

<a name="supertank"></a>

## Super Tank

Core: [SuperTank](SuperTank)

### Files for Super Tank (`supertnk`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| supertan.2d | 2,048 | `1656a2c1` |
| supertnk.3d | 4,096 | `8b023a9a` |
| supertnk.4d | 4,096 | `b8249e5c` |
| supertnk.8d | 4,096 | `d8175a4f` |
| supertnk.9d | 4,096 | `a34a494a` |
| supertnk.clr | 32 | `9ae1faee` |

### Notes

- Super Tank: in the MAME zip but not used by the core: `supertnk.s`, `supertnk.t`.

<a name="superwing"></a>

## Super Wing

Core: [SuperWing](SuperWing)

### Files for Super Wing (`superwng`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 2.5l | 8,192 | `8d102f8d` |
| 3.5m | 8,192 | `3b08bd19` |
| 4.5p | 8,192 | `6a49746d` |
| 5.5r | 8,192 | `ebd23487` |
| 6.8s (bad dump) | 16,384 | `774433e0` |
| 1.1a | 8,192 | `a70aa39e` |
| 7.8p | 16,384 | `b472603c` |

### Notes

- Super Wing: never dumped: `bprom.bin`.
- Super Wing: marked in MAME as a bad dump: `6.8s`.
- Super Wing (alternate); Super Wing: 64 bytes come from the game file itself, not from a zip (colours made up in MAME, because the colour PROMs were never dumped).
- Super Wing (alternate): the game file changes 221 bytes after loading, a repair of the badly dumped `6.8s` worked out from the program.

<a name="swingingsingles"></a>

## Swinging Singles

Core: [SwingingSingles](SwingingSingles)

### Files for Swinging Singles (US) (`ssingles`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 1.bin | 8,192 | `43f02215` |
| 2.bin | 8,192 | `281f27e4` |
| 3.bin | 8,192 | `14fdcb65` |
| 4.bin | 8,192 | `acb44685` |
| 12.bin | 16,384 | `e5585a93` |
| 11.bin | 16,384 | `f7107b29` |
| 10.bin | 16,384 | `cd3ba260` |
| 9.bin | 16,384 | `57fac6f9` |
| 5.bin | 8,192 | `242a8dda` |
| 6.bin | 8,192 | `85ab8aab` |
| 7.bin | 8,192 | `57cc112d` |
| 8.bin | 8,192 | `52de717a` |

<a name="tankbusters"></a>

## Tank Busters

Core: [TankBusters](TankBusters)

### Files for Tank Busters (`tankbust`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| a-s4-6.bin | 16,384 | `8ebe7317` |
| a-s7-9.bin | 8,192 | `047aee33` |
| a-s5_7.bin | 16,384 | `dd4800ca` |
| a-s6-8.bin | 16,384 | `f8801238` |
| a-s8-10.bin | 16,384 | `9e826faa` |
| a-b3-1.bin | 8,192 | `b0f56102` |
| a-d5-2.bin | 8,192 | `0bbf3fdb` |
| a-d6-3.bin | 8,192 | `4398dc21` |
| a-d7-4.bin | 8,192 | `aca197fc` |
| a-d8-5.bin | 8,192 | `1e6edc17` |
| b-m4-11.bin | 16,384 | `eb88ee1f` |
| b-m5-12.bin | 16,384 | `4c65f399` |
| b-m6-13.bin | 16,384 | `a5baa413` |
| b-r3-14.bin | 8,192 | `4310a815` |
| tb-prom.1s8 | 32 | `dfaa086c` |
| tb-prom.2r8 | 32 | `ec50d674` |
| tb-prom.3p8 | 32 | `3e70eafd` |
| tb-prom.4k8 | 32 | `624f40d2` |

<a name="taxidriver"></a>

## Taxi Driver

Core: [TaxiDriver](TaxiDriver)

### Files for Taxi Driver (`taxidriv`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 1.ic87 | 8,192 | `6b2424e9` |
| 2.ic86 | 8,192 | `15111229` |
| 3.ic85 | 8,192 | `a7782eee` |
| 4.ic84 | 8,192 | `8eb0b16b` |
| 8.ic4 | 8,192 | `9f9a3865` |
| 9.ic5 | 8,192 | `b28b766c` |
| 7.ic14 | 8,192 | `2b4cbfe6` |
| 5.m.ic68 | 8,192 | `a3aa5f2f` |
| 6.1.ic35 | 8,192 | `bfddd550` |
| 11.30.ic87 | 8,192 | `7485eaea` |
| 14.31.ic110 | 8,192 | `0d99a33e` |
| 15.32.ic111 | 8,192 | `410fdf7c` |
| 10.40.ic99 | 8,192 | `c370b177` |
| 12.21.ic88 | 8,192 | `684b7bb0` |
| 13.20.ic89 | 8,192 | `d1ef110e` |
| tbp18s030.ic2 | 32 | `c366a9c5` |

<a name="tenspot"></a>

## Ten Spot

Core: [TenSpot](TenSpot)

### Files for Ten Spot (`tenspot`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| svt1-a.a1 | 4,096 | `5806d0e6` |
| svt2-a.a2 | 4,096 | `847c16d0` |
| svt3-a.a3 | 4,096 | `63a6990b` |
| syt5-a.a5 | 4,096 | `7f804605` |
| svt5-a.a6 | 4,096 | `fff07c86` |
| clr3.a7 | 32 | `aefcf6b1` |
| mct1-a.b1 | 4,096 | `90a74a0b` |
| mct2-a.b2 | 4,096 | `9bb1e8e8` |
| mct3-a.b3 | 4,096 | `6d19c439` |
| mct4-a.b4 | 4,096 | `dd029a6e` |
| mct5-a.b5 | 4,096 | `ac1a6a62` |
| mct6-a.b6 | 4,096 | `dc19ec73` |
| clr2.b7 | 32 | `6a0c7d87` |
| sct1-a.c1 | 4,096 | `5068e89c` |
| sct2-a.c2 | 4,096 | `96013308` |
| sct3-a.c3 | 4,096 | `3c6ef851` |
| sct5-a.c5 | 4,096 | `272a0037` |
| sct6-a.c6 | 4,096 | `d6b35f01` |
| clr1.c7 | 32 | `4e3caeab` |
| mrt1-a.d1 | 4,096 | `eb63c4e0` |
| mrt2-a.d2 | 4,096 | `e4ba463a` |
| mrt3-a.d3 | 4,096 | `62d7b1ce` |
| mrt5-a.d5 | 4,096 | `cc6bb4bc` |
| mrt6-a.d6 | 4,096 | `4b4e6c62` |
| clr1.d7 | 32 | `4e3caeab` |
| uwt1-a.e1 | 4,096 | `1379be84` |
| uwt2-a.e2 | 4,096 | `ed8e5260` |
| uwt3-a.e3 | 4,096 | `9abd1570` |
| uwt4-b.e4 | 4,096 | `daea5232` |
| uwt5-a.e5 | 4,096 | `49a1c892` |
| uwt6-a.e6 | 4,096 | `9d27e53d` |
| clr1.e7 | 32 | `4e3caeab` |
| bmt1-a.f1 | 4,096 | `2aecaaa0` |
| bmt2-a.f2 | 4,096 | `1972ff4c` |
| bmt3-a.f3 | 4,096 | `34c0728d` |
| bmt4-a.f4 | 4,096 | `fc2e8de1` |
| bmt5-a.f5 | 4,096 | `ee71a2de` |
| bmt6-a.f6 | 4,096 | `ea538ab9` |
| clr1.f7 | 32 | `4e3caeab` |
| rut1-a.h1 | 4,096 | `364b0689` |
| rut2-a.h2 | 4,096 | `ed448821` |
| rut3-a.h3 | 4,096 | `312d5d37` |
| rut4-a.h4 | 4,096 | `2281b279` |
| rut5-a.h5 | 4,096 | `6fb16866` |
| rut6-a.h6 | 4,096 | `5ae0dc50` |
| clr1.h7 | 32 | `4e3caeab` |
| kbt1-a.j1 | 4,096 | `6bcdfaef` |
| kbt2-a.j2 | 4,096 | `3652c64b` |
| kbt3-a.j3 | 4,096 | `946447c6` |
| kbt5-a.j5 | 4,096 | `ea36f825` |
| kbt6-a.j6 | 4,096 | `2b8b46bc` |
| clr1.j7 | 32 | `4e3caeab` |
| omt1-a.k1 | 4,096 | `8fc41a53` |
| omt2-a.k2 | 4,096 | `a3073430` |
| omt3-a.k3 | 4,096 | `b0de1fa2` |
| omt5-a.k5 | 4,096 | `5ab402c8` |
| omt6-a.k6 | 4,096 | `2552e470` |
| clr1.k7 | 32 | `4e3caeab` |
| bat1-a.l1 | 4,096 | `5849dd36` |
| bat2-a.l2 | 4,096 | `adc2ce4b` |
| bat3-a.l3 | 4,096 | `81270ace` |
| bat4-a.l4 | 4,096 | `bd751ba9` |
| bat5-a.l5 | 4,096 | `b9701513` |
| bat6-a.l6 | 4,096 | `54b423b7` |
| clr1.l7 | 32 | `4e3caeab` |
| tenu2-d.u2 | 2,048 | `58c7fe3b` |
| u1.u1 | 256 | `f18006f7` |

<a name="timeattacker"></a>

## Time Attacker

Core: [TimeAttacker](TimeAttacker)

### Files for Time Attacker (`tattack`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| rom.9a | 4,096 | `47120994` |
| rom.6c | 4,096 | `88ce45cf` |

### Notes

- Time Attacker: never dumped: `7910cq`.

<a name="timelimit"></a>

## Time Limit / Progress

Core: [TimeLimit](TimeLimit)

### Files for Progress (`progress`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| pg8.bin | 8,192 | `e8779658` |
| pg7.bin | 8,192 | `5dcf6b6f` |
| pg6.bin | 8,192 | `f21d2a08` |
| pg9.bin | 8,192 | `052ab4ac` |
| pg4.bin | 4,096 | `b1cc2fe8` |
| pg11.bin | 4,096 | `bd8462e4` |
| pg10.bin | 4,096 | `c4bbf0b8` |
| pg13.bin | 4,096 | `25ec45be` |
| pg12.bin | 4,096 | `c837c5f5` |
| pg1.bin | 8,192 | `155c8f7f` |
| pg2.bin | 8,192 | `a6ca4dfc` |
| pg3.bin | 8,192 | `2b21c2fb` |
| 35.bin | 32 | `8c5ca730` |
| 48.bin | 32 | `12dd62cd` |
| 57.bin | 32 | `18455a79` |

### Files for Time Limit (`timelimt`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| t8 | 8,192 | `006767ca` |
| t7 | 8,192 | `cbe7cd86` |
| t6 | 8,192 | `f5f17e39` |
| t9 | 8,192 | `2d72ab45` |
| tl5 | 4,096 | `5b782e4a` |
| tl4 | 4,096 | `a32883a9` |
| tl11 | 4,096 | `46676307` |
| tl10 | 4,096 | `2336908a` |
| tl13 | 4,096 | `072e4053` |
| tl12 | 4,096 | `ce960389` |
| tl3 | 8,192 | `01a9fd95` |
| tl2 | 8,192 | `4693b849` |
| tl1 | 8,192 | `c4007caf` |
| clr.35 | 32 | `9c9e6073` |
| clr.48 | 32 | `a0bcac59` |
| clr.57 | 32 | `3a9f5394` |

<a name="tournamentarkanoid"></a>

## Tournament Arkanoid

Core: [TournamentArkanoid](TournamentArkanoid)

### Files for Tournament Arkanoid (US, older) (`arkatour`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| a75__27.ic17 | 32,768 | `e3b8faf5` |
| a75__28.ic16 | 32,768 | `326aca4d` |
| a75__32.ic14 | 2,048 | `8c20d15c` |
| a75__29.ic64 | 32,768 | `5ddea3cf` |
| a75__30.ic63 | 32,768 | `5fcf2e85` |
| a75__31.ic62 | 32,768 | `7b76b192` |
| a75-33.ic24 | 512 | `b4bf3c81` |
| a75-34.ic23 | 512 | `de85a803` |
| a75-35.ic22 | 512 | `38acfd3b` |

<a name="trisports"></a>

## Tri-Sports

Core: [TriSports](TriSports)

### Files for Tri-Sports (`trisport`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| tri_sports_a5_la3.a5 | 65,536 | `fe1e9e37` |
| tri_sports_b5_la3.b5 | 65,536 | `f352ec81` |
| tri_sports_a6_la3.a6 | 65,536 | `9c6a1398` |
| tri_sports_b6_la3.b6 | 65,536 | `597b564c` |
| tri_sports_u4_sl1.u4 | 65,536 | `0ed8c904` |
| tri_sports_u19_sl1.u19 | 65,536 | `b57d7d7e` |
| tri_sports_u20_sl1.u20 | 32,768 | `3ae15c08` |
| tri_sports_e2_la2.e2 | 65,536 | `f61149a0` |
| tri_sports_e1_la2.e1 | 65,536 | `cf753497` |
| tri_sports_h15_la2.h15 | 131,072 | `18a44d43` |
| tri_sports_h17_la2.h17 | 131,072 | `874cd237` |
| tri_sports_h18_la2.h18 | 131,072 | `f7637a18` |
| tri_sports_h14_la2.h14 | 131,072 | `403f9401` |

### Notes

- Tri-Sports: never dumped: `pal16l8.d6`, `pal16l8.f8`, `pal16r4.e10`, `pal16r4a.c11`, `pal16r6a.e11`, `pal20l8.d4`, `pal20l8.g5`, `pal20x10.e9`, `pal20x10.f7`, `pls153a.e19`.
- Tri-Sports: in the MAME zip but not used by the core: `pls153a.f14`, `pls153a.f15`.

<a name="triviawhiz"></a>

## Trivia ? Whiz

Core: [TriviaWhiz](TriviaWhiz)

### Files for Trivia ? Whiz (6221-02, Vertical) (`trvwzv`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 6221-02_u5.u5 | 8,192 | `fd3531ac` |
| 6221-02_u6.u6 | 8,192 | `29e43d0e` |
| trvs_u39.u39 | 8,192 | `b9d9a80e` |
| trvs_u38.u38 | 8,192 | `8348083e` |
| trvs_u37.u37 | 8,192 | `b4d3c9f4` |
| trvs_u40.u40 | 8,192 | `1f0ff6e0` |
| ent-001_01 | 32,768 | `c68ce954` |
| ent-001_02 | 32,768 | `aac4ff63` |
| gen-001_01 | 32,768 | `5deb1900` |
| gen-001_02 | 16,384 | `d2b53b6a` |
| spo-001_01 | 32,768 | `7b56315d` |
| spo-001_02 | 32,768 | `148b63ee` |
| spo-001_03 | 32,768 | `a6af8e41` |

### Files for Trivia ? Whiz Edition 2 (6221-05, Original rev Sex trivia ROMs) (`trvwz2a`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| 6221-05_u5-0e.u5 | 8,192 | `97b8d320` | `trvwz2.zip` |
| 6221-05_u6-0e.u6 | 8,192 | `2e86288d` | `trvwz2.zip` |
| trvs_u39.u39 | 8,192 | `b9d9a80e` | `trvwz2.zip` |
| trvs_u38.u38 | 8,192 | `8348083e` | `trvwz2.zip` |
| trvs_u37.u37 | 8,192 | `b4d3c9f4` | `trvwz2.zip` |
| trvs_u40a.u40 | 8,192 | `fbfae092` | `trvwz2.zip` |
| ent-101.01a | 32,768 | `3825ac47` | `trvwz2.zip` |
| ent-101.02a | 32,768 | `a0153407` | `trvwz2.zip` |
| ent-101.03a | 32,768 | `755b16ab` | `trvwz2.zip` |
| gen-101.01a | 32,768 | `74d14039` | `trvwz2.zip` |
| gen-101.02a | 32,768 | `b1b930d8` | `trvwz2.zip` |
| spo-101.01a | 32,768 | `9dc4ba98` | `trvwz2.zip` |
| spo-101.02a | 32,768 | `9c106ad9` | `trvwz2.zip` |
| spo-101.03a | 32,768 | `3d69c3a3` | `trvwz2.zip` |
| sex-101.01 | 32,768 | `069b59a3` | `trvwz2a.zip` |
| sex-101.02 | 32,768 | `938d319f` | `trvwz2a.zip` |

### Files for Trivia ? Whiz Edition 2 (6221-05, Rev A question ROMs) (`trvwz2`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 6221-05_u5-0e.u5 | 8,192 | `97b8d320` |
| 6221-05_u6-0e.u6 | 8,192 | `2e86288d` |
| trvs_u39.u39 | 8,192 | `b9d9a80e` |
| trvs_u38.u38 | 8,192 | `8348083e` |
| trvs_u37.u37 | 8,192 | `b4d3c9f4` |
| trvs_u40a.u40 | 8,192 | `fbfae092` |
| ent-101.01a | 32,768 | `3825ac47` |
| ent-101.02a | 32,768 | `a0153407` |
| ent-101.03a | 32,768 | `755b16ab` |
| gen-101.01a | 32,768 | `74d14039` |
| gen-101.02a | 32,768 | `b1b930d8` |
| spo-101.01a | 32,768 | `9dc4ba98` |
| spo-101.02a | 32,768 | `9c106ad9` |
| spo-101.03a | 32,768 | `3d69c3a3` |
| sex-101.01a | 32,768 | `301d65c2` |
| sex-101.02a | 32,768 | `2596091b` |

### Files for Trivia ? Whiz Edition 3 (6221-04, U5-0E, vertical) (`trvwz3v`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| 6221-05_u5-0e.u5 | 8,192 | `97b8d320` | `trvwz3v.zip` |
| 6221-05_u6-0e.u6 | 8,192 | `2e86288d` | `trvwz3v.zip` |
| trvs_u39.u39 | 8,192 | `b9d9a80e` | `trvwz3v.zip` |
| trvs_u38.u38 | 8,192 | `8348083e` | `trvwz3v.zip` |
| trvs_u37.u37 | 8,192 | `b4d3c9f4` | `trvwz3v.zip` |
| trvs_u40a.u40 | 8,192 | `fbfae092` | `trvwz3v.zip` |
| spo-002_01 | 32,768 | `974dca96` | `trvwz3.zip` |
| spo-002_02 | 32,768 | `e15ef8d0` | `trvwz3.zip` |
| spo-002_03 | 32,768 | `503115a1` | `trvwz3.zip` |
| ent-002_01 | 32,768 | `0e4fe73d` | `trvwz3.zip` |
| ent-002_02 | 32,768 | `f56c0935` | `trvwz3.zip` |
| ent-002_03 | 32,768 | `057f6676` | `trvwz3.zip` |
| gen-002_01 | 32,768 | `1fa46b86` | `trvwz3.zip` |
| gen-002_02 | 32,768 | `b395cd97` | `trvwz3.zip` |
| sex-002_01 | 32,768 | `15d16703` | `trvwz3v.zip` |
| sex-002_02 | 32,768 | `647f3394` | `trvwz3v.zip` |

### Notes

- Trivia ? Whiz (6221-02, Vertical): in the MAME zip but not used by the core: `sc-001`.
- Trivia ? Whiz Edition 2 (6221-05, Original rev Sex trivia ROMs); Trivia ? Whiz Edition 2 (6221-05, Rev A question ROMs); Trivia ? Whiz Edition 3 (6221-04, U5-0E, vertical): in the MAME zip but not used by the core: `sc-002`.

<a name="tunnelhunt"></a>

## Tunnel Hunt

Core: [TunnelHunt](TunnelHunt)

### Files for Tunnel Hunt (Centuri) (`tunhuntc`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| 001.lm1 | 2,048 | `2601a3a4` | `tunhunt.zip` |
| 002.k1 | 2,048 | `29bbf3df` | `tunhunt.zip` |
| 003.j1 | 2,048 | `360c0f47` | `tunhuntc.zip` |
| 004.fh1 | 2,048 | `4d6c920e` | `tunhunt.zip` |
| 005.ef1 | 2,048 | `e17badf0` | `tunhunt.zip` |
| 006.d1 | 2,048 | `c3ae8519` | `tunhunt.zip` |
| 019.c10 | 1,024 | `d6fd45a9` | `tunhunt.zip` |
| 016.a8 | 512 | `830e6c34` | `tunhunt.zip` |
| 017.b8 | 512 | `5bef8b5a` | `tunhunt.zip` |
| 013.d11 | 32 | `66f1f5eb` | `tunhunt.zip` |
| 014.c11 | 32 | `662444b2` | `tunhunt.zip` |
| 015.n4 | 256 | `00e224a0` | `tunhunt.zip` |
| 018.h9 | 1,024 | `6547c208` | `tunhunt.zip` |

### Files for Tunnel Hunt (`tunhunt`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 001.lm1 | 2,048 | `2601a3a4` |
| 002.k1 | 2,048 | `29bbf3df` |
| 136000.103 | 2,048 | `1a6a60a4` |
| 004.fh1 | 2,048 | `4d6c920e` |
| 005.ef1 | 2,048 | `e17badf0` |
| 006.d1 | 2,048 | `c3ae8519` |
| 019.c10 | 1,024 | `d6fd45a9` |
| 016.a8 | 512 | `830e6c34` |
| 017.b8 | 512 | `5bef8b5a` |
| 013.d11 | 32 | `66f1f5eb` |
| 014.c11 | 32 | `662444b2` |
| 015.n4 | 256 | `00e224a0` |
| 018.h9 | 1,024 | `6547c208` |

<a name="upyouralley"></a>

## Up Your Alley / Alley Master

Core: [UpYourAlley](UpYourAlley)

### Files for Alley Master (`alleymas`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| 02-13509-00.u101 | 8,192 | `4273e260` | `alleymas.zip` |
| 02-13510-00.u102 | 16,384 | `eb6575aa` | `alleymas.zip` |
| 02-13511-00.u103 | 16,384 | `cc9d778c` | `alleymas.zip` |
| 02-13512-00.u104 | 16,384 | `8edb129b` | `alleymas.zip` |
| 02-13513-00.u105 | 16,384 | `a342dc8e` | `alleymas.zip` |
| 02-13514-00.u106 | 16,384 | `b396c254` | `alleymas.zip` |
| 02-13515-00.u107 | 16,384 | `3ca13e8c` | `alleymas.zip` |
| 02-13516-00.u003 | 8,192 | `3fee63ae` | `upyoural.zip` |
| 02-13517-00.u004 | 16,384 | `d302b5d1` | `upyoural.zip` |
| 02-13518-00.u005 | 16,384 | `79bdb24d` | `upyoural.zip` |
| 02-13519-00.u006 | 16,384 | `f0b15d68` | `upyoural.zip` |
| 02-13520-00.u007 | 16,384 | `6974036c` | `upyoural.zip` |
| 02-13521-00.u008 | 16,384 | `a4357b5a` | `upyoural.zip` |
| 02-13522-00.u009 | 16,384 | `6d74274e` | `upyoural.zip` |
| 02-13501-00.u093 | 8,192 | `54456e6f` | `alleymas.zip` |
| 02-13502-00.u094 | 8,192 | `edc240da` | `alleymas.zip` |
| 02-13503-00.u095 | 8,192 | `19793ed0` | `alleymas.zip` |
| 02-13504-00.u092 | 8,192 | `a020eab5` | `upyoural.zip` |
| 02-13505-00.u069 | 8,192 | `79abb979` | `upyoural.zip` |
| 02-13506-00.u068 | 8,192 | `0c583385` | `upyoural.zip` |
| 02-13507-00.u090 | 8,192 | `0e1769e3` | `upyoural.zip` |
| eeprom-alleymas.bin | 128 | `8c622ba1` | `upyoural.zip` |

### Files for Up Your Alley (`upyoural`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 03-14168-01_uya_chk-ec46.u101 | 8,192 | `82bf3b7a` |
| 03-14169-01_uya_chk-06e9.u102 | 16,384 | `e1681268` |
| 03-14170-01_uya_chk-abf4.u103 | 16,384 | `0d36aa78` |
| 03-14171-01_uya_chk-9e1d.u104 | 16,384 | `a4473886` |
| 03-14172-01_uya_chk-ec21.u105 | 16,384 | `4cad86a4` |
| 03-14173-01_uya_chk-dc8a.u106 | 16,384 | `26f4848e` |
| 03-14174-01_uya_chk-96f3.u107 | 16,384 | `fd087cc7` |
| 03-14150-01_uya_chk-3c1d.u3 | 8,192 | `3fee63ae` |
| 03-14151-01_uya_chk-05a7.u4 | 16,384 | `d302b5d1` |
| 03-14152-01_uya_chk-c686.u5 | 16,384 | `79bdb24d` |
| 03-14153-01_uya_chk-9254.u6 | 16,384 | `f0b15d68` |
| 03-14154-01_uya_chk-2d51.u7 | 16,384 | `6974036c` |
| 03-14155-01_uya_chk-42b6.u8 | 16,384 | `a4357b5a` |
| 03-14156-01_uya_chk-43e3.u9 | 16,384 | `6d74274e` |
| 03-14165-01_uya_chk-72ca.u93 | 16,384 | `e8addd70` |
| 03-14166-01_uya_chk-9f27.u94 | 16,384 | `3fd3be09` |
| 03-14167-01_uya_chk-0151.u95 | 16,384 | `37088dd1` |
| 03-14164-01_uya_chk-e1d0.u92 | 8,192 | `a020eab5` |
| 03-14159-01_uya_chk-ca48.u69 | 8,192 | `79abb979` |
| 03-14158-01_uya_chk-18c8.u68 | 8,192 | `0c583385` |
| 03-14162-01_uya_chk-10e0.u90 | 8,192 | `0e1769e3` |
| 03-14157-01_uya_chk-1727.u67 | 16,384 | `d30a385d` |
| 03-14161-01_uya_chk-010f.u89 | 16,384 | `5c17401e` |
| eeprom-upyoural.bin | 128 | `8c622ba1` |

### Notes

- Up Your Alley: 506 bytes come from the game file itself, not from a zip (first contents of the battery memory).

<a name="vampire"></a>

## Vampire

Core: [Vampire](Vampire)

### Files for Vampire (prototype?) (`vampire`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 1h.1h | 8,192 | `7e69ff9b` |
| 2h.2h | 8,192 | `e94155f8` |
| 3h.3h | 8,192 | `ce27dd90` |
| 4h.4h | 8,192 | `a25f00bc` |
| s_9d.9d | 4,096 | `e13a7aef` |
| cg_p1.6e | 8,192 | `042661a4` |
| cg_p2.7e | 8,192 | `e9dd9dff` |
| tb24s10.16a | 256 | `bc60a2eb` |
| tb24s10.16b | 256 | `aa6b627b` |

<a name="vega"></a>

## Vega

Core: [Vega](Vega)

### Files for Vega (`vega`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| rom10a.bin | 4,096 | `fca9a570` |
| rom9.bin | 2,048 | `191c73cd` |
| rom8.bin | 2,048 | `ccb8598c` |
| rom7.bin | 2,048 | `1de564cd` |
| rom2.bin | 2,048 | `718da952` |
| rom3.bin | 2,048 | `37944311` |
| rom4.bin | 2,048 | `09453d7a` |
| rom5.bin | 2,048 | `be3df449` |
| rom6.bin | 2,048 | `dc46527c` |
| rom11.bin | 2,048 | `d1896f77` |
| rom12.bin | 2,048 | `f5f1df2f` |
| r8.bin | 256 | `40c9caad` |
| r9.bin | 256 | `db0bcea5` |
| r10.bin | 256 | `ca5a3627` |
| r11.bin | 256 | `d8aab14a` |
| rom1.bin | 2,048 | `a0c0e0af` |

<a name="videopinball"></a>

## Video Pinball / Solar War

Core: [VideoPinball](VideoPinball)

### Files for Solar War (`solarwar`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 36159-01.e0 | 1,024 | `0db9f0fc` |
| 36154-01.k0 | 1,024 | `64629efc` |
| 36160-01.d0 | 1,024 | `63a25dee` |
| 36155-01.j0 | 1,024 | `5fa64f47` |
| 36167-01.h1 | 1,024 | `5a85bca8` |
| 36166-01.h1 | 1,024 | `6ce095a6` |
| 36161-01.c0 | 1,024 | `a9e2e08f` |
| 36157-01.h0 | 1,024 | `30b6eb18` |
| 36169-01.e1 | 1,024 | `f702127c` |
| 36164-01.k1 | 1,024 | `3dcded96` |
| 36163-02.a0 | 1,024 | `3e176619` |
| 36156-02.h0 | 1,024 | `e51363fb` |
| 36168-01.f1 | 1,024 | `5ccbcf7e` |
| 36165-01.j1 | 1,024 | `e2ee4f7d` |
| 36162-02.b0 | 1,024 | `cec1baaa` |
| 36158-02.f0 | 1,024 | `2606b87e` |
| 34259-01.d5 | 512 | `6cd98c06` |
| 34258-01.c5 | 512 | `91a5f117` |
| 34257-01.m1 | 32 | `50245866` |

### Files for Video Pinball (4 ROMs version) (`videopina`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| 034253-01.m0 | 2,048 | `981b5986` | `videopina.zip` |
| 034254-01.h2 | 2,048 | `c3eebf23` | `videopina.zip` |
| 034255-01.j2 | 2,048 | `5565ae42` | `videopina.zip` |
| 034256-01.k2 | 2,048 | `9f24428c` | `videopina.zip` |
| 34259-01.d5 | 512 | `6cd98c06` | `videopin.zip` |
| 34258-01.c5 | 512 | `91a5f117` | `videopin.zip` |
| 34257-01.m1 | 32 | `50245866` | `videopin.zip` |

### Files for Video Pinball (16 PROMs version) (`videopin`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 34242-01.e0 | 1,024 | `c6a83795` |
| 34237-01.k0 | 1,024 | `9b5ef087` |
| 34243-01.d0 | 1,024 | `dc87d023` |
| 34238-01.j0 | 1,024 | `280d9e67` |
| 34250-01.h1 | 1,024 | `26fdd5a3` |
| 34249-01.h1 | 1,024 | `923b3609` |
| 34244-01.c0 | 1,024 | `4c12a4b1` |
| 34240-01.h0 | 1,024 | `d487eff5` |
| 34252-01.e1 | 1,024 | `4858d87a` |
| 34247-01.k1 | 1,024 | `d3083368` |
| 34246-01.a0 | 1,024 | `39ff2d49` |
| 34239-01.h0 | 1,024 | `692de455` |
| 34251-01.f1 | 1,024 | `5d416efc` |
| 34248-01.j1 | 1,024 | `9f120e95` |
| 34245-01.b0 | 1,024 | `da02c194` |
| 34241-01.f0 | 1,024 | `5bfb83da` |
| 34259-01.d5 | 512 | `6cd98c06` |
| 34258-01.c5 | 512 | `91a5f117` |
| 34257-01.m1 | 32 | `50245866` |

### Notes

- Solar War; Video Pinball (4 ROMs version); Video Pinball (16 PROMs version): in the MAME zip but not used by the core: `9402-01.h4`.

<a name="hotsmash"></a>

## Vs. Hot Smash

Core: [HotSmash](HotSmash)

### Files for Vs. Hot Smash (`hotsmash`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| b18-04.6bc | 32,768 | `981bde2c` |
| b18-06.7k | 2,048 | `67c0920a` |
| b18-05.7h | 32,768 | `dab5e718` |
| b18-01.1n | 32,768 | `870a4c04` |
| b18-02.1r | 32,768 | `4e625cac` |
| b18-03.1t | 16,384 | `1c82717d` |

<a name="warpwarp"></a>

## Warp & Warp / Gee Bee / Bomb Bee / Cutie Q

Core: [WarpWarp](WarpWarp)

### Files for Bomb Bee (`bombbee`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| tmm333.2k | 4,096 | `a442f22b` |
| tmm333.1k | 4,096 | `81f805b3` |
| tmm334.4c | 2,048 | `5f37d569` |

### Files for Cutie Q (`cutieq`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| cutieq.1k | 8,192 | `6486cdca` |
| cutieq.4c | 2,048 | `0e1618c9` |

### Files for Gee Bee (Europe) (`geebeeb`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| 1.1m | 1,024 | `23252fc7` | `geebeeb.zip` |
| 2.1p | 1,024 | `0bc4d4ca` | `geebeeb.zip` |
| 3.1s | 1,024 | `7899b4c1` | `geebeeb.zip` |
| 4.1t | 1,024 | `0b6e6fcb` | `geebeeb.zip` |
| geebee.3a | 1,024 | `f257b21b` | `geebee.zip` |

### Files for Gee Bee (Japan) (`geebee`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| geebee.1k | 4,096 | `8a5577e0` |
| geebee.3a | 1,024 | `f257b21b` |

### Files for Gee Bee (UK) (`geebeea`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 132 | 1,024 | `23252fc7` |
| 133 | 1,024 | `0bc4d4ca` |
| 134 | 1,024 | `7899b4c1` |
| 135 | 1,024 | `0b6e6fcb` |
| a_136 | 1,024 | `bd01437d` |

### Files for Gee Bee (US) (`geebeeg`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| geebee.1k | 4,096 | `8a5577e0` | `geebee.zip` |
| geebeeg.3a | 1,024 | `a45932ba` | `geebeeg.zip` |

### Files for Kaitei Takara Sagashi (Namco license) (`kaitein`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| kaitein.p1 | 2,048 | `d88e10ae` |
| kaitein.p2 | 2,048 | `aa9b5763` |
| kaitein.chr | 2,048 | `3125af4d` |

### Files for Kaitei Takara Sagashi (`kaitei`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| kaitei_7.1k | 2,048 | `32f70d48` |
| kaitei_1.1m | 1,024 | `9a7ab3b9` |
| kaitei_2.1p | 1,024 | `5eeb0fff` |
| kaitei_3.1s | 1,024 | `5dff4df7` |
| kaitei_4.1t | 1,024 | `e5f303d6` |
| kaitei_5.bin | 1,024 | `60fdb795` |
| kaitei_6.bin | 1,024 | `21399ace` |

### Files for Navarone (`navarone`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| navarone.p1 | 2,048 | `5a32016b` |
| navarone.p2 | 2,048 | `b1c86fe3` |
| navarone.chr | 2,048 | `b26c6170` |

### Files for SOS (`sos`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| sos.p1 | 2,048 | `f70bdafb` |
| sos.p2 | 2,048 | `58e9c480` |
| sos.chr | 2,048 | `66f983e4` |

### Files for Warp & Warp (`warpwarp`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| ww1_prg1.s10 | 4,096 | `f5262f38` |
| ww1_prg2.s8 | 4,096 | `de8355dd` |
| ww1_prg3.s4 | 4,096 | `bdd1dec5` |
| ww1_chg1.s12 | 2,048 | `380994c8` |

### Files for Warp Warp (Rock-Ola set 1) (`warpwarpr`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| g-09601.2r | 4,096 | `916ffa35` |
| g-09602.2m | 4,096 | `398bb87b` |
| g-09603.1p | 4,096 | `6b962fc4` |
| g-09613.1t | 2,048 | `60a67e76` |
| g-9611.4c | 2,048 | `00e6a326` |

### Files for Warp Warp (Rock-Ola set 2) (`warpwarpr2`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| g-09601.2r | 4,096 | `916ffa35` |
| g-09602.2m | 4,096 | `398bb87b` |
| g-09603.1p | 4,096 | `6b962fc4` |
| g-09612.1t | 2,048 | `b91e9e79` |
| g-9611.4c | 2,048 | `00e6a326` |

<a name="wiping"></a>

## Wiping / Rug Rats / Fire Battle

Core: [Wiping](Wiping)

### Files for Alone Shettle Crew (`shettle`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 1.bin | 8,192 | `e2b25df4` |
| 2.bin | 8,192 | `a24bf4ad` |
| 3.bin | 8,192 | `b88e8213` |
| d.bin | 8,192 | `1e2e7365` |
| 0.5d | 4,096 | `fa6261da` |
| e.bin | 8,192 | `a3cef381` |
| prom-4.2f | 32 | `befab139` |
| prom-6.4h | 256 | `1abbc864` |
| prom-5.3r | 256 | `0f64edb9` |
| 4.bin | 8,192 | `c9da4245` |
| prom-2.bin | 256 | `bd2c080b` |
| prom-3.bin | 256 | `4017a2a6` |

### Files for Fire Battle (`firebatl`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| rom01.e8 | 8,192 | `10e24ef6` |
| rom02.d8 | 8,192 | `47f79bee` |
| rom03.c8 | 8,192 | `693459b9` |
| rom04.r6 | 8,192 | `5f232d9a` |
| rom14.f4 | 8,192 | `36a508a7` |
| rom13.h4 | 8,192 | `a2ec508e` |
| rom12.j4 | 8,192 | `f80ece92` |
| rom11.k4 | 8,192 | `b293e701` |
| rom09.n4 | 8,192 | `77ea3e39` |
| rom08.p4 | 8,192 | `1b7585dd` |
| rom07.s4 | 8,192 | `e3ec9825` |
| rom06.u4 | 8,192 | `d29fab5f` |
| rom15.m4 | 4,096 | `8b5464d6` |
| prom6.h1 | 256 | `b117d22c` |
| prom7.f1 | 256 | `9b6b4f56` |
| prom8.e1 | 256 | `67cb68ae` |
| prom9.p2 | 256 | `dd015b80` |
| prom10.n2 | 256 | `71b768c7` |
| prom4.s1 | 256 | `06523b81` |
| prom5.p1 | 256 | `75ea8f70` |
| prom11.m2 | 256 | `ba42a582` |
| prom12.h2 | 256 | `f2540c51` |
| prom13.w8 | 256 | `4e2a2781` |
| rom05.f3 | 8,192 | `21544cd6` |
| prom3.j4 | 256 | `bd2c080b` |
| prom2.k2 | 256 | `4017a2a6` |

### Files for Rug Rats (`rugrats`)

| File | Size in bytes | CRC32 | Zip in a split set |
| --- | ---: | --- | --- |
| 1.1d | 8,192 | `e7e1bd6d` | `rugrats.zip` |
| 2.2d | 8,192 | `5f47b9ad` | `rugrats.zip` |
| 3.3d | 8,192 | `3d748d1a` | `rugrats.zip` |
| 4.3b | 8,192 | `d4a92c38` | `rugrats.zip` |
| 8.2d | 4,096 | `a3dcaca5` | `rugrats.zip` |
| 7.13c | 8,192 | `fe1191dd` | `rugrats.zip` |
| g13.13g | 32 | `f21238f0` | `rugrats.zip` |
| eiif4.4f | 256 | `cfc90f3d` | `rugrats.zip` |
| eiif4.11e | 256 | `cfc90f3d` | `rugrats.zip` |
| 5.8c | 8,192 | `67bafbbf` | `wiping.zip` |
| 6.9c | 8,192 | `cac84a87` | `wiping.zip` |
| e8.8e | 256 | `bd2c080b` | `wiping.zip` |
| e9.9e | 256 | `4017a2a6` | `wiping.zip` |

### Files for Wiping (`wiping`)

| File | Size in bytes | CRC32 |
| --- | ---: | --- |
| 1 | 8,192 | `b55d0d19` |
| 2 | 8,192 | `b1f96e47` |
| 3 | 8,192 | `c67bab5a` |
| 4 | 4,096 | `a1547e18` |
| 8 | 4,096 | `601160f6` |
| 7 | 8,192 | `2c2cc054` |
| wip-g13.bin | 32 | `b858b897` |
| wip-f4.bin | 256 | `3f56c8d5` |
| wip-e11.bin | 256 | `e7400715` |
| rugr5c8 | 8,192 | `67bafbbf` |
| rugr6c9 | 8,192 | `cac84a87` |
| wip-e8.bin | 256 | `bd2c080b` |
| wip-e9.bin | 256 | `4017a2a6` |

### Notes

- Alone Shettle Crew: in the MAME zip but not used by the core: `prom-7.7b`, `prom-1.bin`.
- Fire Battle: in the MAME zip but not used by the core: `prom1.n2`.
