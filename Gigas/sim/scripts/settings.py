#!/usr/bin/env python3
"""DIP switches for one comparison run, the same for MAME and the simulation.
usage: settings.py <set> <attract|play|long|flip|two|coins|dips01...dips15> [MAME .cfg file to write]
dips01 to dips15 move every switch on by one value each, so that together they
run every value of every switch except Flip Screen and Cabinet (flip and two).
Prints them as dsw1=... dsw2=... dsw3=... for tb run."""
import json, os, sys
name, kind = sys.argv[1:3]
g = next(g for g in json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'mra', 'games.json'))) if g['name'] == name)
values, cfg = {}, []
for port in ('DSW1', 'DSW2', 'DSW3'):
    v = 0xFF if port in g['dips'] else 0
    for mask, (what, default, options) in g['dips'].get(port, {}).items():
        new = default; keys = sorted(map(int, options))
        if kind == 'flip' and what == 'Flip Screen' or kind == 'two' and what == 'Cabinet': new = next(k for k in keys if k != default)
        if kind.startswith('dips') and what not in ('Flip Screen', 'Cabinet'): new = keys[(keys.index(default) + int(kind[4:])) % len(keys)]
        v = v & ~int(mask) | new
        if new != default: cfg.append(f'<port tag=":{port}" type="DIPSWITCH" mask="{mask}" defvalue="{default}" value="{new}" />')
    values[port] = v
if len(sys.argv) > 3 and cfg:
    open(sys.argv[3], 'w').write(f'<?xml version="1.0"?><mameconfig version="10"><system name="{name}"><input>{"".join(cfg)}</input></system></mameconfig>')
print(' '.join(f'{p.lower()}={v:#x}' for p, v in values.items()))
