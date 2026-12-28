// Test of controls.sv: stick, buttons, keyboard, both panels, short taps
#include "Vcontrols.h"
#include <cstdio>
static Vcontrols *t; static int bad = 0, n = 0; static bool tog = 0;
static void ms(int k) { for (int i = 0; i < k * 4; i++) { t->clk = 0; t->eval(); t->clk = 1; t->eval(); } }
static void want(const char *w, unsigned a, unsigned b) { n++; if (a != b) { bad++; printf("%s: %x, should be %x\n", w, a, b); } }
static void key(int code, bool down) { tog = !tog; t->ps2_key = tog << 10 | down << 9 | code; ms(1); }
int main() {
	t = new Vcontrols; t->playing = 1; t->turn = 0; t->joy1 = t->joy2 = 0; ms(5);
	want("no marker", t->mark1, 15);
	const char *l = "ABCDEFGHIJKLMN";
	for (int p = 0; p < 2; p++) for (int i = 0; i < 14; i++) {
		auto &j = p ? t->joy2 : t->joy1; auto mark = [&] { return p ? t->mark2 : t->mark1; }; auto pan = [&] { return p ? t->panel2 : t->panel1; }; auto other = [&] { return p ? t->panel1 : t->panel2; };
		int R = p ? 2 : 1;       // the letters of player 2 run to the left
		for (int k = 0; k <= i; k++) { j = R; ms(60); j = 0; ms(20); want("choice", mark(), k); }
		j = 16; ms(30); want(l + i, pan(), 1u << i); want("other panel", other(), 0);
		j = 16 + R; ms(30); want("held", pan(), 1u << i); want("moved", mark(), (i + 1) % 14); j = 0; ms(200); want("short tap is held", pan(), 1u << i); want("back at N", mark(), 13); ms(100); want("up", pan(), 0);
	}
	t->joy1 = 2; ms(1000); want("repeat", t->mark1 == 6 || t->mark1 == 7, 1); t->joy1 = 0; ms(20);
	unsigned jb[] = {5, 6, 7, 8, 9, 13, 14, 10, 12}, pb[] = {14, 15, 16, 17, 18, 19, 20, 21, 22};
	for (int p = 0; p < 2; p++) for (int i = 0; i < 9; i++) {
		auto &j = p ? t->joy2 : t->joy1; j = 1u << jb[i]; ms(20); want("button", t->panel1, p == 0 || i > 6 ? 1u << pb[i] : 0); want("button of 2", t->panel2, p == 1 && i < 7 ? 1u << pb[i] : 0); j = 0; ms(310); want("button up", t->panel1 | t->panel2, 0); }
	t->joy1 = 1 << 5; ms(20); t->joy1 = 0; ms(20); t->joy1 = 1 << 6; ms(20); want("next button ends the first", t->panel1, 1 << 15); t->joy1 = 0; ms(310);
	t->joy1 = 1 << 5; ms(900); want("long press", t->panel1, 1 << 14); t->joy1 = 0; ms(2); want("long press ends at once", t->panel1, 0);
	t->joy1 = 1 << 3 | 1 << 2; ms(20); want("up and down do nothing", t->panel1, 0); t->joy1 = 0; ms(20);
	t->turn = 1; t->joy1 = 1; int m = t->mark1; ms(50); t->joy1 = 0; ms(20); want("turned", t->mark1, (m + 13) % 14); t->turn = 0;
	for (int p = 0; p < 2; p++) { auto &j = p ? t->joy2 : t->joy1; j = 1 << 11; ms(5); want("coin", t->coin, 1); j = 0; ms(2); want("coin up at once", t->coin, 0); j = 1 << 15; ms(5); want("pause", t->pause, 1); j = 0; ms(2); }
	int kc[] = {0x1c,0x32,0x21,0x23,0x24,0x2b,0x34,0x33,0x43,0x3b,0x42,0x4b,0x3a,0x31,0x11,0x29,0x14,0x12,0x1a,0x44,0x46,0x16,0x1e};
	for (int i = 0; i < 23; i++) { key(kc[i], 1); ms(2); want("key", t->panel1, 1u << i); want("not player 2", t->panel2, 0); if (i < 14) want("keyboard hides the marker", t->mark1, 15); key(kc[i], 0); ms(310); want("key up", t->panel1, 0); }
	key(0x2e, 1); want("5", t->coin, 1); key(0x2e, 0); want("5 up", t->coin, 0); key(0x4d, 1); want("p", t->pause, 1); key(0x4d, 0); want("p up", t->pause, 0);
	t->joy1 = 1; ms(20); t->playing = 0; ms(5); want("demo", t->mark1, 15);
	printf("controls: %d checks, %d wrong\n", n, bad); return bad != 0;
}
