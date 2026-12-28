#!/bin/sh
# rec.sh <set> <name> <seconds> <play file>: records with the patched MAME. MAME = its program, ROMS = the zip folder, OUT = where to
GXTRACE=$OUT/$2.tr GXFRAMES=$OUT/$2.fr GXSOUND=$OUT/$2.snd PLAYFILE=$4 "$MAME" "$1" -rompath "$ROMS" -video none -sound none -nothrottle -seconds_to_run "$3" \
	-skip_gameinfo -cfg_directory /tmp/gxcfg_$2 -nvram_directory /tmp/gxcfg_$2 -autoboot_script "$(dirname "$0")/play.lua" -autoboot_delay 0
