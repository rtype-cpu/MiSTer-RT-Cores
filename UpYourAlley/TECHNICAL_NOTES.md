# Up Your Alley / Alley Master: technical notes

Two bowling games by Cinematronics on the Leland main board (81-12170-12), written from the board drawings and from what the programs do. MAME was used to compare the result with.

- `Up Your Alley.mra` (upyoural), `Alley Master.mra` (alleymas). The ROMs are not part of the core.
- Needs an SDRAM module.
- The monitor of these games is turned counter-clockwise. On a monitor turned clockwise set **Flip Screen (added)** to On. The board itself cannot turn the picture.

## Picture rate
The board makes 424 x 256 dots at 16.9 kHz and 66 pictures a second, too fast for a 15 kHz monitor. The core lets the game run at its own speed and shows its newest complete picture with a second generator at **15.70 kHz, 59.92 Hz**. A picture is never torn; about six a second are not shown. *CRT Settings, Picture Rate* gives the board's own rate, for a monitor made for it.

## Picture size
The game uses all 240 dots across the screen. A tube with little height loses 5 to 10 of them at the player's right, and with them part of the TTL column of the score sheet. *V Position* only moves the loss to the other side; the monitor's own size control is the cure.

## Controls
The cabinet has two analog sticks (speed and hook) and four buttons, used by the players in turns, so every pad does the same.

| | |
|---|---|
| Down, then Up (Up Your Alley) | swing back, throw. The faster the change, the faster the ball |
| Hold Down, then Up or let go (Alley Master) | the further back the stick, the faster the ball. The throw starts when the stick comes forward quickly |
| Left, Right | hook, while the ball rolls |
| Arrow Left, Arrow Right | aim |
| Man Left, Man Right | place the bowler |

The analog stick of a pad, a mouse, a trackball or a spinner work too. *Pad Stick Speed* sets how fast the direction pad moves the stick. In Alley Master that is only the way back, 0.4 s from the middle to the end at Normal; forward is at once.

Name entry: the stick chooses a letter, Arrow Left or Arrow Right enters it. Start 1P or Start 2P skips it.

## Settings
There are no DIP switches. Hold Start 1P and press Service for the service menu: Start 1P chooses, Start 2P enters. Settings and the player list are saved when the MiSTer menu is opened.

Up Your Alley restarts at a skipped name entry until its player list has been erased once in the service menu (the program does that, not the core). The `.mra` starts with the list as that menu leaves it.

*CRT Settings, Narrow Picture* (added, off by default) is for upright monitors that hide the first or last lines of the picture. *On* puts the lines 2.4 % closer together (16.09 kHz, 59.15 Hz). *On -10 Lines* also shows 230 lines instead of 240: at ten places five lines become four, and each dot leaves out the line that looks like its neighbour, so that no stroke of a letter gets lost and names and scores at both edges stay whole. The game does not get slower. The place can be moved with V Position. It does nothing at 16.9 kHz, with a scandoubler effect or with the scandoubler.

## Differences from MAME
- Alley Master reads its sticks through a serial converter (ADC0832). MAME does not have it and changes the program instead. The core has the converter and runs the program unchanged.
- Sound chip clock 1.79 MHz and one wait state for each access to it; the mixer has equal parts for the sound chip and both converters.
- Coins and Service make one interrupt for each press.
- While the program writes colours, the picture shows the colour it writes, as on the board.

## Parts by others
T80 processor (Daniel Wallner, MikeJ and others), jt49 sound chip (Jose Tejada), MiSTer framework (Sorgelig and others). GPL v3.
