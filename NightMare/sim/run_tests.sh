#!/bin/bash
# One run of make_tests.py against its MAME recording. run_tests.sh <test folder> <recordings> <main.bin> <run> <pictures>
# Recordings: <run>.ev.gz .pix.gz .wav from cap.lua, <run>.nv = MAME's EEPROM contents after the run
cd "$1"; H=$(dirname "$(readlink -f "$0")"); r=$4
zcat $2/$r.ev.gz > ev_$r
$H/obj_21/sim $3 ee_$r.bin core_$r $5 in=ev_$r keys=in_$r.txt ev pix au > log_$r.txt 2>&1
{ python3 $H/cmp_ev.py $2/$r.ev.gz core_$r.ev; python3 $H/cmp_pix.py $2/$r.pix.gz core_$r.pix.gz
  python3 $H/cmp_speech.py $2/$r.wav core_$r.s8
  [ -f $2/$r.nv ] && { cmp $2/$r.nv core_$r.nv && echo "EEPROM contents equal"; } } > res_$r.txt 2>&1
