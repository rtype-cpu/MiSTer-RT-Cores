"""gen_events.py: random events for tb_real, one 'clock name value' per line. Fixed seeds, so the same files come out again."""
import random
CLK = 44_000_000
PIC = 720896
# 100 pauses in one play run: moment and length random, some shorter than a picture
r = random.Random(1227); L = []; t = 6 * CLK
for i in range(100):
    t += r.randint(CLK // 20, CLK); L.append((t, 'pause', 1))
    t += r.choice([r.randint(1, CLK // 50), r.randint(CLK // 50, CLK * 2 // 5), r.randint(CLK // 50, CLK * 2 // 5), r.randint(CLK * 2 // 5, CLK)])
    L.append((t, 'pause', 0))
open('pauses.txt', 'w').write(''.join('%d %s %d\n' % x for x in L))
print('pauses: requested', sum(L[i + 1][0] - L[i][0] for i in range(0, 200, 2)) / CLK, 's, last ends at', L[-1][0] / CLK)
# 1000 changes of H and V Position, from any value to any other, at random moments
r = random.Random(1228); L = []; t = CLK // 10; cur = {'hadj': 0, 'vadj': 0}
for i in range(1000):
    # waits: within one line, within a picture, up to 24 pictures
    t += r.choice([r.randint(1, 2816), r.randint(1, PIC), r.randint(PIC, 24 * PIC), r.randint(PIC, 24 * PIC)])
    k = r.choice(['hadj', 'vadj']); v = r.choice([x for x in range(-8, 8) if x != cur[k]]); cur[k] = v; L.append((t, k, v))
open('adj.txt', 'w').write(''.join('%d %s %d\n' % x for x in L))
print('position changes', len(L), 'H', sum(x[1] == 'hadj' for x in L), 'V', sum(x[1] == 'vadj' for x in L), 'last at', L[-1][0] / CLK, 's')
