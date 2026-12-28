// Checks switches and spinner counter of rtl/controls.sv.
#include "Vcontrols.h"
#include <cstdio>
static Vcontrols *t; static int bad = 0, n = 0;
static void clk(int k = 1) { while (k--) { t->clk = 0; t->eval(); t->clk = 1; t->eval(); } }
static void frames(int k) { while (k--) { t->frame = 1; clk(); t->frame = 0; clk(20); } }
static void check(const char *what, int got, int want) { n++; if (got != want) { bad++; printf("FAIL %s: got %02x, want %02x\n", what, got, want); } }
static int moved(int from) { return (signed char)(t->dial - from); }
int main()
{
	t = new Vcontrols; t->paddle_0 = t->paddle_1 = 0; t->has_dial = 1; clk(20); int d = t->dial;
	check("idle", t->in0, 0xff); frames(5); check("rest", moved(d), 0);
	t->joy = 1; frames(4); check("right counts down", moved(d), -12); t->joy = 2; frames(4); check("and back", moved(d), 0); t->joy = 3; frames(4); check("both", moved(d), 0); t->joy = 0;
	t->spinner_0 = 0x100 | 10; clk(10); check("spinner right", moved(d), -10); t->spinner_0 = (-10 & 255); clk(10); check("spinner left", moved(d), 0);
	t->spinner_1 = 0x100 | 3; clk(10); check("second spinner", moved(d), -3); d = t->dial;
	t->mouse = 1 << 24 | 6 << 8; clk(10); check("mouse right", moved(d), -6); t->mouse = 1 << 4 | (-6 & 255) << 8; clk(10); check("mouse left", moved(d), 0);
	t->stick_0 = 100; clk(10); check("stick right", moved(d), -100); t->stick_0 = 0; clk(10); check("stick back", moved(d), 0); t->stick_1 = 0x80; clk(10); check("second stick left", (unsigned char)(t->dial - d), 128); t->stick_1 = 0; clk(10);
	t->paddle_0 = 128; clk(10); check("paddle appears", moved(d), 0); t->paddle_0 = 148; clk(10); check("paddle moves", moved(d), -20); d = t->dial;
	t->reverse = 1; t->spinner_0 = 0x100 | 5; clk(10); check("reversed", moved(d), 5); t->reverse = 0; d = t->dial; t->speed = 2; t->spinner_0 = 5; clk(10); check("faster", moved(d), -10); t->speed = 0; d = t->dial;
	t->freeze = 1; t->joy = 1; frames(5); t->spinner_0 = 0x100 | 9; clk(10); check("paused", moved(d), 0); t->freeze = 0; t->joy = 0;
	t->joy = 0x10; clk(2); check("button 1", t->in0, 0xfe); t->swap_buttons = 1; clk(2); check("button 1, Free Kick", t->in0, 0xfd); t->swap_buttons = 0;
	t->joy = 0x140; clk(3); check("coin and start", t->in0, 0x3f); check("not on the second port", t->in1, 0xff); t->joy = 0; frames(15); t->joy = 0x280; clk(3); check("coin 2 and start 2", t->in1, 0x3f);
	t->joy = 0; frames(15); t->joy = 0x100; clk(3); int k = 0; for (int i = 0; i < 100; i++) { k += !(t->in0 & 0x80); frames(1); } check("long coin is one pulse", k, 6);
	t->joy = 0; frames(2); check("no coin on release", t->in0 & 0x80, 0x80); t->joy = 0x100; clk(1); t->joy = 0; clk(2); t->joy = 0x100; clk(1); t->joy = 0; clk(3);
	int p = 0, o = 0x80; for (int i = 0; i < 40; i++) { p += o && !(t->in0 & 0x80); o = t->in0 & 0x80; frames(1); } check("two quick coins", p, 2);
	t->joy = 0x100; clk(3); t->freeze = 1; frames(50); check("coin waits in a pause", t->in0 & 0x80, 0); t->freeze = 0; frames(6); check("and ends after it", t->in0 & 0x80, 0x80); t->joy = 0; frames(15);
	t->joy = 8; clk(2); check("no stick", t->in0, 0xff); t->has_stick = 1; clk(2); check("up", t->in0, 0xdf); t->joy = 1; clk(2); check("right", t->in0, 0xfb);
	t->joy = 0; t->mouse = t->mouse | 1; clk(2); check("mouse button", t->in0, 0xfe);
	printf("controls: %d of %d right\n", n - bad, n); return bad != 0;
}
