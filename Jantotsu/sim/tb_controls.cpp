// Test of controls.sv: stick, buttons, keyboard, both panels
#include "Vcontrols.h"
#include <cstdio>
static Vcontrols *t; static int bad = 0, n = 0; static bool tog = 0;
static void ms(int k) { for (int i = 0; i < k * 4; i++) { t->clk = 0; t->eval(); t->clk = 1; t->eval(); } }
static unsigned row(int r) { t->key_row = 0xff & ~(1 << r); ms(2); unsigned v = 0x3f & ~t->in_key; return v; }
static void want(const char *w, unsigned a, unsigned b) { n++; if (a != b) { bad++; printf("%s: %x, should be %x\n", w, a, b); } }
static void key(int code, bool down) { tog = !tog; t->ps2_key = tog << 10 | down << 9 | code; ms(1); }
int main() {
	t = new Vcontrols; t->playing = 1; t->turn = 0; t->key_row = 0xff; t->joy1 = t->joy2 = 0; ms(5);
	want("no marker", t->mark1, 15);
	const char *l = "ABCDEFGHIJKLMN"; int r[14] = {3,3,3,3,3,3,2,2,2,2,2,2,1,1}, b[14] = {0,1,2,3,4,5,0,1,2,3,4,5,0,1};
	for (int i = 0; i < 14; i++) {
		for (int k = 0; k <= i; k++) { t->joy1 = 1; ms(60); t->joy1 = 0; ms(20); want("choice", t->mark1, k); }
		t->joy1 = 16; ms(30); for (int k = 0; k < 8; k++) want(l + i, row(k), k == r[i] ? 1u << b[i] : 0u);
		t->joy1 = 16 + 1; ms(30); want("held", row(r[i]), 1u << b[i]); want("moved", t->mark1, (i + 1) % 14); t->joy1 = 0; ms(30); want("up", row(r[i]), 0); want("back at N", t->mark1, 13);
	}
	t->joy1 = 2; ms(1000); want("repeat", t->mark1 == 6 || t->mark1 == 7, 1); t->joy1 = 0; ms(20);
	unsigned jb[] = {5,6,7,8,9,10,12,14,15,16,3,2}, jr[] = {1,1,1,1,0,0,0,0,0,0,0,0}, jv[] = {4,16,8,32,1,16,32,2,4,8,4,8};
	for (int i = 0; i < 12; i++) { t->joy1 = 1u << jb[i]; ms(20); for (int k = 0; k < 8; k++) want("button", row(k), k == (int)jr[i] ? jv[i] : 0); t->joy1 = 0; ms(20); }
	for (int i = 0; i < 12; i++) if (jb[i] != 10 && jb[i] != 12) { t->joy2 = 1u << jb[i]; ms(20); for (int k = 0; k < 8; k++) want("button of 2", row(k), k == (int)jr[i] + 4 ? jv[i] : 0); t->joy2 = 0; ms(20); }
	t->joy2 = 1u << 12; ms(20); want("start 2 from pad 2", row(0), 32); t->joy2 = 0; ms(20);
	t->joy1 = 1 << 3 | 1; ms(20); want("up while moving", row(0), 0); t->joy1 = 0; ms(20);
	t->joy2 = 2; ms(50); t->joy2 = 0; ms(20); want("player 2 left", t->mark2, 0); t->joy2 = 1; ms(50); t->joy2 = 0; ms(20); want("player 2 right", t->mark2, 13);
	t->turn = 1; t->joy1 = 1; int m = t->mark1; ms(50); t->joy1 = 0; ms(20); want("turned", t->mark1, (m + 13) % 14); t->turn = 0;
	for (int i = 0; i < 4; i++) { unsigned jc[] = {11, 13}; t->joy1 = i & 1 ? 0 : 1u << jc[i >> 1]; t->joy2 = i & 1 ? 1u << jc[i >> 1] : 0; ms(20); want("coin", t->in_coin, i < 2 ? 2 : 1); } t->joy1 = t->joy2 = 0; ms(20); want("no coin", t->in_coin, 3);
	int kc[] = {0x1c,0x32,0x21,0x23,0x24,0x2b,0x34,0x33,0x43,0x3b,0x42,0x4b,0x3a,0x31,0x1a,0x1b,0x35,0x44,0x16,0x1e,0x11,0x14,0x29,0x12}, kr[] = {3,3,3,3,3,3,2,2,2,2,2,2,1,1,0,0,0,0,0,0,1,1,1,1}, kv[] = {0,1,2,3,4,5,0,1,2,3,4,5,0,1,0,1,2,3,4,5,2,3,4,5};
	for (int i = 0; i < 24; i++) { key(kc[i], 1); for (int k = 0; k < 8; k++) want("key", row(k), k == kr[i] ? 1u << kv[i] : 0); if (i < 14) want("keyboard hides", t->mark1, 15); key(kc[i], 0); want("key up", row(kr[i]), 0); }
	key(0x2e, 1); want("5", t->in_coin, 2); key(0x2e, 0); key(0x36, 1); want("6", t->in_coin, 1); key(0x36, 0); key(0x4d, 1); want("p", t->pause, 1); key(0x4d, 0); want("p up", t->pause, 0);
	t->joy1 = 1; ms(20); t->playing = 0; ms(5); want("demo", t->mark1, 15);
	printf("controls: %d checks, %d wrong\n", n, bad); return bad != 0;
}
