#!/usr/bin/env python3
"""Reads the Quartus map report of a build: check_map.py output_files/Arcade-GrandChampion.map.rpt
Every warning about the core's own files that is not known, and every warning about missing drivers or latches anywhere, is an
error. 0 = nothing new. It can NOT see a register bit with a start value but no assignment: Quartus doesn't report those.
sim/check_drivers.sh finds them, so both have to be run."""
import re, sys

KNOWN = [  # number, text, why it is right
    ('10030', r'Net "(volume|lut)\.(data|waddr|we)_a"', 'tables that are only read'),
    ('10036', r'"cell_end"', 'kept for reading the drawings'),
    ('10230', r'at (sound|engine)\.sv', 'upper bits are always 0 there'),
    ('10027', r'at the video\.sv', 'index into a table that is not full'),
    ('13049', r'SD_', 'unused card pins'), ('13051', r'SD_', 'unused card pins'),
    ('14320', r'prom_obj', 'upper half of a 4 bit PROM'),
]
ALWAYS = {'10030', '10034', '10240', '10272', '10858', '12011', '12110', '12158', '13410', '14026', '19016'}  # no driver, latch, stuck pin
CORE = re.compile(r'/rtl/|Arcade-GrandChampion\.sv|emu:emu|emu_ports')
STUCK = re.compile(r'emu:emu\|board:board\|(?!.*(BusReq_s|BusAck|NMI_s|NMICycle|restart_l|engine_voice|found\[11\]))[^;]*;\s*Stuck at')

new = known = 0
for line in open(sys.argv[1], encoding='latin-1'):
    m = re.match(r'\s*(?:Critical )?Warning \((\d+)\)', line)
    if m and (CORE.search(line) or m.group(1) in ALWAYS):
        if any(n == m.group(1) and re.search(t, line) for n, t, _ in KNOWN): known += 1
        else: new += 1; print('NEW  ', line.strip()[:240])
    elif STUCK.search(line): new += 1; print('STUCK', re.sub(' +', ' ', line.strip())[:240])
if not known: sys.exit('no known warning found: is this the map report of this core?')
print(known, 'known,', new, 'new'); sys.exit(new > 0)
