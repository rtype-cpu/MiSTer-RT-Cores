"""switch_list.py <core folder> <mame folder> <set> [prefix core] [prefix mame]: list of the eight switch runs, and in the RAM of both
at the last picture what the program made of the switches: 00B2 = B4 1-7, 00E6 = B4 8, 00DF = B3 (bit 4 = switch 1), 00B1 = credits."""
import sys
C, M, S = sys.argv[1:4]; pc, pm = (sys.argv[4:6] + ["c", "m"])[:2] if len(sys.argv) > 5 else ("c", "m")
R = [(460, 32, 0), (1160, 21, 6), (1160, 234, 17), (1160, 223, 23), (460, 36, 8), (460, 25, 14), (460, 238, 25), (460, 211, 31)]
bad = 0
for i, (n, b4, b3) in enumerate(R):
    a = lambda k: b4 >> k - 1 & 1; b = lambda k: b3 >> k - 1 & 1; o = lambda *s: ", ".join("on" if x else "off" for x in s)
    print(f"{S} run {i}: {n} pictures, B4 = {b4} ({b4:02X}), B3 = {b3} ({b3:02X})")
    for sw, v, what, t in (("B4 1,2", o(a(1), a(2)), "Coinage", ("Free Play", "1 coin 2 plays", "1 coin 1 play", "2 coins 1 play")[b4 & 3]),
        ("B4 3,4", o(a(3), a(4)), "Coin 2 value", (1, 4, 5, 6)[b4 >> 2 & 3]), ("B4 5", o(a(5)), "Coin 1 value", 1 + a(5)),
        ("B4 6,7", o(a(6), a(7)), "Bonus coins", ("none", "2 coins give 1 extra", "4 coins give 1 extra", "5 coins give 1 extra")[b4 >> 5 & 3]),
        ("B4 8, B3 3", o(a(8), b(3)), "Language", ("English", "German", "French", "Spanish")[a(8) | b(3) << 1]),
        ("B3 2,1", o(b(2), b(1)), "Bonus life", {(0, 0): "none", (0, 1): "30000 and 100000", (1, 0): "60000 and 100000", (1, 1): "90000 and 100000"}[b(1), b(2)]),
        ("B3 5,4", o(b(5), b(4)), "Lives", {(0, 0): 2, (0, 1): 4, (1, 0): 3, (1, 1): 5}[b(5), b(4)])): print(f"  {sw:11} {v:9} {what:13} {t}")
    s = []
    for f in (f"{C}/{pc}{i}.ram", f"{M}/{pm}{i}.ram"):
        d = open(f, "rb").read(); p = [d[k:k + 1024] for k in range(0, len(d) // 1024 * 1024, 1024)]; q = p[-1]; cr = [x[0xB1] for x in p[60:]]
        s.append((len(p), q[0xB2], q[0xE6], q[0xDF], q[0xB1], max(cr)))
    want = (b4 & 127, b4 & 128, sum(b(k) << 5 - k for k in range(1, 6)))
    for w, x in zip(("core", "MAME"), s): ok = x[1:4] == want; bad += not ok; print(f"  {w} read: 00B2 = {x[1]:02X}, 00E6 = {x[2]:02X}, 00DF = {x[3]:02X} {'as set' if ok else 'NOT AS SET'}; credits at the end {x[4]}, most {x[5]}")
    bad += s[0][1:] != s[1][1:]; print("  the same in both" if s[0][1:] == s[1][1:] else "  DIFFERENT")
print(bad, "wrong"); sys.exit(bad > 0)
