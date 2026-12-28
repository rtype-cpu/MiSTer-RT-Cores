// Checks controls.sv with a clock of 1 MHz (MS = 1000): coins of any length, every button, Cabinet
#include "Vcontrols.h"
#include <cstdio>
int bad = 0; Vcontrols *t; long now = 0;
void run(long n) { while (n--) { t->clk = 0; t->eval(); t->clk = 1; t->eval(); now++; } }
void is(const char *w, long a, long b) { bool ok = a == b; printf("%s %s: %lx", ok ? "ok " : "BAD", w, a); if (!ok) { printf(", expected %lx", b); bad++; } puts(""); }
int main()
{
	t = new Vcontrols; t->upright = 1; run(10);
	for (int slot = 0; slot < 2; slot++) for (int dev = 0; dev < 3; dev++) for (int ms : {20, 30, 100, 500, 2000}) {
		auto set = [&](bool v) { unsigned m = v ? 0x100 << slot : 0; if (dev == 0) t->joy1 = m; if (dev == 1) t->joy2 = m; if (dev == 2) { t->ps2_key = (~t->ps2_key & 0x400) | v << 9 | (slot ? 0x36 : 0x2E); } };
		int pulses = 0, other = 0; long low = 0; unsigned b = slot ? 4 : 8; bool p = true; set(1);
		for (long i = 0; i < (ms + 400) * 1000L; i++) { if (i == ms * 1000L) set(0); run(1); bool c = t->in_c & b; if (p && !c) pulses++; if (!c) low++; if ((t->in_c | b) != 255) other++; p = c; }
		printf("%s coin %d, %s held %d ms: %d pulse of %.1f ms\n", pulses == 1 && low > 98000 && low < 101000 && !other ? "ok " : (bad++, "BAD"), slot + 1, dev == 0 ? "pad 1" : dev == 1 ? "pad 2" : "keyboard", ms, pulses, low / 1000.);
	}
	t->joy1 = 0x100; run(50000); t->stop = 1; run(500000); is("a coin waits while the game is paused", t->in_c, 0xF7); t->stop = 0; run(60000); is("and ends after it", t->in_c, 0xFF); t->joy1 = 0; run(200000);
	struct { const char *n; unsigned key; unsigned a, b; } K[] = {{"right", 0x174, 1, 1}, {"left", 0x16B, 2, 2}, {"down", 0x172, 8, 16}, {"up", 0x175, 4, 32}, {"button 1", 0x14, 16, 4}, {"button 2", 0x11, 32, 8}};
	unsigned k2[] = {0x34, 0x23, 0x2B, 0x2D, 0x1C, 0x1B};
	auto key = [&](unsigned k, bool v) { t->ps2_key = (~t->ps2_key & 0x400) | v << 9 | k; run(4); };
	for (int up = 1; up >= 0; up--) { t->upright = up; for (int i = 0; i < 6; i++) {
		char s[80]; auto L = [&](const char *w) { snprintf(s, 80, "%s, %s, %s", up ? "upright" : "cocktail", w, K[i].n); return s; };
		unsigned one = (0xFF & ~K[i].a) << 8 | 0xFF, two = up ? one : 0xFF00 | (0xFF & ~K[i].b);
		t->joy1 = 1 << i; run(4); is(L("pad 1"), t->in_a << 8 | t->in_b, one); t->joy1 = 0;
		t->joy2 = 1 << i; run(4); is(L("pad 2"), t->in_a << 8 | t->in_b, two); t->joy2 = 0;
		key(K[i].key, 1); is(L("keys 1"), t->in_a << 8 | t->in_b, one); key(K[i].key, 0);
		key(k2[i], 1); is(L("keys 2"), t->in_a << 8 | t->in_b, two); key(k2[i], 0); is(L("all let go"), t->in_a << 8 | t->in_b, 0xFFFF);
	} }
	t->joy2 = 0x40; run(4); is("start 1, pad 2", t->in_c, 0xFD); t->joy2 = 0x80; run(4); is("start 2, pad 2", t->in_c, 0xFE); t->joy2 = 0;
	key(0x16, 1); is("start 1, key", t->in_c, 0xFD); key(0x16, 0); key(0x1E, 1); is("start 2, key", t->in_c, 0xFE); key(0x1E, 0);
	key(0x4D, 1); is("pause, key", t->pause, 1); key(0x4D, 0); t->joy1 = 0x400; run(4); is("pause, pad", t->pause, 1); t->joy1 = 0; run(4); is("no pause", t->pause, 0);
	printf("%d wrong\n", bad); return bad != 0;
}
