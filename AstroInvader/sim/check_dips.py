"""Compares the switches in the .mra files with the port definitions of MAME.
usage: check_dips.py <astinvad.cpp> <releases folder>"""
import glob, re, sys
import xml.etree.ElementTree as ET
src = open(sys.argv[1]).read()
ALIAS = {'DEF_STR( 1C_1C )': '1 Coin/1 Credit', 'DEF_STR( 1C_2C )': '1 Coin/2 Credits', 'DEF_STR( 2C_1C )': '2 Coins/1 Credit', 'DEF_STR( 3C_1C )': '3 Coins/1 Credit'}
clean = lambda t: ALIAS.get(t, re.sub(r'DEF_STR\( (.*) \)|"(.*)"', lambda m: (m[1] or m[2]).replace('_', ' '), t)).strip()
def ports(name):
    body = re.search(r'INPUT_PORTS_START\( %s \)(.*?)INPUT_PORTS_END' % name, src, re.S)[1]
    inc = re.search(r'PORT_INCLUDE\( (\w+) \)', body)
    d = ports(inc[1]) if inc else {}
    port = cur = None
    for l in body.splitlines():
        if m := re.search(r'PORT_(?:START|MODIFY)\("(\w+)"\)', l): port = m[1]
        elif m := re.search(r'PORT_DIPNAME\( *(\w+), *(\w+), (.*?) \) *(?:PORT|//|$)', l):
            cur = (port, int(m[1], 16)); d = {k: v for k, v in d.items() if not (k[0] == port and k[1] & cur[1])}
            d[cur] = [clean(m[3]), int(m[2], 16), {}]
        elif m := re.search(r'PORT_DIPSETTING\( *(\w+), (.*?) \) *(?://|$)', l): d[cur][2][int(m[1], 16)] = clean(m[2])
    return d
bad = 0
for f in sorted(glob.glob(sys.argv[2] + '/*.mra')):
    x = ET.parse(f).getroot(); name = x.findtext('setname'); sw = x.find('switches'); default = int(sw.get('default'), 16)
    want = ports(re.search(r'GAME\([^,]*, *%s,[^,]*,[^,]*, *(\w+),' % name, src)[1]); n = 0
    for dip in sw:
        bits = [int(b) for b in dip.get('bits').split(',')]; ids = dip.get('ids').split(',')
        vals = [int(v) for v in dip.get('values').split(',')] if dip.get('values') else range(len(ids))
        got = {v << bits[0]: i for v, i in zip(vals, ids)}; mask = 0
        for v in got: mask |= v
        if dip.get('name') == 'Cabinet':
            ok = got == {0: 'Upright', 1 << bits[0]: 'Cocktail'} and not default & mask
        else:
            k = next((k for k in want if k[0] == 'IN1' and k[1] & mask), None); w = want.pop(k)
            ok = w[0] == dip.get('name') and all(w[2].get(v) == i.replace(' (same)', '') for v, i in got.items()) and default & k[1] == w[1]
            left = {v: i for v, i in w[2].items() if v not in got}
            if left: print(f'  {name}: {w[0]} leaves out', left)
        n += len(got); bad += not ok
        print(f'{name:10} {dip.get("name"):11} {"ok" if ok else "WRONG"}', {hex(v): i for v, i in got.items()})
    rest = [k for k in want if k[0] == 'IN1']
    if rest: print(f'  {name}: not in the .mra', [(hex(k[1]), want[k][0]) for k in rest])
sys.exit(bool(bad))
