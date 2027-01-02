# New vertical arcade cores for MiSTer FPGA

New cores for arcade games. The focus is on vertical games, made for a monitor that stands upright (TATE). Each game has its own folder with a screenshot, the controls, the settings, known issues and the full source. ROMs are not included.

**These cores are work in progress and may have bugs.** Some things are guesses, because little is known about many of these boards. Each game's page lists what is known to be wrong and, for games that MAME marks as broken, how they were made to work.

Found a bug? Please [open an issue](https://github.com/rtype-cpu/MiSTer-RT-Cores/issues) with the name of the game file (`.mra`), what you did and what went wrong. A photo or a short video helps, and so does anything you know about the real machine.

Do you own one of these boards, or have a manual or a schematic? See [Help wanted](#help-wanted).

## Install with update_all

1. Open [downloader_rt-cores.ini](downloader_rt-cores.ini) and press GitHub's download button (*Download raw file*).
2. Copy the file to the root of the MiSTer's SD card (`/media/fat`), next to `downloader.ini`. Keep its name.
3. Run update_all from the Scripts menu. It installs the cores and game files, and new versions arrive with every later update.

If you would rather not add a file, put these two lines at the end of `downloader.ini` instead:

```ini
[rtype-cpu/MiSTer-RT-Cores-DB]
db_url = https://raw.githubusercontent.com/rtype-cpu/MiSTer-RT-Cores-DB/db/db.json.zip
```

**Games with known issues** are not installed. They come with a second, optional file: [see the list below](#games-with-known-issues).

### After the update

After the update every game is listed in the standard MiSTer _Arcade menu, also those whose ROMs you don't have. A game without its ROMs won't start. ROMs are not included: put the MAME zips of the games in `games/mame`. The easiest way is a merged MAME 0.289 ROM set: [ROMS.md](ROMS.md) lists the zips that all games need. Each core's folder has a `ROMS.md` for that core alone.

**On a rotated screen:** each game's page says which way the monitor has to be turned. If yours is turned the other way, the picture is upside down until you switch on the flip setting of that game. update_all doesn't do that for you. It is called *Flip Screen* (*Screen: Reverse* in Championship Bowling) and is in the core's menu, for some games under *DIP Switches*. If the picture stays as it was, use Reset in the same menu.

The builds are in [MiSTer-RT-Cores-DB](https://github.com/rtype-cpu/MiSTer-RT-Cores-DB); each core's newest build is also in its `releases` folder here. To stop the updates, delete the file or the two lines.

## Games

Newest first, and by name within a year. The same list by name: [all games from A to Z](A-TO-Z.md).

**Schematics used** says whether original schematics or circuit drawings were used for the core. *Partly* means that they cover only a part of the board, or belong to a related board. An empty cell means that none are recorded.

**Improvements over MAME** says what a game does better here than in MAME, and how that was found. Each core was compared with one MAME version, from 0.264 to 0.289. An empty cell means that no improvement is recorded: the game plays as in MAME, or it isn't known which of the two is right. Details and doubts are on each game's page.

| Screenshot | Game | Year | Maker | Tested | Schematics used | Improvements over MAME |
| --- | --- | --- | --- | --- | --- | --- |
| <a href="ChickenFarm"><img src="ChickenFarm/screenshot.png" alt="Chicken Farm" width="130" height="173"></a> | [**Chicken Farm**](ChickenFarm) | 1999 | LAI Games | On a 15 kHz CRT | | |
| <a href="RocknTread"><img src="RocknTread/screenshot.png" alt="Rock'n Tread / Rock'n 2 / 3 / 4" width="130" height="173"></a> | [**Rock'n Tread / Rock'n 2 / 3 / 4**](RocknTread) | 1999 | Jaleco | On a 15 kHz CRT | | |
| <a href="Gemcrush"><img src="Gemcrush/screenshot.png" alt="Gemcrush" width="130" height="173"></a> | [**Gemcrush**](Gemcrush) | 1996 | Star Fish | On a 15 kHz CRT | | |
| <a href="FiveASide"><img src="FiveASide/screenshot.png" alt="Five a Side Soccer" width="130" height="173"></a> | [**Five a Side Soccer**](FiveASide) | 1995 | Konami | On a 15 kHz CRT | | |
| <a href="GalsPanic3"><img src="GalsPanic3/screenshot.png" alt="Gals Panic 3" width="130" height="173"></a> | [**Gals Panic 3**](GalsPanic3) | 1995 | Kaneko | On a 15 kHz CRT, other versions in simulation | | Flip Screen turns the whole picture, and small pictures that MAME never draws are shown. Worked out from the program. |
| <a href="GrandCross"><img src="GrandCross/screenshot.png" alt="Grand Cross" width="130" height="173"></a> | [**Grand Cross**](GrandCross) | 1994 | Excellent System | On a 15 kHz CRT | | Power Flipper has all its background colours and mirrored objects, as the program asks for. Flip Screen works in both games. |
| <a href="SuperPaintNPuzzle"><img src="SuperPaintNPuzzle/screenshot.png" alt="Super Paint 'N Puzzle" width="130" height="173"></a> | [**Super Paint 'N Puzzle**](SuperPaintNPuzzle) | 1994 | Century Vending / Green Concepts International | On a 15 kHz CRT | | Clock and samples run at the right speed. MAME's clock runs at half speed. Worked out from the program's timer values. |
| <a href="DiscoBoy"><img src="DiscoBoy/screenshot.png" alt="Disco Boy / DJ Girl" width="130" height="173"></a> | [**Disco Boy / DJ Girl**](DiscoBoy) | 1993 | Soft Art / Promat | On a 15 kHz CRT | | The music has the pitch it has in a copy of Pang, where many tunes are the same. In MAME it is six semitones lower. |
| <a href="DynamicTrial7"><img src="DynamicTrial7/screenshot.png" alt="Dynamic Trial 7" width="130" height="173"></a> | [**Dynamic Trial 7**](DynamicTrial7) | 1993 | Toaplan | On a 15 kHz CRT | | Coins give credits. The file corrects 17 bytes of the unfinished program, a change described in MAME's source. |
| <a href="FailGate"><img src="FailGate/screenshot.png" alt="Fail Gate" width="130" height="173"></a> | [**Fail Gate**](FailGate) | 1991 | Success | On a 15 kHz CRT | | The service credit works, and four unknown switches have names. Both were found in the program. |
| <a href="PuzzleStar"><img src="PuzzleStar/screenshot.png" alt="Puzzle Star / Sexy Boom" width="130" height="173"></a> | [**Puzzle Star / Sexy Boom**](PuzzleStar) | 1991 | Sang Ho Soft | On a 15 kHz CRT | | Puzzle Star runs unchanged and its title has the right colours, from the video chip's manual. MAME left out half of a ROM. |
| <a href="SuperPinballAction"><img src="SuperPinballAction/screenshot.png" alt="Super Pinball Action" width="130" height="173"></a> | [**Super Pinball Action**](SuperPinballAction) | 1991 | Tecmo | On a 15 kHz CRT, other versions in simulation | | No random dots where layers mix, though the rule used is a guess. The picture moves when you shake the table. |
| <a href="GalaxyGunners"><img src="GalaxyGunners/screenshot.png" alt="Galaxy Gunners" width="130" height="173"></a> | [**Galaxy Gunners**](GalaxyGunners) | 1990 | Electronic Devices Italy | On a 15 kHz CRT | | |
| <a href="GunDealer"><img src="GunDealer/screenshot.png" alt="Gun Dealer" width="130" height="173"></a> | [**Gun Dealer**](GunDealer) | 1990 | Dooyong | On a 15 kHz CRT, other versions in simulation | | |
| <a href="LadyFrog"><img src="LadyFrog/screenshot.png" alt="Lady Frog / Touche Me" width="130" height="173"></a> | [**Lady Frog / Touche Me**](LadyFrog) | 1990 | Mondial Games | On a 15 kHz CRT | | Touche Me: no grey strip beside the maze, and the picture turns for player 2 at a table. Both were worked out from the program. |
| <a href="Bandit"><img src="Bandit/screenshot.png" alt="Bandit" width="130" height="173"></a> | [**Bandit**](Bandit) | 1989 | Data East USA | On a 15 kHz CRT | Partly: Heavy Barrel, related board | The order of the layers comes from the board's own PROM. No difference was seen in play. The voices go through the filter of a related board. |
| <a href="ChampionshipBowling"><img src="ChampionshipBowling/screenshot.png" alt="Championship Bowling" width="130" height="173"></a> | [**Championship Bowling**](ChampionshipBowling) | 1989 | Seta / Romstar | On a 15 kHz CRT | | Fast throws work: the ball is read 4 or 5 times a picture, as the program expects. MAME reads it once. |
| <a href="DiveBomber"><img src="DiveBomber/screenshot.png" alt="Dive Bomber Squad" width="130" height="173"></a> | [**Dive Bomber Squad**](DiveBomber)<br>[Second list](README.md#games-with-known-issues) | 1989 | Konami | On a 15 kHz CRT | | The coin switches work. MAME lists this input as unknown, and the program showed what it is. |
| <a href="Himeshikibu"><img src="Himeshikibu/screenshot.png" alt="Himeshikibu / Android" width="130" height="173"></a> | [**Himeshikibu / Android**](Himeshikibu) | 1989 | Hi-Soft / Nasco | On a 15 kHz CRT, other versions in simulation | | |
| <a href="MetalFreezer"><img src="MetalFreezer/screenshot.png" alt="Metal Freezer" width="130" height="173"></a> | [**Metal Freezer**](MetalFreezer) | 1989 | Seibu Kaihatsu | On a 15 kHz CRT | | Flip Screen works, and the picture turns for player 2 at a table. MAME reads the switch but does nothing. |
| <a href="OhPaipee"><img src="OhPaipee/screenshot.png" alt="Oh! Paipee" width="130" height="173"></a> | [**Oh! Paipee**](OhPaipee) | 1989 | Nichibutsu | On a 15 kHz CRT | | The program runs unchanged, with its protection chip. Both layers turn when the picture is turned. |
| <a href="TriSports"><img src="TriSports/screenshot.png" alt="Tri-Sports" width="130" height="173"></a> | [**Tri-Sports**](TriSports) | 1989 | Bally Midway | On a 15 kHz CRT | Partly: Pigskin 621AD, same type of board | Coins count as they should. In MAME a check in the program fails, and the game runs as if on free play. Fixed from the timer chip's data sheet. |
| <a href="MahjongSatsujinJiken"><img src="MahjongSatsujinJiken/screenshot.png" alt="Mahjong Satsujin Jiken / Telephone Mahjong" width="130" height="173"></a> | [**Mahjong Satsujin Jiken / Telephone Mahjong**](MahjongSatsujinJiken) | 1988 | Nichibutsu | On a 15 kHz CRT | | |
| <a href="QuizPunch"><img src="QuizPunch/screenshot.png" alt="Quiz Punch 1 and 2" width="130" height="173"></a> | [**Quiz Punch 1 and 2**](QuizPunch) | 1988 | Space Computer | On a 15 kHz CRT | | Quiz Punch gets past its protection, and both games show Korean text. The protection chip's own program runs here. |
| <a href="SuperFreeKick"><img src="SuperFreeKick/screenshot.png" alt="Super Free Kick" width="130" height="173"></a> | [**Super Free Kick**](SuperFreeKick) | 1988 | Haesung / HJ Corp | On a 15 kHz CRT, other versions in simulation | | |
| <a href="CityBomber"><img src="CityBomber/screenshot.png" alt="City Bomber" width="130" height="173"></a> | [**City Bomber**](CityBomber) | 1987 | Konami | On a 15 kHz CRT, other versions in simulation | Partly: Nemesis, for the lower board | Cars no longer slide against the road. The delay comes from schematics of a related Konami board (Nemesis) and fits the program. |
| <a href="CedarMagnet"><img src="CedarMagnet/screenshot.png" alt="A Day In Space / War Mission" width="130" height="173"></a> | [**A Day In Space / War Mission**](CedarMagnet) | 1987 | EFO SA / Cedar | On a 15 kHz CRT, other versions in simulation | | The programs run unchanged, because the copy protection gets the answers it expects. MAME has to take it out. |
| <a href="TheDeep"><img src="TheDeep/screenshot.png" alt="The Deep / Run Deep" width="130" height="173"></a> | [**The Deep / Run Deep**](TheDeep) | 1987 | Woodplace | The Deep on a 15 kHz CRT, Run Deep over HDMI | | The title opens the sea from the middle, as the program asks for. MAME shows the whole sea at once. |
| <a href="Hyhoo"><img src="Hyhoo/screenshot.png" alt="Hayaoshi Taisen Quiz Hyhoo 1 and 2" width="130" height="173"></a> | [**Hayaoshi Taisen Quiz Hyhoo 1 and 2**](Hyhoo) | 1987 | Nichibutsu | On a 15 kHz CRT | | Switches that MAME doesn't know have names, found by reading the programs. |
| <a href="Jongbou"><img src="Jongbou/screenshot.png" alt="Mahjong Block Jongbou 1 and 2" width="130" height="173"></a> | [**Mahjong Block Jongbou 1 and 2**](Jongbou) | 1987 | SNK | On a 15 kHz CRT | | The dial is read as often as the program asks for. This was worked out from Kyros, which has the same chip. |
| <a href="RedlineRacer"><img src="RedlineRacer/screenshot.png" alt="Redline Racer" width="130" height="173"></a> | [**Redline Racer**](RedlineRacer) | 1987 | Cinematronics (Tradewest license) | On a 15 kHz CRT | Partly: Leland main board | The sound board has the three timers that change the loudness, which MAME leaves out. Their speed was worked out from the program. |
| <a href="SkyFox"><img src="SkyFox/screenshot.png" alt="Sky Fox / Exerizer" width="130" height="173"></a> | [**Sky Fox / Exerizer**](SkyFox) | 1987 | Jaleco (Nichibutsu USA license) | On a 15 kHz CRT, other versions in simulation | Partly: Argus and Psychic 5, related boards | MAME has one level for all voices. Here the square wave voices are weaker, as on two related boards. |
| <a href="TournamentArkanoid"><img src="TournamentArkanoid/screenshot.png" alt="Tournament Arkanoid" width="130" height="173"></a> | [**Tournament Arkanoid**](TournamentArkanoid) | 1987 | Taito America (Romstar license) | On a 15 kHz CRT | Partly: Arkanoid | |
| <a href="UpYourAlley"><img src="UpYourAlley/screenshot.png" alt="Up Your Alley / Alley Master" width="130" height="173"></a> | [**Up Your Alley / Alley Master**](UpYourAlley) | 1987 | Cinematronics | On a 15 kHz CRT | Partly: Leland main board | Alley Master runs its unchanged program, because the core has the chip that reads its sticks. MAME patches the program instead. |
| <a href="HotSmash"><img src="HotSmash/screenshot.png" alt="Vs. Hot Smash" width="130" height="173"></a> | [**Vs. Hot Smash**](HotSmash) | 1987 | Kaneko / Taito | On a 15 kHz CRT | | |
| <a href="Darwin4078"><img src="Darwin4078/screenshot.png" alt="Darwin 4078" width="130" height="173"></a> | [**Darwin 4078**](Darwin4078) | 1986 | Data East Corporation | On a 15 kHz CRT | | |
| <a href="Gigas"><img src="Gigas/screenshot.png" alt="Gigas / Free Kick / Omega" width="130" height="173"></a> | [**Gigas / Free Kick / Omega**](Gigas) | 1986 | Sega | On a 15 kHz CRT, other versions in simulation | | With Flip Screen on, objects stay in line with the background in Gigas, Omega and Perfect Billiard. Worked out from the programs. |
| <a href="HalleysComet"><img src="HalleysComet/screenshot.png" alt="Halley's Comet" width="130" height="173"></a> | [**Halley's Comet**](HalleysComet) | 1986 | Taito America (Coin-It license) | On a 15 kHz CRT, other versions in simulation | Yes | Picture circuit, colours, interrupts and sound follow Taito's schematics. MAME leaves out the colour PROMs and plays all voices equally loud. |
| <a href="MerlinsMoneyMaze"><img src="MerlinsMoneyMaze/screenshot.png" alt="Merlin's Money Maze" width="130" height="173"></a> | [**Merlin's Money Maze**](MerlinsMoneyMaze) | 1986 | Zilec-Zenitone | On a 15 kHz CRT | Partly: Ping Pong main board | Sound effects run at their full speed, 8 times faster than in MAME, and the blinking LO is drawn. Worked out from the program and a schematic of a sister board. |
| <a href="MightyGuy"><img src="MightyGuy/screenshot.png" alt="Mighty Guy" width="130" height="173"></a> | [**Mighty Guy**](MightyGuy) | 1986 | Nichibutsu | On a 15 kHz CRT | | The chip that plays the music is built in and runs the game's own data. How it works was found by others. |
| <a href="PanicRoad"><img src="PanicRoad/screenshot.png" alt="Panic Road" width="130" height="173"></a> | [**Panic Road**](PanicRoad) | 1986 | Seibu Kaihatsu (Taito license) | On a 15 kHz CRT, other versions in simulation | | The ball no longer goes through walls and flippers. The order of the dots was worked out from the program. |
| <a href="ThePredators"><img src="ThePredators/screenshot.png" alt="The Predators" width="130" height="173"></a> | [**The Predators**](ThePredators) | 1986 | Williams / Q Video System | On a 15 kHz CRT | Partly: Road Kings, for the speech | The lines move at the right speed, using the board's PROMs. MAME has done the same since November 2026, and the method is from there. The speech goes through the filter of a related board. |
| <a href="SamuraiNihonIchi"><img src="SamuraiNihonIchi/screenshot.png" alt="Samurai Nihon-Ichi / Mission 660 / VS Gong Fight" width="130" height="173"></a> | [**Samurai Nihon-Ichi / Mission 660 / VS Gong Fight**](SamuraiNihonIchi) | 1984 to 1986 | Kaneko / Wood Place | On a 15 kHz CRT, other versions in simulation | | VS Gong Fight has a file that corrects the black boxer, one wrong byte. Mission 660 and The Alphax Z have their Flip Screen switch, as in the manual. |
| <a href="Chanbara"><img src="Chanbara/screenshot.png" alt="Chanbara" width="130" height="173"></a> | [**Chanbara**](Chanbara) | 1985 | Data East Corporation | On a 15 kHz CRT | | The music has the speed of a recording of a real board. In MAME it is 15% slower. |
| <a href="CounterSteer"><img src="CounterSteer/screenshot.png" alt="Counter Steer" width="130" height="173"></a> | [**Counter Steer**](CounterSteer) | 1985 | Data East Corporation | On a 15 kHz CRT | | Runs at the right speed as far as known: at 1.5 MHz the rides recorded in the ROM stay on the road. MAME's 2 MHz is in the menu. |
| <a href="FieldCombat"><img src="FieldCombat/screenshot.png" alt="Field Combat" width="130" height="173"></a> | [**Field Combat**](FieldCombat) | 1985 | Jaleco | On a 15 kHz CRT | | The game no longer stops at the title once nine scores are in the list. The program showed what an unknown chip has to answer. |
| <a href="PingPongKing"><img src="PingPongKing/screenshot.png" alt="Ping-Pong King" width="130" height="173"></a> | [**Ping-Pong King**](PingPongKing) | 1985 | Taito America Corporation | On a 15 kHz CRT | Partly: sound of a sister board | No coin gets lost. Three small processors that were never read out were written new, from what the programs expect. |
| <a href="Tryout"><img src="Tryout/screenshot.png" alt="Pro Baseball Skill Tryout" width="130" height="173"></a> | [**Pro Baseball Skill Tryout**](Tryout) | 1985 | Data East Corporation | On a 15 kHz CRT | Partly: sister game B-Wings | Service gives a credit, two unknown switches have names, and the background is clean for player 2 at a table. All worked out from the program. |
| <a href="ProgressiveMusicTrivia"><img src="ProgressiveMusicTrivia/screenshot.png" alt="Progressive Music Trivia / Super Trivia Master" width="130" height="173"></a> | [**Progressive Music Trivia / Super Trivia Master**](ProgressiveMusicTrivia) | 1985 | Enerdyne Technologies Inc. | On a 15 kHz CRT, other versions in simulation | | Super Trivia Master: one of its two damaged colour PROMs was identified and replaced by the good copy of a sister game. |
| <a href="SpecialForces"><img src="SpecialForces/screenshot.png" alt="Special Forces 1 and 2" width="130" height="173"></a> | [**Special Forces 1 and 2**](SpecialForces) | 1985 | Senko Industries (Magic Electronics Inc. license) | On a 15 kHz CRT | | |
| <a href="Submarine"><img src="Submarine/screenshot.png" alt="Submarine" width="130" height="173"></a> | [**Submarine**](Submarine) | 1985 | Sigma | On a 15 kHz CRT | | The music is in tune, going by the program's note table, and the title has no shifted bricks. The second coin slot works. |
| <a href="SuperWing"><img src="SuperWing/screenshot.png" alt="Super Wing" width="130" height="173"></a> | [**Super Wing**](SuperWing) | 1985 | Wing | On a 15 kHz CRT | | The second table plays. In MAME the game crashes there. 221 bytes of a damaged ROM dump are repaired, worked out from the program. |
| <a href="TankBusters"><img src="TankBusters/screenshot.png" alt="Tank Busters" width="130" height="173"></a> | [**Tank Busters**](TankBusters) | 1985 | Tehkan / Valadon Automation | On a 15 kHz CRT | | The music has about the speed of a recording. In MAME it is too slow. The picture turns for player 2 at a table, as the manual shows. |
| <a href="TriviaWhiz"><img src="TriviaWhiz/screenshot.png" alt="Trivia ? Whiz" width="130" height="173"></a> | [**Trivia ? Whiz**](TriviaWhiz) | 1985 | Merit | On a 15 kHz CRT, other versions in simulation | | The coin lockout and the switch for the type of table work. Both were found in the programs. |
| <a href="TriviaMaster"><img src="TriviaMaster/screenshot.png" alt="Trivia Master / Trivia Genius" width="130" height="173"></a> | [**Trivia Master / Trivia Genius**](TriviaMaster) | 1985 | Enerdyne Technologies Inc. | On a 15 kHz CRT, other versions in simulation | Yes | Organ notes ring on while the next ones play, from the schematics and the sound chip's data sheet. |
| <a href="BirdieKing"><img src="BirdieKing/screenshot.png" alt="Birdie King / Birdie King 2 / Birdie King 3" width="130" height="173"></a> | [**Birdie King / Birdie King 2 / Birdie King 3**](BirdieKing) | 1982 to 1984 | Taito | Birdie King on a 15 kHz CRT, 2 and 3 over HDMI | Yes, those of Birdie King 2 | The crow is in its right place and the second coin slot follows its switch, both from the schematics. |
| <a href="ChineseHero"><img src="ChineseHero/screenshot.png" alt="Chinese Hero / Dynamic Ski" width="130" height="173"></a> | [**Chinese Hero / Dynamic Ski**](ChineseHero) | 1984 | Taiyo System | On a 15 kHz CRT, other versions in simulation | Yes, those of Chinese Hero | Sprites are zoomed with the board's own PROMs. Processor waits, sample filter and colour steps follow the schematics. Dynamic Ski turns the picture for player 2 at a table, worked out from the program. |
| <a href="DDay"><img src="DDay/screenshot.png" alt="D-Day (Jaleco)" width="130" height="173"></a> | [**D-Day (Jaleco)**](DDay) | 1984 | Jaleco | On a 15 kHz CRT, other versions in simulation | | |
| <a href="Equites"><img src="Equites/screenshot.png" alt="Equites" width="130" height="173"></a> | [**Equites**](Equites) | 1984 | Alpha Denshi | Equites, Bull Fighter and Gekisou on a 15 kHz CRT, other versions in simulation | Yes, the sound board | Drums, bass and speech follow the schematic of the sound board. MAME plays recordings for the drums. Moving objects keep in step with the background. |
| <a href="ParallelTurn"><img src="ParallelTurn/screenshot.png" alt="Parallel Turn" width="130" height="173"></a> | [**Parallel Turn**](ParallelTurn) | 1984 | Jaleco | On a 15 kHz CRT | | |
| <a href="Pinbo"><img src="Pinbo/screenshot.png" alt="Pinbo / Lasso" width="130" height="173"></a> | [**Pinbo / Lasso**](Pinbo) | 1984 | Jaleco | On a 15 kHz CRT | | |
| <a href="TaxiDriver"><img src="TaxiDriver/screenshot.png" alt="Taxi Driver" width="130" height="173"></a> | [**Taxi Driver**](TaxiDriver) | 1984 | Graphic Techno | On a 15 kHz CRT | | The police cars and other traffic are there. MAME lacks that layer. The program showed how two unused ROMs are drawn. |
| <a href="Jantotsu"><img src="Jantotsu/screenshot.png" alt="4nin-uchi Mahjong Jantotsu" width="130" height="173"></a> | [**4nin-uchi Mahjong Jantotsu**](Jantotsu) | 1983 | Sanritsu | On a 15 kHz CRT | | The switch for the playing time has the right values, read from the program. MAME has some the wrong way round. |
| <a href="CarJamboree"><img src="CarJamboree/screenshot.png" alt="Car Jamboree" width="130" height="173"></a> | [**Car Jamboree**](CarJamboree) | 1983 | Omori Electric Co., Ltd. | On a 15 kHz CRT | | |
| <a href="CommandoSega"><img src="CommandoSega/screenshot.png" alt="Commando (Sega)" width="130" height="173"></a> | [**Commando (Sega)**](CommandoSega) | 1983 | Sega | On a 15 kHz CRT | Partly: Loco-Motion, same type of board | Which object covers which follows the board's schematic. |
| <a href="CosmicChasm"><img src="CosmicChasm/screenshot.png" alt="Cosmic Chasm" width="130" height="173"></a> | [**Cosmic Chasm**](CosmicChasm) | 1983 | Cinematronics / GCE | On a 15 kHz CRT | Yes | The sounds have the balance given by the resistors in the schematics. In MAME some are far too loud. |
| <a href="Daifugo"><img src="Daifugo/screenshot.png" alt="Dai-Fugo" width="130" height="173"></a> | [**Dai-Fugo**](Daifugo) | 1983 | Seta Kikaku / Sega (Esco Trading Co license) | On a 15 kHz CRT | | Runs its own program, where MAME needs a changed one from a sister game. The difficulty switch is the right way round. |
| <a href="FightingRoller"><img src="FightingRoller/screenshot.png" alt="Fighting Roller / Roller Aces" width="130" height="173"></a> | [**Fighting Roller / Roller Aces**](FightingRoller) | 1983 | Kaneko | On a 15 kHz CRT | | A letter of the title no longer blinks. MAME hides objects at one position. |
| <a href="FlipperJack"><img src="FlipperJack/screenshot.png" alt="Flipper Jack" width="130" height="173"></a> | [**Flipper Jack**](FlipperJack) | 1983 | Jackson Co., Ltd. | On a 15 kHz CRT | | The letters in the title have their red shadow, from a colour PROM MAME doesn't use. The picture moves when you shake the table. |
| <a href="Joinem"><img src="Joinem/screenshot.png" alt="Joinem / Uncle Poo / Super Triv / Lover Boy" width="130" height="173"></a> | [**Joinem / Uncle Poo / Super Triv / Lover Boy**](Joinem) | 1983 | Global Corporation | On a 15 kHz CRT | Partly: Jack the Giantkiller | Super Triv: notes no longer hang for seconds. The sound program gets the timer signal it waits for. |
| <a href="JoshiVolleyball"><img src="JoshiVolleyball/screenshot.png" alt="Joshi Volleyball" width="130" height="173"></a> | [**Joshi Volleyball**](JoshiVolleyball) | 1983 | Allumer / Taito | On a 15 kHz CRT | | Runs at the speed measured in a video of a real board, with the crowd and the sound of the ball. In MAME it is too fast. |
| <a href="JoyfulRoad"><img src="JoyfulRoad/screenshot.png" alt="Joyful Road / Munch Mobile" width="130" height="173"></a> | [**Joyful Road / Munch Mobile**](JoyfulRoad) | 1983 | SNK | On a 15 kHz CRT | Yes | All pages of the picture memory are there, and the game runs at 60.4 Hz, not 57. Both come from the schematics. |
| <a href="Mouser"><img src="Mouser/screenshot.png" alt="Mouser" width="130" height="173"></a> | [**Mouser**](Mouser) | 1983 | UPL | On a 15 kHz CRT, other versions in simulation | Partly: Crazy Climber picture circuit | Scrolled characters get their colour dot by dot, as on the related Crazy Climber board. MAME simplifies this. |
| <a href="Popper"><img src="Popper/screenshot.png" alt="Popper" width="130" height="173"></a> | [**Popper**](Popper) | 1983 | Omori Electric | On a 15 kHz CRT | | The colours follow the board's resistors. The Continue switch has its name, found in the game's own switch list. |
| <a href="StuntAir"><img src="StuntAir/screenshot.png" alt="Stunt Air" width="130" height="173"></a> | [**Stunt Air**](StuntAir) | 1983 | Nuova Videotron | On a 15 kHz CRT | | |
| <a href="SuperRider"><img src="SuperRider/screenshot.png" alt="Super Rider" width="130" height="173"></a> | [**Super Rider**](SuperRider) | 1983 | Taito (Venture Line license) | On a 15 kHz CRT | Partly: The Pit, related board | |
| <a href="SwingingSingles"><img src="SwingingSingles/screenshot.png" alt="Swinging Singles" width="130" height="173"></a> | [**Swinging Singles**](SwingingSingles) | 1983 | Yachiyo Denki / Entertainment Enterprises | On a 15 kHz CRT | | The speech plays. It is silent in MAME. The format of the speech ROMs was worked out. |
| <a href="TimeAttacker"><img src="TimeAttacker/screenshot.png" alt="Time Attacker" width="130" height="173"></a> | [**Time Attacker**](TimeAttacker) | 1983 | Shonan | On a 15 kHz CRT | | The melody plays, made by ear from recordings of a real board. MAME has no tune. |
| <a href="TimeLimit"><img src="TimeLimit/screenshot.png" alt="Time Limit / Progress" width="130" height="173"></a> | [**Time Limit / Progress**](TimeLimit) | 1983 | Chuo | On a 15 kHz CRT, other versions in simulation | | The picture turns for player 2 at a table, as both programs ask for. |
| <a href="Vampire"><img src="Vampire/screenshot.png" alt="Vampire" width="130" height="173"></a> | [**Vampire**](Vampire) | 1983 | Entertainment Enterprises, Ltd. | On a 15 kHz CRT | | Every note of the music has its right length. The program showed which timer it waits for. |
| <a href="CatAndMouse"><img src="CatAndMouse/screenshot.png" alt="Cat and Mouse" width="130" height="173"></a> | [**Cat and Mouse**](CatAndMouse) | 1982 | Zaccaria | On a 15 kHz CRT, other versions in simulation | Partly: sister game Lazarian | |
| <a href="JollyJogger"><img src="JollyJogger/screenshot.png" alt="Jolly Jogger / Frog & Spiders" width="130" height="173"></a> | [**Jolly Jogger / Frog & Spiders**](JollyJogger) | 1982 | Taito Corporation | On a 15 kHz CRT | | |
| <a href="KoiKoi"><img src="KoiKoi/screenshot.png" alt="Koi Koi / Koi Koi Part 2" width="130" height="173"></a> | [**Koi Koi / Koi Koi Part 2**](KoiKoi) | 1982 | Chubukiko / Best Data System | On a 15 kHz CRT, other versions in simulation | | Koi Koi can be played. In MAME its inputs are the wrong way round. Colours come from the board's chip data and a video of a real machine. |
| <a href="Looping"><img src="Looping/screenshot.png" alt="Looping / Sky Bumper" width="130" height="173"></a> | [**Looping / Sky Bumper**](Looping) | 1982 | Video Games GmbH / Venture Line | Both games on a 15 kHz CRT | Yes | Repeated phrases are spoken, which MAME can leave out. The program shows when they should play. |
| <a href="EposTristar"><img src="EposTristar/screenshot.png" alt="Megadon / Eeekk! and other Epos games" width="130" height="173"></a> | [**Megadon / Eeekk! and other Epos games**](EposTristar) | 1982 | Epos Corporation (Photar Industries license) | On a 15 kHz CRT | Partly: Tristar 8000 board only | |
| <a href="NightMare"><img src="NightMare/screenshot.png" alt="Night Mare" width="130" height="173"></a> | [**Night Mare**](NightMare) | 1982 | E.F.O. | On a 15 kHz CRT, at 60 Hz | Yes | The colours were worked out from the schematics and the video chip's data sheet. MAME's are in the menu. |
| <a href="Quantum"><img src="Quantum/screenshot.png" alt="Quantum" width="130" height="173"></a> | [**Quantum**](Quantum) | 1982 | General Computer Corporation (Atari license) | On a 15 kHz CRT, other versions in simulation | Yes | |
| <a href="SkyArmy"><img src="SkyArmy/screenshot.png" alt="Sky Army" width="130" height="173"></a> | [**Sky Army**](SkyArmy) | 1982 | Shoei | On a 15 kHz CRT | | |
| <a href="StrikeBowling"><img src="StrikeBowling/screenshot.png" alt="Strike Bowling" width="130" height="173"></a> | [**Strike Bowling**](StrikeBowling)<br>[Second list](README.md#games-with-known-issues) | 1982 | Taito | On a 15 kHz CRT | | With two players at a table, the pins and the ball line up with the lane for player 2. MAME shows them beside it. |
| <a href="TenSpot"><img src="TenSpot/screenshot.png" alt="Ten Spot" width="130" height="173"></a> | [**Ten Spot**](TenSpot) | 1982 | Thomas Automatics | On a 15 kHz CRT | Partly: Galaxian | The menu board that picks a game works, and all ten games have the right pictures. An unexplained PROM turned out to choose them. |
| <a href="Vega"><img src="Vega/screenshot.png" alt="Vega" width="130" height="173"></a> | [**Vega**](Vega) | 1982 | Olympia | On a 15 kHz CRT | Yes | Colours and the places of the objects follow the board's schematics. MAME calls both unfinished. |
| <a href="Wiping"><img src="Wiping/screenshot.png" alt="Wiping / Rug Rats / Fire Battle" width="130" height="173"></a> | [**Wiping / Rug Rats / Fire Battle**](Wiping) | 1982 | Nichibutsu | On a 15 kHz CRT, Fire Battle in simulation | Partly: Rug Rats, same board as Wiping | Wiping and Rug Rats play their music at the speed of the schematics, slightly slower than MAME. Fire Battle runs unchanged after a lost life, and its background is grey as in a recording of a real board. |
| <a href="ProGolf"><img src="ProGolf/screenshot.png" alt="18 Holes Pro Golf" width="130" height="173"></a> | [**18 Holes Pro Golf**](ProGolf) | 1981 | Data East Corporation | On a 15 kHz CRT | | Set 2 plays. Two decoding mistakes were found by comparing it with set 1. The picture turns for player 2 at a table. |
| <a href="BlackHoleEFG"><img src="BlackHoleEFG/screenshot.png" alt="Black Hole (EFG Sanremo)" width="130" height="173"></a> | [**Black Hole (EFG Sanremo)**](BlackHoleEFG)<br>[Second list](README.md#games-with-known-issues) | 1981 | EFG Sanremo | On a 15 kHz CRT | | An unknown switch was found to give a bonus life at 5000 points. |
| <a href="CocoLoco"><img src="CocoLoco/screenshot.png" alt="Coco Loco" width="130" height="173"></a> | [**Coco Loco**](CocoLoco) | 1981 | Petaco S.A. | On a 15 kHz CRT, other versions in simulation | | The 25 peseta coin works, and Coco Doble has its second joystick. Both were found in the programs. |
| <a href="ElFinDelTiempo"><img src="ElFinDelTiempo/screenshot.png" alt="El Fin Del Tiempo" width="130" height="173"></a> | [**El Fin Del Tiempo**](ElFinDelTiempo) | 1981 | Niemer | On a 15 kHz CRT | | Has the stars and the blue sky, fitted to photos and a video of a real board. Sound commands no longer get lost. |
| <a href="Ron2"><img src="Ron2/screenshot.png" alt="Futari Mahjong Ron II" width="130" height="173"></a> | [**Futari Mahjong Ron II**](Ron2) | 1981 | Sanritsu | On a 15 kHz CRT, other versions in simulation | | Colours come from the board's PROMs and were compared with photos. The four spoken words play. MAME has neither. |
| <a href="Gomoku"><img src="Gomoku/screenshot.png" alt="Gomoku Narabe Renju" width="130" height="173"></a> | [**Gomoku Narabe Renju**](Gomoku) | 1981 | Nichibutsu | On a 15 kHz CRT | | Speech and stone click fade as the program says, where MAME sets them by hand. The picture turns for player 2 at a table. |
| <a href="GrandChampion"><img src="GrandChampion/screenshot.png" alt="Grand Champion" width="130" height="173"></a> | [**Grand Champion**](GrandChampion) | 1981 | Taito | On a 15 kHz CRT | Yes | Has the fog, the engine noise, the sound filters and your own car on the radar, which MAME lacks. Built from the schematics. |
| <a href="TheHand"><img src="TheHand/screenshot.png" alt="The Hand / Got-Ya" width="130" height="173"></a> | [**The Hand / Got-Ya**](TheHand) | 1981 | T.I.C. | On a 15 kHz CRT, other versions in simulation | Yes | The speech chip works: voices and jingles are decoded from the ROMs, though their tone is an estimate. MAME can only play recordings. |
| <a href="ImolaGP"><img src="ImolaGP/screenshot.png" alt="Imola Grand Prix" width="130" height="173"></a> | [**Imola Grand Prix**](ImolaGP) | 1981 | RB Bologna | On a 15 kHz CRT | | The car no longer pulls to one side only, and pedal and gear lever work. Both were worked out from the program. |
| <a href="MarineDate"><img src="MarineDate/screenshot.png" alt="Marine Date" width="130" height="173"></a> | [**Marine Date**](MarineDate)<br>[Second list](README.md#games-with-known-issues) | 1981 | Taito | On a 15 kHz CRT | | The background behind the score is black, and an unknown switch was found to set the score for the extra life. |
| <a href="Route16"><img src="Route16/screenshot.png" alt="Route 16 / Speak & Rescue" width="130" height="173"></a> | [**Route 16 / Speak & Rescue**](Route16) | 1980 and 1981 | Sun Electronics | On a 15 kHz CRT, other versions in simulation | Partly: all of Stratovox, half of Route 16 | Route 16 runs its unchanged program, with answers for its protection chip. Speech and explosion have the filters of the Stratovox schematics. |
| <a href="SpaceBugger"><img src="SpaceBugger/screenshot.png" alt="Space Bugger" width="130" height="173"></a> | [**Space Bugger**](SpaceBugger) | 1981 | Game-A-Tron | On a 15 kHz CRT | | The colours are no longer random. They come from the way the program marks each character. Red and blue may be swapped. |
| <a href="SuperTank"><img src="SuperTank/screenshot.png" alt="Super Tank" width="130" height="173"></a> | [**Super Tank**](SuperTank) | 1981 | Video Games GmbH | On a 15 kHz CRT | | The second coin slot and its price switch work, as the service manual describes. |
| <a href="TunnelHunt"><img src="TunnelHunt/screenshot.png" alt="Tunnel Hunt" width="130" height="173"></a> | [**Tunnel Hunt**](TunnelHunt) | 1981 | Atari | On a 15 kHz CRT | Yes | Colours and gun sights come from the board's PROMs, and the title repeats across the screen, from the schematics. |
| <a href="WarpWarp"><img src="WarpWarp/screenshot.png" alt="Warp & Warp / Gee Bee / Bomb Bee / Cutie Q" width="130" height="173"></a> | [**Warp & Warp / Gee Bee / Bomb Bee / Cutie Q**](WarpWarp) | 1978 to 1981 | Namco | On a 15 kHz CRT | Partly: Warp & Warp and Gee Bee | Sound effects have the pitch of the schematics, an octave higher than in MAME, and fade as the parts on them say. |
| <a href="AlienInvaders"><img src="AlienInvaders/screenshot.png" alt="Alien Invaders" width="130" height="173"></a> | [**Alien Invaders**](AlienInvaders)<br>[Second list](README.md#games-with-known-issues) | 1980 | Forbes? | On a 15 kHz CRT | | The second player's shields come back undamaged, with memory that MAME lacks. |
| <a href="AstroFighter"><img src="AstroFighter/screenshot.png" alt="Astro Fighter" width="130" height="173"></a> | [**Astro Fighter**](AstroFighter)<br>[Second list](README.md#games-with-known-issues): Saturn, Space Fighter Mark II | 1980 | Olympia | On a 15 kHz CRT | Yes | Astro Fighter and its copies: the sound is calculated from the circuit in the manual, where MAME plays recordings. Tomahawk 777 has all seven sounds and the picture rate of its schematic. In four copies every coin counts. |
| <a href="AstroInvader"><img src="AstroInvader/screenshot.png" alt="Astro Invader / Kamikaze / Space Intruder" width="130" height="173"></a> | [**Astro Invader / Kamikaze / Space Intruder**](AstroInvader) | 1979 and 1980 | Konami / Shoei | On a 15 kHz CRT, other versions in simulation | Yes, those of Astro Invader | The sound is calculated from the schematic of the game's own sound board. MAME plays recordings. |
| <a href="AttackUFO"><img src="AttackUFO/screenshot.png" alt="Attack UFO" width="130" height="173"></a> | [**Attack UFO**](AttackUFO) | 1980 | Ryoto Electric Co. | On a 15 kHz CRT | | Invaders and scores have the colours seen in photos of a real machine. The flying UFO's colour is still a guess. |
| <a href="FutureFlash"><img src="FutureFlash/screenshot.png" alt="Future Flash / Laser Base" width="130" height="173"></a> | [**Future Flash / Laser Base**](FutureFlash) | 1980 | Hoei | On a 15 kHz CRT, other versions in simulation | Partly: all but the analogue sound | Interrupts and the sky colour follow the schematics. At a table the second player has their own trackball. |
| <a href="MadAlien"><img src="MadAlien/screenshot.png" alt="Mad Alien" width="130" height="173"></a> | [**Mad Alien**](MadAlien) | 1980 | Data East | On a 15 kHz CRT, other versions in simulation | Partly: all but the CPU board | Engine, siren and explosions follow the sound circuit in the schematics, where MAME has several values wrong. |
| <a href="Quasar"><img src="Quasar/screenshot.png" alt="Quasar" width="130" height="173"></a> | [**Quasar**](Quasar) | 1980 | Zaccaria / Zelco | On a 15 kHz CRT, other versions in simulation | Yes | The enemy's shot has its sound, built from the circuit diagram in the manual. |
| <a href="R2DTank"><img src="R2DTank/screenshot.png" alt="R2D Tank" width="130" height="173"></a> | [**R2D Tank**](R2DTank) | 1980 | Sigma Enterprises | On a 15 kHz CRT | Partly: Spiders, same chips | The big tank in the title flashes, and the coin counters count. Both were worked out from the program. |
| <a href="SpaceCyclone"><img src="SpaceCyclone/screenshot.png" alt="Space Cyclone" width="130" height="173"></a> | [**Space Cyclone**](SpaceCyclone) | 1980 | Taito | On a 15 kHz CRT | | The picture turns for player 2 at a table, as the program asks for. MAME's silent sounds are made up here and can be switched off. |
| <a href="SpaceForce"><img src="SpaceForce/screenshot.png" alt="Space Force / Meteoroids" width="130" height="173"></a> | [**Space Force / Meteoroids**](SpaceForce) | 1980 | Venture Line | On a 15 kHz CRT | | The sound program gets the real signal of its sound chips. MAME gives it a random one. |
| <a href="BeamInvader"><img src="BeamInvader/screenshot.png" alt="Beam Invader / Dora-chan" width="130" height="173"></a> | [**Beam Invader / Dora-chan**](BeamInvader)<br>[Second list](README.md#games-with-known-issues) | 1979 | Teknon Kogyo | On a 15 kHz CRT | | |
| <a href="Dai3Wakusei"><img src="Dai3Wakusei/screenshot.png" alt="Dai 3 Wakusei / Warp-1 / Runaway" width="130" height="173"></a> | [**Dai 3 Wakusei / Warp-1 / Runaway**](Dai3Wakusei) | 1979 | Sun Electronics | On a 15 kHz CRT, other versions in simulation | | Runaway has the colours of its original flyer. The sound is calculated and tuned to recordings of a real board. |
| <a href="FastInvaders"><img src="FastInvaders/screenshot.png" alt="Fast Invaders" width="130" height="173"></a> | [**Fast Invaders**](FastInvaders) | 1979 | Fiberglass | On a 15 kHz CRT | Yes | The cannon, its shots, the shields, the collisions and the sound are there. MAME has none of them. Built from the original drawings. |
| <a href="FieldGoal"><img src="FieldGoal/screenshot.png" alt="Field Goal" width="130" height="173"></a> | [**Field Goal**](FieldGoal) | 1979 | Taito | On a 15 kHz CRT, other versions in simulation | Yes | Has all its sound, built from the circuits in the service manual. MAME has none. |
| <a href="Galaxia"><img src="Galaxia/screenshot.png" alt="Galaxia / Astro Wars" width="130" height="173"></a> | [**Galaxia / Astro Wars**](Galaxia) | 1979 | Zaccaria / Zelco | On a 15 kHz CRT, other versions in simulation | Partly: Astro Wars sound board | Has the sound of the sound board, calculated from the circuit in the Astro Wars manual. MAME has only simple tones. |
| <a href="MonkeyMagic"><img src="MonkeyMagic/screenshot.png" alt="Monkey Magic" width="130" height="173"></a> | [**Monkey Magic**](MonkeyMagic) | 1979 | Nintendo | On a 15 kHz CRT | | |
| <a href="RotaryFighter"><img src="RotaryFighter/screenshot.png" alt="Rotary Fighter / Space Stranger" width="130" height="173"></a> | [**Rotary Fighter / Space Stranger**](RotaryFighter) | 1979 | Kasco | On a 15 kHz CRT | Partly: Super Space Stranger, for Space Stranger | The colour strips lie as in photos of a real machine. The sounds of Space Stranger come from the circuits in a service manual. |
| <a href="SafariRally"><img src="SafariRally/screenshot.png" alt="Safari Rally" width="130" height="173"></a> | [**Safari Rally**](SafariRally) | 1979 | SNK | On a 15 kHz CRT, other versions in simulation | | |
| <a href="SpaceGuerrilla"><img src="SpaceGuerrilla/screenshot.png" alt="Space Guerrilla" width="130" height="173"></a> | [**Space Guerrilla**](SpaceGuerrilla) | 1979 | Omori Electric Co., Ltd. | On a 15 kHz CRT | | |
| <a href="SuperSpeedRace"><img src="SuperSpeedRace/screenshot.png" alt="Super Speed Race" width="130" height="173"></a> | [**Super Speed Race**](SuperSpeedRace) | 1979 | Midway (Taito license) | On a 15 kHz CRT | Yes | Crash noise, skid and engine pitch follow the circuits in the schematics. The tilt switch works. |
| <a href="VideoPinball"><img src="VideoPinball/screenshot.png" alt="Video Pinball / Solar War" width="130" height="173"></a> | [**Video Pinball / Solar War**](VideoPinball) | 1979 | Atari | On a 15 kHz CRT, other versions in simulation | Yes | The loudness of bell and bong follows the resistors in the schematics. Solar War takes coins without a special setting. |
| <a href="3DBowling"><img src="3DBowling/screenshot.png" alt="3-D Bowling" width="130" height="173"></a> | [**3-D Bowling**](3DBowling)<br>[Second list](README.md#games-with-known-issues) | 1978 | Meadows Games | On a 15 kHz CRT | Partly: game board | Runs at full speed, twice as fast as in MAME, going by the maker's drawing. The bowler no longer walks backwards. |
| <a href="BlockFever"><img src="BlockFever/screenshot.png" alt="Block Fever" width="130" height="173"></a> | [**Block Fever**](BlockFever) | 1978 | Nintendo | On a 15 kHz CRT | | |
| <a href="BlockChallenger"><img src="BlockChallenger/screenshot.png" alt="G.T. Block Challenger / TV Game 8080" width="130" height="173"></a> | [**G.T. Block Challenger / TV Game 8080**](BlockChallenger)<br>[Second list](README.md#games-with-known-issues) | 1978 | Sun Electronics / Gifu Tokki | On a 15 kHz CRT | | Six unknown switches have names, and the picture turns for player 2 at a table. Both were worked out from the program. |
| <a href="MiconKit"><img src="MiconKit/screenshot.png" alt="Micon-Kit Part II / Space Micon Kit" width="130" height="173"></a> | [**Micon-Kit Part II / Space Micon Kit**](MiconKit) | 1978 | SNK | On a 15 kHz CRT | | The 2 player start button works, and Space Micon Kit has the right replay scores. Both were found in the programs. |
| <a href="MiniGolf"><img src="MiniGolf/screenshot.png" alt="Mini Golf" width="130" height="173"></a> | [**Mini Golf**](MiniGolf)<br>[Second list](README.md#games-with-known-issues) | 1978 | Atari | On a 15 kHz CRT | | Runs at full speed and takes every coin, going by the board's timing PROM. The hole-in-one fanfare plays. |
| <a href="Indy800"><img src="Indy800/screenshot.png" alt="Indy 800" width="130" height="173"></a> | [**Indy 800**](Indy800) | 1975 | Kee Games (Atari) | On a 15 kHz CRT | Yes | Playable. MAME has only the list of ROMs. The circuit was built chip by chip from the schematics in the manual. |
| <a href="GalaxyGame"><img src="GalaxyGame/screenshot.png" alt="Galaxy Game" width="130" height="173"></a> | [**Galaxy Game**](GalaxyGame) | 1971 | Computer Recreations, Inc | On a 15 kHz CRT | | The fuel bars are visible and the picture doesn't flicker. Both follow the original program listing. |

## Games with known issues

These 18 game files can be played but are incomplete. They are not installed unless you ask for them: copy [downloader_rt-cores-issues.ini](downloader_rt-cores-issues.ini) to the same place as the first file and run update_all. In the list of all games above they are marked *Second list*.

| Game | Year | What is missing |
| --- | --- | --- |
| [Dive Bomber Squad (prototype)](DiveBomber) | 1989 | Never finished by its maker: the plane is missing from level 4 on, and bosses can't hurt you |
| [Strike Bowling](StrikeBowling) | 1982 | Music plays, but the ball, the gutter and the pins are silent |
| [Black Hole (EFG Sanremo)](BlackHoleEFG) | 1981 | No sound |
| [Marine Date](MarineDate) | 1981 | Silent unless you switch on the invented tune. The octopus may die by mistake, as in MAME; setting *Octopus Touch* to *Round* should prevent most of that |
| [Alien Invaders](AlienInvaders) | 1980 | Silent unless you switch on the tone that MAME made up |
| [Dora-chan](BeamInvader) | 1980 | No sound |
| [Beam Invader](BeamInvader), [Pacom Invader (sets 1 and 2)](BeamInvader) | 1979 | No sound |
| [Saturn](AstroFighter), [Space Fighter Mark II (sets 1 and 2)](AstroFighter) | 1979 | No sound |
| [3-D Bowling](3DBowling) | 1978 | Silent unless you switch on the invented sounds |
| [G.T. Block Challenger](BlockChallenger), [TV Game 8080](BlockChallenger) | 1978 | Silent unless you switch on the invented beeps |
| [Mini Golf (prototype)](MiniGolf) | 1978 | Only the hole-in-one fanfare plays. Other sounds are invented and off by default |
| [CTA Invader](BeamInvader), [World Invader](BeamInvader) | Not known | No sound |

To remove them again, delete that file and the games themselves. Deleting the file alone only stops the updates.

## Games left out

These versions don't work properly, so they are in neither list.

| Game | Why | Works instead |
| --- | --- | --- |
| [Catapult](EposTristar) | The only known ROM dump is damaged | None |
| [Counter Run (original version)](Gigas) | Its processor module was never read out | Counter Run, bootleg sets 1 and 3 |
| [Dynamic Trial 7 (alternate)](DynamicTrial7) | Coins give no credit | Dynamic Trial 7 |
| [Grand Champion (set 2)](GrandChampion) | Shows scattered letters and restarts, probably because of a bad ROM dump | Sets 1 and 3 |
| [Looping (US, set 4)](Looping) | Restarts about every 5 minutes of play | The other four versions |
| [Revenger '84 (older)](EposTristar) | The ROM dump is damaged | The newer version |
| [Space Bugger (main set)](SpaceBugger) | One ROM is badly dumped | Set 2 |

## Help wanted

Some games are incomplete because a drawing, a recording or a good copy of a chip is missing. If you can help with one of these, please [open an issue](https://github.com/rtype-cpu/MiSTer-RT-Cores/issues). Photos, scans and recordings of a real machine are welcome.

### Schematics and recordings

| Game | What is wanted | What it would fix |
| --- | --- | --- |
| [3-D Bowling](3DBowling#help-wanted-the-sound-board-schematic) | **Schematic "3-D Bowling Sound", Meadows Games drawing 025-0064, 2 sheets** | All sounds. They are invented now, and off by default |
| [Alien Invaders](AlienInvaders) | Sound circuit drawing or a recording | All sounds. MAME made up a tone, which is off by default |
| [Beam Invader / Dora-chan and others](BeamInvader) | Sound circuit drawing or a recording | All sounds. The games are silent |
| [Black Hole (EFG Sanremo)](BlackHoleEFG) | Sound circuit drawing or a recording | All sounds. The game is silent |
| [Fighting Roller](FightingRoller) | Sound circuit drawing or a recording | The analogue sound effects, which are missing |
| [G.T. Block Challenger / TV Game 8080](BlockChallenger) | Sound circuit drawing or a recording | All sounds. The beeps are invented, and off by default |
| [Marine Date](MarineDate) | Sound circuit drawing or a recording | All sounds. The tune is invented, and off by default |
| [Mini Golf (Atari, prototype)](MiniGolf) | Sound circuit drawing or a recording | All sounds except the hole-in-one fanfare |
| [Rotary Fighter](RotaryFighter) | Sound circuit drawing or a recording | All sounds. They are a guess |
| [Safari Rally](SafariRally) | Sound circuit drawing or a recording, or how the sound chip is wired | The pitch and length of every sound, which are a guess |
| [Saturn](AstroFighter), [Space Fighter Mark II](AstroFighter) | Sound circuit drawing or a recording | All sounds. Both games are silent |
| [Space Cyclone](SpaceCyclone) | Sound circuit drawing or a recording | Shots, explosions and the saucer, which are made up |
| [Space Guerrilla](SpaceGuerrilla) | Drawing of the sound boards OEC-5 and IOC2-A, or a recording | All sounds. They are an approximation |
| [Strike Bowling](StrikeBowling) | Sound circuit drawing or a recording | The rolling ball, the gutter and the pins, which are silent |
| [Space Force / Meteors](SpaceForce) | How a Meteors board makes the moving stars behind the picture | The stars, which are missing |

For 3-D Bowling, an original paper manual with the drawing was for sale [on eBay](https://www.ebay.com/itm/335657224775) on December 30, 2026. The listing may be gone by now. A scan of both sheets, from that copy or any other, is what is needed.

### Chips to be read again

This is for owners of the original boards. Please check your own chips against MAME, and if they are different or missing there, submit them to MAME. The cores can use them once MAME has them. **ROMs can't be posted or requested here.**

| Game | Which chips | What it would fix |
| --- | --- | --- |
| [Catapult](EposTristar), [Revenger '84 (older version)](EposTristar) | ROMs. The known dumps are damaged | These two don't run |
| [Counter Run (original version)](Gigas) | The processor module, which was never read out | This version doesn't run. Two bootlegs do |
| [Grand Champion (set 2)](GrandChampion), [Space Bugger (main set)](SpaceBugger) | ROMs. The known dumps are probably bad (Space Bugger: one ROM is) | These versions don't run. Others do |
| [Quiz Punch 2](QuizPunch) | One question ROM. The known dump is bad | Wrong or cut questions |
| [Super Trivia Master](ProgressiveMusicTrivia) | Both colour PROMs. The known dumps are bad | The colours of the title and message pages |
| [Super Wing](SuperWing) | Program ROM 6.8s, whose known dump is damaged, and the two colour PROMs, which were never read out | The second table without a repair, and the real colours |
| [Swinging Singles](SwingingSingles) | The colour PROMs, which were never read out. A photo of a running game helps too | All colours. They are a guess |

## What is in a folder

| | |
| --- | --- |
| `README.md` | Screenshot, controls, settings, known issues, credits and sources |
| `ROMS.md` | The ROM zips and files each game needs, with sizes and CRCs |
| `releases` | The newest build (`.rbf`) and the game files (`.mra`), without ROMs |
| `rtl` | The core's source |
| `sys` | The MiSTer framework |
| `sim` | Simulation and tests |
| `TECHNICAL_NOTES.md` | How the core works and how it was checked |

Every folder is a complete Quartus 17.0.2 project.

## Status

The picture and the controls of these games were checked on arcade CRTs with a virtual pad. Sound has not been compared with real boards.

Functions the original boards never had, such as Pause and most Flip Screen options, are marked "added".

## Credits and licence

The cores are free software under the GNU General Public License, version 3 or later. They would not exist without the work of these people. Thank you!

**The MiSTer project**

* [MiSTer FPGA](https://github.com/MiSTer-devel) by Alexey Melnikov (Sorgelig) and its contributors. Its framework is in every core. These people wrote the parts of it that the cores use:
  * Alexey Melnikov (Sorgelig): most of the framework
  * Till Harbaum: the link to the processor side and the scan doubler
  * [TEMLIB](http://www.temlib.org): the video scaler
  * Ludvig Strigeus: the hq2x filter
  * Mike Simone: luma and chroma signals for composite and S-Video
  * bellwood420: safe memory access when a core is changed
  * Ultra-Embedded.com: digital audio output

**Processors and sound chips**

* [Jose Tejada (jotego)](https://github.com/jotego): the sound chips jt12, jt49, jt51, jtopl and jt6295, and the processors jt65c02 and jt8051. His files name Sauraen, Nemesis, Alexey Khokholov (Nuke.YKT) and Andete for their research.
* Daniel Wallner: the Z80 ([T80](https://opencores.org/projects/t80)), with later work by Mike Johnson (MikeJ, [fpgaarcade.com](http://www.fpgaarcade.com)), Sean Riddle, TobiFlex and Sorgelig
* Guy Hutchison: the Z80 of The Hand (TV80), after Daniel Wallner's
* Daniel Wallner, Mike Johnson, Wolfgang Scherr and Morten Leikvoll: the 6502 (T65), with fixes by ehenciak, foft, ost and SzGy
* Jorge Cwik: the 68000 ([fx68k](https://github.com/ijor/fx68k))
* Greg Miller: the 6809 ([mc6809](https://github.com/cavnex/mc6809))
* Arlet Ottens: the 6502 ([verilog-6502](https://github.com/Arlet/verilog-6502))
* Arnim Laeuger: the COP420 (T400)
* nand2mario: the 8086 and 8088 ([z8086](https://github.com/nand2mario/z8086))
* Kevin Coleman: the TMS34010
* Aitor Gómez García: the 80286 ([SPK286](https://github.com/spark2k06/SPK286))
* Raki: the YM2413 ([IKAOPLL](https://github.com/ika-musume/IKAOPLL))

**Research**

* [The MAME team](https://github.com/mamedev/mame): MAME's source was the reference for most of these boards. Each core's page names the files that were used and their authors.
* Matthew Westcott: volume levels of the AY-3-8910
* [The openMSX project](https://openmsx.org): memory timing of the V9938 video chip
* Everyone who scanned and shared the schematics, manuals and data sheets named on the pages

Each core's page says which of these parts it uses. The full licence texts are in [LICENCES.md](LICENCES.md). Is a name missing or wrong? Please [open an issue](https://github.com/rtype-cpu/MiSTer-RT-Cores/issues).
