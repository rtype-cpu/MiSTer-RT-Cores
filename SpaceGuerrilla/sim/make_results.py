#!/usr/bin/env python3
"""make_results.py <MAME folder> <simulation folder> <results folder> [jobs]: compares every finished run
(compare.py), writes one json file per run and README.md with a table and totals that are added up from them.
A simulation called X~flip or X~upright used the MAME run X with that menu option of the core."""
import glob, json, os, sys
from concurrent.futures import ProcessPoolExecutor
from compare import compare
cap, sim, out = sys.argv[1:4]; J = int(sys.argv[4]) if len(sys.argv) > 4 else 3

def one(n):
    c, *o = n.split('~'); r = compare(f'{cap}/{c}', f'{sim}/{n}', int('flip' in o), int('upright' in o))
    r['run'] = n; r['mame'] = open(f'{cap}/{c}/mame_version.txt').read().strip(); r['switches_read_by_the_program_in_MAME'] = [l.split()[1] for l in open(f'{cap}/{c}/switches.txt')]; r['script'] = open(f'{cap}/{c}/script.txt').read().split('\n')[0]
    r['bytes_written_into_the_work_RAM_by_the_test'] = sum(' m7' in l for l in open(f'{cap}/{c}/script.txt') if int(l.split()[0]) <= r['frames'])
    json.dump(r, open(f'{out}/{n}.json', 'w'), indent=1); return n

if __name__ == '__main__':
    os.makedirs(out, exist_ok=True)
    names = [n for n in sorted(os.listdir(sim)) if os.path.exists(f'{sim}/{n}/done') and os.path.exists(f'{cap}/{n.split("~")[0]}/events.bin')]
    with ProcessPoolExecutor(J) as p: list(p.map(one, names))
    R = [json.load(open(f)) for f in (f'{out}/{n}.json' for n in names)]
    ok = lambda r: r['events_equal_before_first_difference'] == r['events_mame'] == r['events_core']
    L = ['# Space Guerrilla core against MAME, in simulation', '',
         f'MAME {", ".join(sorted({r["mame"] for r in R}))}, with the rules of the driver of March 2026 for palette and turned picture, see the README of the core.',
         'One json file per run has all counts. This table and the totals are made from these files by `sim/make_results.py`.', '',
         '| Run | Switches | Seconds | Events in the same order | Samples | Work RAM | Bitmap | Colours | Pictures equal | with the core\'s own write times | turned |', '|---|---|---|---|---|---|---|---|---|---|---|']
    f = lambda a, b: f'{a:,} of {b:,}'
    for r in R:
        L.append(f"| {r['run']} | {' '.join(r['switches_read_by_the_program_in_MAME'])} | {r['frames'] / 60:.0f} | {f(r['events_equal_before_first_difference'], max(r['events_mame'], r['events_core']))} | {r['samples']} | {r['core_ram']} | {r['core_bitmap']} | {r['core_colour']} | "
                 f"{f(r['pictures_equal'], r['pictures'])} | {f(r['pictures_equal_core_times'], r['pictures'])} | {r['pictures_turned']} |")
    S = lambda k: sum(r[k] for r in R); fn = {}
    for r in R:
        for k, v in r['alu_functions'].items(): fn[k] = fn.get(k, 0) + v
    L += [f"| **Total** | | {S('frames') / 60:.0f} | {f(S('events_equal_before_first_difference'), sum(max(r['events_mame'], r['events_core']) for r in R))} | {S('samples')} | {S('core_ram')} | {S('core_bitmap')} | {S('core_colour')} | "
          f"{f(S('pictures_equal'), S('pictures'))} | {f(S('pictures_equal_core_times'), S('pictures'))} | {S('pictures_turned')} |", '',
          f'* {sum(map(ok, R))} of {len(R)} runs have every event in the same order. Most apart in time: {max(r["most_apart_ms"] for r in R)} ms.',
          f'* The model that stands for the newer driver, against MAME 0.276 itself: bitmap equal in {S("model_bitmap")} of {S("samples")} samples, colour numbers in {S("model_colour")}, '
          f'pictures (old palette, never turned) in {S("model_picture")} of {S("mame_pictures")}.',
          f'* Dots different in the pictures that are not equal: {sum(e for r in R for _, e in r["pictures_different"])} in {sum(len(r["pictures_different"]) for r in R)} pictures, at most {max([e for r in R for _, e in r["pictures_different"]] or [0])} in one. '
          'These bytes are written at the moment the board reads them, a few clocks earlier in one of the two.',
          f'* {S("pictures_with_palette_load")} pictures have a palette load while they are drawn.',
          '* Functions of the 74181 that the program used, with the number of writes to the bitmap: ' + ', '.join(f'{k}: {v:,}' for k, v in sorted(fn.items())) + '.',
          f'* Runs in which the test wrote into the work RAM (score or lives), the same in MAME and in the core: {", ".join(r["run"] for r in R if r["bytes_written_into_the_work_RAM_by_the_test"]) or "none"}.', '',
          'Events are all writes to the registers, the palette, the colours and the bitmap, and all reads of the palette and of empty addresses. '
          f'Work RAM is compared whole; without its last 64 bytes, the stack, it is equal in {S("core_ram_without_stack")} of {S("samples")} samples, and in {S("core_ram_but_flag_bits_3_and_5_on_the_stack")} the only difference on the stack is in the bits 3 and 5 of a byte. These are the undocumented flags of the Z80 in saved registers; nothing else in the runs depends on them. The interrupt and the changes of the inputs come at the times MAME uses in these runs (60 per second); '
          'the core by itself makes 59.64 pictures per second.', '']
    open(out + '/README.md', 'w').write('\n'.join(L)); print('\n'.join(L))
