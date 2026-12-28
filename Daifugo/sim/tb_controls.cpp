// Test of controls.sv: stick, buttons and keyboard for both panels, coins
#include "Vcontrols.h"
#include <cstdio>
static Vcontrols *t; static int bad = 0, n = 0; static bool tog = 0; static int coins[2] = {0, 0}, len[2] = {0, 0}, maxlen = 0, minlen = 1e6; static bool pc[2];
static void ms(int k) { for (int i = 0; i < k * 4; i++) { t->clk = 0; t->eval(); t->clk = 1; t->eval(); for (int c = 0; c < 2; c++) { bool v = t->coin >> c & 1; if (v && !t->stop) len[c]++; if (v && !pc[c]) coins[c]++; if (!v && pc[c]) { if (len[c] > maxlen) maxlen = len[c]; if (len[c] < minlen) minlen = len[c]; len[c] = 0; } pc[c] = v; } } }
static void want(const char *w, unsigned a, unsigned b) { n++; if (a != b) { bad++; if (bad < 30) printf("%s: %x, should be %x\n", w, a, b); } }
static void key(int code, bool down) { tog = !tog; t->ps2_key = tog << 10 | down << 9 | code; ms(1); }
static unsigned K(int k) { return k ? 1u << (k - 1) : 0; }
static const int num[9] = {0, 1, 2, 3, 4, 7, 9, 10, 8};       // A to H, numbers of the board
static void up() { t->joy1 = t->joy2 = 0; ms(90); }
int main() {
	t = new Vcontrols; t->stop = 0; t->joy1 = t->joy2 = 0; t->ps2_key = 0; t->cards1 = t->cards2 = 0xff; ms(100);
	want("no marker", t->mark1 | t->mark2, 0); want("rest", t->keys1 | t->keys2, 0);
	for (int p = 0; p < 2; p++) {
		auto &joy = p ? t->joy2 : t->joy1; auto &mk = p ? t->mark2 : t->mark1; auto &k = p ? t->keys2 : t->keys1; auto &other = p ? t->keys1 : t->keys2; auto &cards = p ? t->cards2 : t->cards1;
		joy = 16; ms(5); want("first touch plays nothing", k, 0); want("but shows A", mk, 1); up();
		for (int i = 0; i < 8; i++) { int c = mk; joy = 16; ms(5); want("card", k, K(num[c])); want("not the other", other, 0); up(); want("up", k, 0); joy = p ? 2 : 1; ms(20); up(); want("next", mk, c % 8 + 1); }
		joy = p ? 1 : 2; ms(20); up(); want("back", mk, 8); joy = p ? 2 : 1; ms(20); up(); want("round", mk, 1);
		joy = p ? 2 : 1; ms(340); want("one step", mk, 2); ms(1000 - 340); want("repeat", mk > 5, 1); up();
		cards = 0x13; ms(5); want("falls to a letter that is there", mk == 5 || mk == 2 || mk == 1, 1); for (int i = 0; i < 6; i++) { int c = mk; joy = p ? 2 : 1; ms(20); up(); want("only letters in the picture", mk, c == 1 ? 2 : c == 2 ? 5 : 1); }
		cards = 0; ms(5); want("no cards no marker", mk, 0); joy = 16; ms(5); want("nothing to play", k, 0); up(); cards = 0xff;
		// held until the letters change: still the same key, then the next press takes the new card
		ms(5); int c = mk; joy = 16; ms(5); cards = 0x01; ms(5); want("held", k, K(num[c])); up(); joy = 16; ms(5); want("A is left", k, K(1)); up(); cards = 0xff;
		joy = 16; ms(3); joy = 0; ms(35); want("short touch is held", k != 0, 1); ms(80); want("and ends", k, 0);
		joy = 32; ms(5); want("yes", k, K(14)); up(); joy = 64; ms(5); want("no", k, K(15)); up();
		joy = 128; ms(5); want("start 1", t->keys1, K(12)); want("start 1, panel 2", t->keys2, 0); up(); joy = 256; ms(5); want("start 2", t->keys1, K(13)); up();
		joy = 2048; ms(5); want("pause", t->pause, 1); up(); want("pause up", t->pause, 0);
		joy = 3; ms(5); want("both sides", mk, mk); up(); joy = 12; ms(5); want("up and down", k, 0); up();
		joy = p ? 2 : 1; ms(5); up(); int m0 = mk; ms(59800); want("still there", mk, m0); ms(400); want("gone after 60 s", mk, 0);
	}
	int kc[8] = {0x1c, 0x32, 0x21, 0x23, 0x24, 0x2b, 0x34, 0x33};
	for (int i = 0; i < 8; i++) { key(kc[i], 1); ms(2); want("letter", t->keys1, K(num[i + 1])); want("letter, panel 2", t->keys2, 0); want("keyboard hides", t->mark1, 0); key(kc[i], 0); ms(90); want("letter up", t->keys1, 0); }
	int ko[4] = {0x3a, 0x31, 0x16, 0x1e}, kv[4] = {14, 15, 12, 13}; for (int i = 0; i < 4; i++) { key(ko[i], 1); ms(2); want("key", t->keys1, K(kv[i])); key(ko[i], 0); ms(90); want("key up", t->keys1, 0); }
	key(0x4d, 1); want("p", t->pause, 1); key(0x4d, 0); ms(2); want("p up", t->pause, 0);
	for (int s = 0; s < 2; s++) for (int src = 0; src < 3; src++) {
		int hold[6] = {20, 100, 500, 2000, 50, 17}; for (int i = 0; i < 6; i++) { int c0 = coins[s], o0 = coins[!s]; auto set = [&](bool v) { if (src == 2) key(s ? 0x36 : 0x2e, v); else (src ? t->joy2 : t->joy1) = v ? 512 << s : 0; }; set(1); ms(hold[i]); set(0); ms(300); want("one coin", coins[s] - c0, 1); want("other slot", coins[!s] - o0, 0); }
	}
	int c0 = coins[0]; for (int i = 0; i < 5; i++) { t->joy1 = 512; ms(40); t->joy1 = 0; ms(40); } ms(1500); want("five fast coins", coins[0] - c0, 5);
	c0 = coins[0]; t->joy1 = 512; for (int i = 0; i < 4; i++) { ms(2); t->joy1 = 0; ms(3); t->joy1 = 512; } ms(100); t->joy1 = 0; ms(3); t->joy1 = 512; ms(4); t->joy1 = 0; ms(400); want("a bouncing button", coins[0] - c0, 1);
	c0 = coins[0]; t->stop = 1; t->joy1 = 512; ms(100); t->joy1 = 0; ms(1000); want("waits in a pause", coins[0] - c0, 0); t->stop = 0; ms(400); want("and comes after it", coins[0] - c0, 1);
	// 100 random pauses while coins of random length are put in: none lost, none added
	{ int a0 = coins[0], b0 = coins[1], na = 0, nb = 0, np = 0; long tp = 500, tc = 0, td = 300; bool c = 0, d = 0; srand(7); minlen = 1e6; maxlen = 0;
	for (long i = 0; np < 100 || c || d; i++) {
		if (i >= tp) { t->stop = !t->stop; np += t->stop; tp = i + 10 + rand() % (t->stop ? 600 : 1500); }
		if (i >= tc) { if (c || np < 100) { c = !c; na += c; } tc = i + (c ? 20 + rand() % 2000 : 250 + rand() % 1500); }
		if (i >= td) { if (d || np < 100) { d = !d; nb += d; } td = i + (d ? 20 + rand() % 2000 : 250 + rand() % 1500); }
		t->joy1 = (c ? 512 : 0) | (d ? 1024 : 0); ms(1); }
	t->stop = 0; ms(6000); want("coins 1 with pauses", coins[0] - a0, na); want("coins 2 with pauses", coins[1] - b0, nb); printf("100 pauses, %d and %d coins\n", na, nb); }
	want("pulse at least 95 ms", minlen >= 95 * 4, 1); want("at most 105 ms", maxlen <= 105 * 4, 1);
	printf("controls: %d checks, %d wrong\n", n, bad); return bad != 0;
}
