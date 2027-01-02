# Astro Fighter

Olympia, 1980. An arcade core for MiSTer FPGA.

Data East's first arcade board, with Astro Fighter and its many versions. Each wave has other enemies, and the last boss refuels you.

<img src="screenshot.png" alt="Astro Fighter" width="336" height="448">

A MiSTer screenshot, taken during play.

## Versions

| Game | MAME set |
| --- | --- |
| Asterion | `asterion` |
| Astro Battle (set 1) | `abattle` |
| Astro Battle (set 2) | `abattle2` |
| Astro Combat (encrypted) | `acombat4` |
| Astro Combat (newer, CB) | `acombat` |
| Astro Combat (older, PZ) | `acombato` |
| Astro Combat (unencrypted) | `acombat3` |
| Astro Fighter (Famaresa bootleg, set 1) | `astroff` |
| Astro Fighter (Famaresa bootleg, set 2) | `astroff2` |
| Astro Fighter (Taito) | `astroft` |
| Astro Fighter (set 1) | `astrof` |
| Astro Fighter (set 2) | `astrof2` |
| Astro Fighter (set 3) | `astrof3` |
| Astro Fire | `afire` |
| Saturn: Space Fighter 3D | `satsf3d` |
| Space Fighter Mark II (set 1) | `spfghmk2` |
| Space Fighter Mark II (set 2) | `spfghmk22` |
| Star Fighter (bootleg of Astro Fighter) | `strfight` |
| Super Star Battle | `sstarbtl` |
| Tomahawk 777 (rev 1) | `tomahawk1` |
| Tomahawk 777 (rev 5) | `tomahawk` |

The game is made for an upright monitor turned clockwise. The game files (`.mra`) are in [releases](releases). ROMs are not included: [ROMS.md](ROMS.md) lists the zip files and the ROMs inside, with sizes and CRCs.

**Only in the [second download list](../README.md#games-with-known-issues):** these games have a known issue. The other games of this core come with the normal list.

- **Saturn - Space Fighter 3D.** No sound at all: nobody has documented the sound circuit.
- **Space Fighter Mark II (set 1).** No sound at all: nobody has documented the sound circuit.
- **Space Fighter Mark II (set 2).** No sound at all: nobody has documented the sound circuit.

## Controls

| Control | Default on a MiSTer pad |
| --- | --- |
| Move | 2-way stick |
| Fire | A |
| Start, 1 player | Start |
| Start, 2 players | R |
| Coin | Select |
| Service | L |
| Pause (added) | X |

## Settings

- **Flip Screen** (additional functionality over original hardware) turns the picture by 180 degrees, for monitors mounted the other way round.
- **Colour PROM Wire Mod**: None, Inverted, Low, High.
- **Shot Sound**: Low, High.
- **H Position and V Position** (added) move the picture on a CRT.

## Tested

All 21 versions ran on a cabinet with a 15 kHz CRT, upright and steady. About 9 lines were cut at the right. Tomahawk 777 held at its new rate of 15.77 kHz and 56.3 Hz.

Inputs came from a virtual pad. Sound has not been compared with a real board, and real arcade controls have not been tried yet.

## What MAME marks as broken

**In MAME 0.289:** MAME marks the sound of all versions as imperfect. It plays recordings for Astro Fighter, and three versions (Saturn and Space Fighter Mark II) have no sound.

**In this core:**

- **Astro Fighter and its copies:** the sound is calculated from the circuit of the sound board in the owner's manual, part by part. No recordings are used.
- **Tomahawk 777:** all seven sounds follow the schematic of its own sound board. MAME does not model six of them. The picture has 280 lines at 56.3 Hz, also from its schematic.
- **Coins:** in four copies MAME counts only the first coin. Here every coin counts.

**Still a guess or not solved:**

- **Saturn and Space Fighter Mark II are still silent.** No drawing or recording of their sound was found.
- The pitch of the player's shot is uncertain, the menu has both readings. The amount of echo was set by a trimmer on the board.
- Four part values of Tomahawk 777's sound board are not on the drawing and were chosen.

This core builds on the work of the MAME authors named below.

## Known issues

- The tone of the player's shot is not certain. Shot Sound (test) has both.
- The colour PROM of one version, Saturn, is marked as a bad dump, so its colours may be wrong.
- Tomahawk 777 runs at 56.3 Hz, like its board. Earlier builds had 59.95 Hz. Some monitors may not hold the lower rate.

## Credits and sources

### MAME

This core was written with [MAME](https://github.com/mamedev/mame) as a reference. Thank you to the authors of these files:

| File | Used for | Authors | Licence |
| --- | --- | --- | --- |
| `src/mame/dataeast/astrof.cpp` | board description | Lee Taylor | BSD-3-Clause |
| `src/devices/sound/sn76477.cpp` | sound | Zsolt Vasvari | BSD-3-Clause |

MAME's licence text is in [licenses](licenses).

### Documents

* Astro Fighter owner's manual, Gremlin: schematics 800-3014 (CPU board, picture timing) and 800-3017 (sound)
* Tomahawk 777 [schematics, Electro-Sport 93-323 to 93-326](https://arcarc.xmission.com/Videogame/Data%20East/Tomahawk%20777/Schematics/Tomahawk%20Schematics.pdf): picture timing and sound

### Parts by others

* `sys/`: MiSTer framework by Alexey Melnikov (Sorgelig), Till Harbaum, Ludvig Strigeus, TEMLIB, Mike Simone, bellwood420 and Ultra-Embedded.com, GPL. The clock files in it are by Intel/Altera.
* `rtl/cpu6502.v`: 6502 by Arlet Ottens, free to use

### Licence

The core is GPL-3.0-or-later, see [LICENSE](LICENSE). How the core works and how it was checked: [technical notes](TECHNICAL_NOTES.md).
