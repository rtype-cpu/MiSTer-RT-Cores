// Tests rtl/controls.sv: buttons, both sticks, spring, speeds, teaching. "tb_controls trace" writes
// the counts of the stick after power-on, with the stick pushed right and up later, as a script for tb.
#include "Vcontrols.h"
#include <cstdio>
#include <cstring>
static Vcontrols *t; static int bad = 0, n = 0;
static void tick() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); }
static void frames(int k) { while (k--) { t->frame = 1; tick(); tick(); t->frame = 0; tick(); tick(); } }
static void is(const char *what, int a, int b) { n++; if (a != b) { bad++; printf("FAIL %s: %d, not %d\n", what, a, b); } }
static void reset() { t->reset = 1; tick(); tick(); t->reset = 0; tick(); }
int main(int c, char **v) {
	t = new Vcontrols; t->eval();
	if (c > 1 && !strcmp(v[1], "trace")) {
		reset(); int ox = -1, oy = -1;
		for (int f = 0; f < 1300; f++) {
			t->joy = (f > 700 && f < 760 ? 1 : 0) | (f > 860 && f < 920 ? 2 : 0) | (f > 1000 && f < 1060 ? 8 : 0) | (f > 1160 && f < 1220 ? 4 : 0); frames(1);
			if (t->pot_x != ox) printf("%d px %d\n", f, ox = t->pot_x); if (t->pot_y != oy) printf("%d py %d\n", f, oy = t->pot_y);
			if (f == 440) puts("440 in0 0x77"); if (f == 450) puts("450 in0 0x7f"); if (f == 480) puts("480 in0 0x3f"); if (f == 490) puts("490 in0 0x7f");
		}
		return 0;
	}
	const int bit[8][2] = {{4,1},{5,5},{6,6},{10,0},{0,-1},{1,-1},{2,-1},{3,-1}};
	reset();
	for (auto &b : bit) { t->joy = 1 << b[0]; t->eval(); is("button", t->in0, b[1] < 0 ? 0xff : 0xff & ~(1 << b[1])); }
	t->joy = 1 << 9; t->eval(); is("pause", t->pause, 1); is("pause is no switch", t->in0, 0xff); t->joy = 0;
	t->test = 1; t->eval(); is("test", t->in0, 0xfb); t->test = 0; tick(); tick();
	// coins: each press is closed for 4 pictures, whatever its length; presses in between wait, pauses hold everything
	for (int j = 7; j < 9; j++) for (int len : {1, 6, 30, 120}) {
		frames(10); int closed = 0, edges = 0, old = 1, b = j - 4;
		for (int f = 0; f < 160; f++) { t->joy = f < len ? 1 << j : 0; frames(1); int s = t->in0 >> b & 1; closed += !s; edges += old && !s; old = s; is("only this switch", t->in0 | 1 << b, 0xff); }
		is("one coin", edges, 1); is("closed for", closed, 4);
	}
	{ int edges = 0, old = 1; for (int f = 0; f < 80; f++) { t->joy = f < 20 && !(f & 3) ? 1 << 7 : 0; frames(1); int s = t->in0 >> 3 & 1; edges += old && !s; old = s; } is("five fast presses", edges, 5); }
	t->joy = 1 << 7; frames(2); t->paused = 1; frames(50); is("held in the pause", t->in0, 0xf7); t->joy = 0; frames(1); t->joy = 1 << 8; frames(5); t->joy = 0; t->paused = 0; frames(1); is("goes on", t->in0, 0xf7); frames(3); is("ends", t->in0, 0xff); frames(9); is("no coin from the pause", t->in0, 0xff);
	// teaching: middle, low end, high end, middle; off; again after the self test; real controls win
	reset(); frames(20); is("teach start", t->pot_x, 81); frames(100); is("teach low x", t->pot_x, 34); is("teach low y", t->pot_y, 34);
	frames(200); is("teach high x", t->pot_x, 128); is("teach high y", t->pot_y, 128); frames(100); is("teach end", t->pot_x, 81); is("teach end y", t->pot_y, 81);
	t->test = 1; tick(); tick(); t->test = 0; tick(); tick(); frames(100); is("teach after self test", t->pot_x, 34);
	t->stick_x = 0x80; frames(2); is("stick wins", t->pot_x, 128); t->stick_x = 0;
	t->teach_off = 1; tick(); frames(2); is("teach off", t->pot_x, 81);
	// analog: ends and middle
	t->stick_x = 127; t->stick_y = 127; frames(1); is("right", t->pot_x, 34); is("down", t->pot_y, 128);
	t->stick_x = 0x80; t->stick_y = 0x80; frames(1); is("left", t->pot_x, 128); is("up", t->pot_y, 34);
	t->stick_x = 8; t->stick_y = 0xf8; frames(1); is("dead zone x", t->pot_x, 81); is("dead zone y", t->pot_y, 81); t->stick_x = t->stick_y = 0;
	// digital: both directions of both axes, the time to the end, the spring
	const int pics[3] = {16, 32, 8};
	for (int s = 0; s < 3; s++) for (int d = 0; d < 4; d++) {
		t->speed = s; frames(40); t->joy = 1 << d; int k = 0, want = (d == 0 || d == 3) ? 34 : 128;
		while ((d < 2 ? t->pot_x : t->pot_y) != want && k < 99) { frames(1); k++; }
		is("pictures to the end", k <= pics[s] + 2 && k >= pics[s] - 1, 1); is("other axis", d < 2 ? t->pot_y : t->pot_x, 81);
		t->joy = 0; frames(10); is("spring", d < 2 ? t->pot_x : t->pot_y, 81);
	}
	printf("%d checks, %d failed\n", n, bad); return bad != 0;
}
