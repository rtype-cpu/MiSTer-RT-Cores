# Fast Invaders: technical notes

**MAME status: not working, no sound** (sets fi6845 and fi8275). MAME only draws the characters: no cannon, no shots of the
player, no shields, no collisions, no sound. This core adds all of it after the original drawings, but no real machine or
video of one was at hand to compare with. Treat it as "not working in MAME, reconstructed".

8085 at 3.07 MHz, 8257, 8259, 6845 or 8275, 40 x 19 characters of 16 x 14 dots. Black and white, vertical, 640 x 266.
One core for both versions of the board, one .mra for each. All code for this board is new.

## Controls
Stick left and right, Fire, Start 1P, Start 2P, Coin, Tilt, Pause. The board has one set of controls for both players; here
both pads work. Tilt takes one credit away and does not end the game; the program does it so. The board has a coin counter but no coin lockout.
A coin pressed during a pause, or within 60 ms of the one before, would be lost on the board; this core keeps it and counts it.

## Menu
- Flip Screen (added): turns the picture round. The board can't do this. It adds about one frame of delay.
- CRT H Position (steps of 2 dots), CRT V Position (+8 to -23, 1 line each). Sync stays complete at every setting.
  A minus value of V Position moves the picture later in the raster: with Flip Screen on to the player's left, otherwise to the
  right. Down to -6 (-14 with Narrow Picture) the whole picture is shown. Each step beyond that also takes away one line at the
  far end, up to 9 lines; with Flip Screen on they are always black in this game. The end is -15, or -23 with Narrow Picture.
  A minus value of H Position moves the picture down with Flip Screen on, otherwise up.
- Narrow Picture: 292 lines a picture and not 284, at 16.04 kHz and 54.94 Hz. The 266 lines of the game get about 2.5 % closer
  together, so a tube that hides the edges shows about 6 lines more, and there are 8 more lines to move the picture.
  Picture Rate has no effect while this is on.
- Game Speed: Original, or Smooth (one game frame for each picture: 6845 version 9.9 % faster, 8275 version 8.0 %).
- Picture Rate: 55 Hz, or the board's own rate of about 50 Hz. Leave it at 55 Hz if your monitor does not take 50 Hz.
- Shot Speed (guess): see below.

## Picture rate and game speed
The board made 312 lines and 50.1 Hz (8275 version 50.9 Hz). The core shows 55.0 Hz and 15.625 kHz (Narrow Picture 54.9 Hz and 16.04 kHz), with the whole picture and
fewer blank lines. The game still runs at its original speed: every finished picture is shown, and about every 11th one twice,
so slow movement has a small, regular hitch. Smooth takes the hitch away and makes the game faster.
The program writes the picture timing into its 6845. In this core that has no effect on the monitor: sync comes from a fixed
generator of its own that also runs while loading.

## Switches
Ships: 1 to 9. The default here is 3; MAME has 8. The two other switches MAME lists as unknown are never read by the program.

## Where MAME is wrong
- **ROM order of fi6845.** r1.7a, r1.7b, r1.6a belong at 1400, 1600, 1800. MAME has r1.6a at 1400, r1.7a at 1800, r1.7b at 1A00.
  Only in the order used here does the code run on from one ROM into the next and do all jumps land on instructions.
- **PROM 93427.** Its four outputs are the top line, the shields, the cannon and the bottom line, in the order D0 to D3.
  MAME has them reversed.
- **DMA** stops the processor on the board. In MAME it takes no time.

## Guessed
- **Speed of the player's shot.** It comes from a 555 whose parts have no values on the drawing. 300 Hz here; the menu has
  200, 400 and 600 Hz.
- **Cannon.** One capacitor that sets how long it is drawn is hard to read. 33 nF fits: it shows the whole cannon, and with
  more the cannon falls apart at the far right on the 8275 version.
- **Length and height of the shot**, about 66 x 2 dots of the turned picture: calculated from the parts of the one-shots.
- **PROM dump.** Every odd address reads as all ones. No working board can have that, so only the even half is used.
- **Shields.** Each hole appears about 5 lines to one side of the shot (6845 version) or 6 to the other (8275 version). The
  two programs are the same here while the boards start the shields 11 lines apart, so at least one real board was off too.
- **Start 2P.** The board's memory of which start button was pressed is taken to last until the next start.
- **Port 70 bit 5** goes to the board's own reset on the drawing; it is ignored here.
- **8275 light pen** reads three characters late, as its data sheet says for the usual circuit. It decides which invader is hit.
- **Dark moments on the 8275 version.** When the program sets up the DMA too late, the characters are dark for one frame (about
  once in ten seconds of play) or for half a second to a second (before a game and when the player changes). The 8275 data
  sheet says so, and the timing comes from this core's processor and DMA, so a real board could do it a little more or less often.
- **Sound.** Built after the drawing of the sound board: fire, explosion, spaceship, march and invader hit. Pitches and fading
  times come from the parts. Not readable or not given, so guessed: the smoothing capacitor of the spaceship's wobble, one
  capacitor of the invader hit (taken as 33 nF, 200 Hz), the 4.7 uF of the fade circuits, and how far the two transistors
  move the pitch. The volumes are set to be sensible, not measured; by the drawing the mixer would overdrive heavily.

## ROMs
fi6845.zip as in MAME (merged set), or fi6845.zip and fi8275.zip. ROMs are not included.

## Checked
See COMPARISON.txt in the release. The 6845 version ran on a MiSTer with a 15 kHz tube on 2026-12-27 (default settings, Flip
Screen on). The 8275 version and Narrow Picture ran there
on 2026-12-28. Not tried on hardware yet: Smooth, and nobody has listened to the sound.
