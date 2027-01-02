# The Predators: technical notes

Core for *The Predators* (Williams / Q Video System, 1986 prototype), MAME set `predtors`. One ROM set, no ROMs included.
Author: rtype-cpu. 68000: fx68k by Jorge Cwik (GPL). MiSTer framework: MiSTer-devel (GPL).

## The game
Four players, each with a screen, in one shared game. The core runs all four stations, their sound boards and their inputs. A MiSTer has
one picture, so the menu chooses the player shown ("Player shown": Hawk, Falcon, Eagle, Condor). "Controller 1 plays: Player shown" keeps
controller 1 with the ship on screen; "Player 1" gives every controller its own ship. A change of the player shown takes effect at once;
the play field is complete again with the next picture the game draws (within 10 frames).

Fire starts a game and shoots, Pod drops a pod, Thrust accelerates; the stick turns the ship. Coins: left, center and right for every
player. Slam and Advance (operator menu, with the switch Auto / Manual) are in the button list.

## Picture and sound
15.625 kHz, 60.10 Hz, 388 x 232 visible, vertical (counter-clockwise). Flip Screen, CRT position and pause were added; the board has none.
The settings memory (scores, prices, audits) is saved when the menu opens after a change, or with "Save settings and scores".

## Where the core and MAME differ
* MAME runs 256 lines at 60 Hz; the core has 260 lines of 15.625 kHz, 60.10 Hz, as other Williams boards. Not measured on a board.
* Clocks of the video sequencer (4 MHz) and of the input processor are estimates, as in MAME.
* The speech goes through a low pass filter: 3473 Hz, 3330 Hz (two poles each) and 1593 Hz (one pole). It follows the
  schematic of a related board, the sound section of Williams' System 11 (drawing 16-8947 rev C, sheet 3, Road Kings manual),
  which has the same processor, addresses, PIA wiring, converter and speech chip. The game's own drawing is not known.
* Sound is at half of MAME's level, so that both boards of a station together never clip.
* The game draws random numbers in its idle loop, as fast as it has time. So no two machines play the same game, MAME and the core neither.

## Checks
Compared with MAME commit 394d1994 in simulation; all numbers are in RESULTS.txt of the release.
