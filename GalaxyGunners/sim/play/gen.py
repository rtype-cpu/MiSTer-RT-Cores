# input scripts: frame port value (active low: 1 coin, 2 start, 4 up, 8 down, 10 left, 20 right, 40 shot, 80 bomb)
import random, os
d = os.path.dirname(os.path.abspath(__file__))
def write(n, ev):
	st = {'p1': 0xff, 'p2': 0xff}; out = []
	for f, p, bit, on in sorted(ev, key=lambda e: (e[0], e[3])):
		st[p] = st[p] & ~bit if on else st[p] | bit; out.append(f'{f} {p} 0x{st[p]:02x}')
	open(f'{d}/{n}', 'w').write('\n'.join(out) + '\n')
def press(p, bit, f, n=6): return [(f, p, bit, 1), (f + n, p, bit, 0)]
def moves(p, a, b, seed):
	r = random.Random(seed); ev = []; f = a
	while f < b:
		n = r.randint(8, 50)
		for bit in r.choice([(0x10,), (0x20,), (4,), (8,), (0x14,), (0x24,), (0x18,), (0x28,)]):
			for b1 in ([0x10, 4] if bit == 0x14 else [0x20, 4] if bit == 0x24 else [0x10, 8] if bit == 0x18 else [0x20, 8] if bit == 0x28 else [bit]): ev += press(p, b1, f, n)
		f += n + r.randint(1, 10)
	f = a
	while f < b: n = r.randint(2, 5); ev += press(p, 0x40, f, n); f += n + r.randint(2, 6)
	f = a + 200
	while f < b: ev += press(p, 0x80, f, 5); f += r.randint(150, 400)
	return ev
write('one', press('p1', 1, 200) + press('p1', 2, 260) + moves('p1', 330, 6000, 1))
write('two', press('p1', 1, 200) + press('p2', 1, 230) + press('p1', 2, 260) + press('p2', 2, 280) + moves('p1', 330, 6000, 2) + moves('p2', 330, 6000, 3))
# four coins and a start: shows what the coinage gives
write('dip', sum((press('p1', 1, 120 + 24 * i) for i in range(4)), []) + press('p1', 2, 240) + moves('p1', 300, 6000, 4))
# coins of 0.1, 0.5 and 2 s in both slots, then two starts
write('coins', press('p1', 1, 120, 6) + press('p1', 1, 150, 30) + press('p1', 1, 210, 120) + press('p2', 1, 360, 6) + press('p2', 1, 390, 30) + press('p2', 1, 450, 120) + press('p1', 2, 600) + press('p2', 2, 630))
# 150 s; a coin and a start every 12 s, so that play goes on after a game over
def again(p, b): return sum((press(p, 1, f) + press(p, 2, f + 40) for f in range(1200, b, 720)), [])
write('long1', press('p1', 1, 200) + press('p1', 2, 260) + again('p1', 9000) + moves('p1', 330, 9000, 11))
write('long2', press('p1', 1, 200) + press('p2', 1, 230) + press('p1', 2, 260) + press('p2', 2, 280) + again('p1', 9000) + [(f + 90, 'p2', b, o) for f, p, b, o in again('p1', 9000)] + moves('p1', 330, 9000, 12) + moves('p2', 330, 9000, 13))
write('five', press('p1', 1, 200) + press('p2', 1, 230) + press('p1', 2, 260) + press('p2', 2, 280) + again('p1', 18000) + [(f + 90, 'p2', b, o) for f, p, b, o in again('p1', 18000)] + moves('p1', 330, 18000, 22) + moves('p2', 330, 18000, 23))
