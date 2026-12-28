# New arcade cores for MiSTer FPGA

New cores for arcade games. Each game has its own folder with a screenshot, the controls, the settings, known issues and the full source. ROMs are not included.

## Install with update_all

1. Open [downloader_rtype-cpu_MiSTer-RT-Cores.ini](downloader_rtype-cpu_MiSTer-RT-Cores.ini) and press GitHub's download button (*Download raw file*).
2. Copy the file to the root of the MiSTer's SD card (`/media/fat`), next to `downloader.ini`. Keep its name.
3. Run update_all from the Scripts menu. It installs the cores and game files, and new versions arrive with every later update.

If you would rather not add a file, put these two lines at the end of `downloader.ini` instead:

```ini
[rtype-cpu/MiSTer-RT-Cores]
db_url = https://raw.githubusercontent.com/rtype-cpu/MiSTer-RT-Cores/db/db.json.zip
```

The games then appear in the Arcade menu. ROMs are not included: put the MAME zips of the games in `games/mame`. Each game's page lists its MAME sets.

The same database also installs our Warp & Warp and Rock'n Tread cores, see [MiSTer-RT-Cores](https://github.com/rtype-cpu/MiSTer-RT-Cores). To stop the updates, delete the file or the two lines.

## Games

| Screenshot | Game | Year | Maker | Tested |
| --- | --- | --- | --- | --- |
| <a href="GrandCross"><img src="GrandCross/screenshot.png" alt="Grand Cross" width="130"></a> | [**Grand Cross**](GrandCross) | 1994 | Excellent System | On a 15 kHz CRT |
| <a href="Equites"><img src="Equites/screenshot.png" alt="Equites" width="130"></a> | [**Equites**](Equites) | 1984 | Alpha Denshi | Equites on a 15 kHz CRT, other versions in simulation |
| <a href="TaxiDriver"><img src="TaxiDriver/screenshot.png" alt="Taxi Driver" width="130"></a> | [**Taxi Driver**](TaxiDriver) | 1984 | Graphic Techno | On a 15 kHz CRT |
| <a href="ParallelTurn"><img src="ParallelTurn/screenshot.png" alt="Parallel Turn" width="130"></a> | [**Parallel Turn**](ParallelTurn) | 1984 | Jaleco | On a 15 kHz CRT |
| <a href="DDay"><img src="DDay/screenshot.png" alt="D-Day (Jaleco)" width="130"></a> | [**D-Day (Jaleco)**](DDay) | 1984 | Jaleco | On a 15 kHz CRT |
| <a href="JoyfulRoad"><img src="JoyfulRoad/screenshot.png" alt="Joyful Road / Munch Mobile" width="130"></a> | [**Joyful Road / Munch Mobile**](JoyfulRoad) | 1983 | SNK | On a 15 kHz CRT |
| <a href="NightMare"><img src="NightMare/screenshot.png" alt="Night Mare" width="130"></a> | [**Night Mare**](NightMare) | 1982 | E.F.O. | On a 15 kHz CRT, at 60 Hz |
| <a href="Looping"><img src="Looping/screenshot.png" alt="Looping / Sky Bumper" width="130"></a> | [**Looping / Sky Bumper**](Looping) | 1982 | Video Games GmbH / Venture Line | Both games on a 15 kHz CRT |
| <a href="MadAlien"><img src="MadAlien/screenshot.png" alt="Mad Alien" width="130"></a> | [**Mad Alien**](MadAlien) | 1980 | Data East | On a 15 kHz CRT |
| <a href="SafariRally"><img src="SafariRally/screenshot.png" alt="Safari Rally" width="130"></a> | [**Safari Rally**](SafariRally) | 1979 | SNK | On a 15 kHz CRT |

## What is in a folder

| | |
| --- | --- |
| `README.md` | Screenshot, controls, settings, known issues, credits and sources |
| `releases` | Game files (`.mra`), without ROMs |
| `rtl` | The core's source |
| `sys` | The MiSTer framework |
| `sim` | Simulation and tests |
| `TECHNICAL_NOTES.md` | How the core works and how it was checked |

Every folder is a complete Quartus 17.0.2 project.

## Status

The picture and the controls of these games were checked on arcade CRTs with a virtual pad. Sound has not been compared with real boards.

Functions the original boards never had, such as Pause and most Flip Screen options, are marked "added".

## Credits and licence

The cores are free software under the GNU General Public License, version 3 or later. Each folder's `README.md` names the parts written by others, with their licences, the MAME files that were used as a reference with their authors, and the schematics, manuals and data sheets.
