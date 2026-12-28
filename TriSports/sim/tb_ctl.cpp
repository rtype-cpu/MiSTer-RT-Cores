// controls.sv alone: directions, amounts, coins. One line is 10 clocks here instead of 2560, one field 2625
#include "Vcontrols.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <algorithm>
Vcontrols *t; int X, Y, lim, bad; long n;
int lastx = -999, mingap = 1e9; long ln;
void clk() { t->line = n % 10 == 0; t->field = n % 2625 == 0; t->clk = 0; t->eval(); t->clk = 1; t->eval(); n++; if (n % 10 == 0) ln++;
	if (t->ball_x) { X += t->ball_l ? -1 : 1; mingap = std::min(mingap, (int)(ln - lastx)); lastx = ln; } if (t->ball_y) Y += t->ball_d ? -1 : 1; }
void run(int fields) { for (long i = 0; i < fields * 2625L; i++) clk(); }
void rst() { t->reset = 1; for (int i = 0; i < 10; i++) clk(); t->reset = 0; run(3); X = Y = 0; }
void mouse(int dx, int dy) { unsigned m = t->mouse; m ^= 1 << 24; m &= 1 << 24; m |= (dx & 255) << 8 | (dy & 255) << 16 | (dx < 0) << 4 | (dy < 0) << 5; t->mouse = m; }
void ck(const char *s, bool ok) { printf("%-60s X %5d Y %5d  %s\n", s, X, Y, ok ? "ok" : "WRONG"); bad += !ok; }
int main() {
	t = new Vcontrols; char b[99]; t->run = 1;
	const int f[4] = {4, 8, 2, 1};
	for (int s = 0; s < 4; s++) { t->ball_speed = s; rst(); for (int i = 0; i < 200; i++) { mouse(5, 3); run(1); } run(30); sprintf(b, "mouse +1000,+600, speed %d", s); ck(b, abs(X - 1000 / f[s]) <= 1 && abs(Y - 600 / f[s]) <= 1);
		rst(); for (int i = 0; i < 200; i++) { mouse(-5, -3); run(1); } run(30); sprintf(b, "mouse -1000,-600, speed %d", s); ck(b, abs(X + 1000 / f[s]) <= 1 && abs(Y + 600 / f[s]) <= 1); }
	t->ball_speed = 0; rst(); for (int i = 0; i < 300; i++) { mouse(120, -120); run(1); } run(3); ck("mouse 120 a field: 2 lines less than the limit", mingap >= 8 && X > 0 && Y < 0); printf("  %.1f steps a field at most, closest steps %d lines apart\n", X / 303., mingap);
	t->mouse = 0; for (int j = 0; j < 2; j++) for (int s = 0; s < 4; s++) { t->stick_speed = s; const char *nm[4] = {"right", "left", "down", "up"};
		for (int d = 0; d < 4; d++) { rst(); (j ? t->joy1 : t->joy0) = 1 << d; run(60); int x = X, y = Y; (j ? t->joy1 : t->joy0) = 0; run(5); sprintf(b, "pad %d %s, 1 s, speed %d", j + 1, nm[d], s); ck(b, d == 0 ? X > 0 && !Y : d == 1 ? X < 0 && !Y : d == 2 ? !X && Y < 0 : !X && Y > 0); }
		for (int d = 0; d < 4; d++) { rst(); int a = d == 0 ? 127 : d == 1 ? 0x80 : d == 2 ? 127 << 8 : 0x8000; (j ? t->ana1 : t->ana0) = a; run(60); (j ? t->ana1 : t->ana0) = 0; run(5); sprintf(b, "stick %d %s, 1 s, speed %d", j + 1, nm[d], s); ck(b, d == 0 ? X > 0 && !Y : d == 1 ? X < 0 && !Y : d == 2 ? !X && Y < 0 : !X && Y > 0); } }
	rst(); t->ana0 = 0x0a0a; run(200); ck("stick inside the dead zone", !X && !Y); t->ana0 = 0;
	const int bit[7] = {4, 5, 6, 7, 8, 9, 10}, in[7] = {12, 13, 0, 1, 6, 4, 5}; const char *bn[7] = {"Start-Set", "Select", "Coin 1", "Coin 2", "Service Coin", "Tilt", "Test Switch"};
	for (int j = 0; j < 2; j++) for (int i = 0; i < 7; i++) { rst(); (j ? t->joy1 : t->joy0) = 1 << bit[i]; run(1); bool ok = t->in0 == (0xffff & ~(1 << in[i])); (j ? t->joy1 : t->joy0) = 0; run(15); ok &= t->in0 == (i == 6 ? 0xffff & ~32 : 0xffff); sprintf(b, "%s on pad %d", bn[i], j + 1); ck(b, ok); }
	// coins: a short press, three quick ones, one held, one during a pause: number and shortest length of the pulses
	auto pulses = [&](auto f) { rst(); int c = 0; bool o = 1; long at = 0, mn = 1e9; auto g = [&](int l) { for (long i = 0; i < l * 10L; i++) { bool pz = !t->run; t->line = !pz && n % 10 == 0; t->field = 0; t->clk = 0; t->eval(); t->clk = 1; t->eval(); n++; bool q = t->in0 & 1; if (o && !q) { c++; at = n; } if (!o && q) mn = std::min(mn, (n - at) / 10); o = q; } }; f(g); g(20000); return std::pair<int,long>(c, mn); };
	auto pc = [&](const char *s, int want, std::pair<int,long> r) { sprintf(b, "%s: %d pulse(s), %ld lines", s, r.first, r.second); ck(b, r.first == want && r.second >= 1600); };
	pc("coin, 1 line", 1, pulses([&](auto g) { t->joy0 = 64; g(1); t->joy0 = 0; }));
	pc("coin, 3 times 300 lines", 3, pulses([&](auto g) { for (int i = 0; i < 3; i++) { t->joy0 = 64; g(300); t->joy0 = 0; g(300); } }));
	pc("coin, held 31250 lines", 1, pulses([&](auto g) { t->joy0 = 64; g(31250); t->joy0 = 0; }));
	pc("coin, in a pause", 1, pulses([&](auto g) { t->run = 0; g(500); t->joy0 = 64; g(2000); t->joy0 = 0; g(500); t->run = 1; }));
	rst(); t->run = 0; mouse(100, 100); run(5); t->joy0 = 1; run(20); t->joy0 = 0; t->run = 1; run(10); ck("ball moved in a pause: nothing", !X && !Y);
	rst(); t->mouse = 1; run(1); bool ok = t->in0 == 0xefff; t->mouse = 2; run(1); ok &= t->in0 == 0xdfff; t->mouse = 0; ck("mouse buttons", ok);
	t->test_menu = 1; run(1); ck("Service Mode in the menu", t->in0 == 0xffdf);
	printf(bad ? "%d WRONG\n" : "all right\n", bad); return bad != 0;
}
