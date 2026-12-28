// Test of controls.sv: stick, buttons and keyboard of both games, both panels, port 9000
// The expected keys are the numbers in the programs' own tables, not the table in controls.sv
#include "Vcontrols.h"
#include <cstdio>
static Vcontrols *t; static int bad = 0, n = 0; static bool tog = 0;
static void ms(int k) { for (int i = 0; i < k * 4; i++) { t->clk = 0; t->eval(); t->clk = 1; t->eval(); } }
static unsigned row(int r) { t->key_row = 0xff & ~(1 << r); ms(2); unsigned v = 0x1f & ~t->in_key; return v; }
static void want(const char *w, unsigned a, unsigned b) { n++; if (a != b) { bad++; if (bad < 30) printf("%s: %x, should be %x\n", w, a, b); } }
static void key(int code, bool down) { tog = !tog; t->ps2_key = tog << 10 | down << 9 | code; ms(1); }
// Part 2: value = (row + 1) << 5 | bits, as in its table; Koi Koi: number n is row (n-1)%4, bit (n-1)/4
static int code2(int k) { static const int c[14] = {0, 0x64, 0x44, 0x68, 0x30, 0x50, 0x70, 0x48, 0x28, 0x21, 0x41, 0x82, 0x81, 0x42}; return c[k]; }
static void only(const char *w, bool p2, int k, bool one, bool two) {      // k number of the key, 0 none
	int r = p2 ? (code2(k) >> 5) - 1 : (k + 3) % 4, b = !k ? 0 : p2 ? code2(k) & 31 : 1 << (k - 1) / 4;
	for (int i = 0; i < 4; i++) { want(w, row(i), one && i == r ? b : 0); want(w, row(i + 4), two && i == r ? b : 0); }
}
int main() {
	t = new Vcontrols; t->opposite = 0; t->key_row = 0xff; t->joy1 = t->joy2 = 0; t->ps2_key = 0; t->part2 = 1; ms(5);
	want("no marker", t->mark1, 0); want("no marker 2", t->mark2, 0);
	for (int g = 1; g >= 0; g--) {
		bool p2 = g; t->part2 = g; ms(5); want("rest", t->in_sys, p2 ? 0xbf : 0);
		only("rest", p2, 0, 0, 0);
		for (int i = 0; i < 9; i++) {
			if (!i && !g) { t->joy1 = 1; ms(3); t->joy1 = 0; ms(3); }   // the choice is where the other game left it
			int c = t->mark1 ? t->mark1 : 1;
			t->joy1 = 16; ms(3); only("card", p2, c, 1, !p2);
			t->joy1 = 16 + 1; ms(3); only("held", p2, c, 1, !p2); want("moved", t->mark1, c % 8 + 1); t->joy1 = 0; ms(3); only("let go", p2, 0, 0, 0);
			want("marker", t->mark1, c % 8 + 1);
		}
		int m = t->mark1; t->joy1 = 2; ms(20); t->joy1 = 0; ms(3); want("back", t->mark1, (m + 6) % 8 + 1); m = t->mark1;
		t->joy1 = 1; ms(340); want("one step", t->mark1, m % 8 + 1); ms(1000 - 340); t->joy1 = 0; ms(3); want("repeat", (t->mark1 - m + 16) % 8 != 1, 1); m = t->mark1;
		t->opposite = 1; t->joy1 = 1; ms(20); t->joy1 = 0; ms(3); want("turned", t->mark1, (m + 6) % 8 + 1); t->opposite = 0;
		ms(14900); want("still there", t->mark1 != 0, 1); ms(200); want("gone after 15 s", t->mark1, 0);
		// buttons 5 to 10, 11 and 13 starts, 16 side
		int b[9] = {5, 6, 7, 8, 9, 10, 11, 13, 16}, k2[9] = {11, 13, 12, 0, 0, 0, 9, 10, 0}, k1[9] = {13, 14, 15, 17, 19, 18, 11, 10, 9};
		for (int i = 0; i < 9; i++) {
			int k = p2 ? k2[i] : k1[i]; bool st = b[i] == 11 || b[i] == 13;
			t->joy1 = 1u << b[i]; ms(3); only("button", p2, k, 1, !p2 || st); t->joy1 = 0; ms(3); only("button up", p2, 0, 0, 0);
			t->joy2 = 1u << b[i]; ms(3); only("button of 2", p2, k, !p2 || st, 1); t->joy2 = 0; ms(3);
		}
		if (!p2) { t->joy1 = 8; ms(3); only("up", p2, 18, 1, 1); t->joy1 = 4; ms(3); only("down", p2, 19, 1, 1); t->joy1 = 8 + 1; ms(3); only("up and right", p2, 0, 0, 0); t->joy1 = 0; ms(3); }
		else { t->joy1 = 8; ms(3); only("up does nothing", p2, 0, 0, 0); t->joy1 = 0; ms(3); }
		if (p2) { t->joy2 = 16; ms(3); int c = 0; for (int i = 1; i <= 8; i++) if (row(3 + (code2(i) >> 5)) == (unsigned)(code2(i) & 31)) c = i; want("card of 2", c != 0, 1); only("card of 2", p2, c, 0, 1); t->joy2 = 0; ms(3);
			m = t->mark2; t->joy2 = 1; ms(20); t->joy2 = 0; ms(3); want("2 sits opposite", t->mark2, (m + 6) % 8 + 1); }
		int kc[8] = {0x1c,0x32,0x21,0x23,0x24,0x2b,0x34,0x33}; for (int i = 0; i < 8; i++) { key(kc[i], 1); only("letter", p2, i + 1, 1, 1); want("keyboard hides", t->mark1, 0); key(kc[i], 0); only("letter up", p2, 0, 0, 0); }
		int ka[9] = {0x1a, 0x12, 0x22, 0x4b, 0x31, 0x3a, 0x16, 0x1e, 0x35}; for (int i = 0; i < 9; i++) { key(ka[i], 1); only("key", p2, p2 ? k2[i] : k1[i], 1, 1); key(ka[i], 0); only("key up", p2, 0, 0, 0); }
		int sb[8] = {12, 14, 15, 17, 18, 19, 20, 21}, s1[8] = {0x40, 0x80, 0x10, 0x04, 0x20, 0x02, 0x08, 0};
		for (int p = 0; p < 2; p++) for (int i = 0; i < 8; i++) { (p ? t->joy2 : t->joy1) = 1u << sb[i]; ms(3); want("port 9000", t->in_sys, p2 ? (i ? 0xbf : 0xff) : s1[i]); want("pause", t->pause, i == 7); t->joy1 = t->joy2 = 0; ms(3); }
		int kk[4] = {0x2e, 0x36, 0x3d, 0x46}, kv[4] = {0x40, 0x80, 0x10, 0x08}; for (int i = 0; i < 4; i++) { key(kk[i], 1); want("coin keys", t->in_sys, p2 ? (i ? 0xbf : 0xff) : kv[i]); key(kk[i], 0); }
		key(0x4d, 1); want("p", t->pause, 1); key(0x4d, 0); want("p up", t->pause, 0);
	}
	printf("controls: %d checks, %d wrong\n", n, bad); return bad != 0;
}
