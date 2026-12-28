// Presses every button and moves every kind of wheel and pedal of rtl/controls.sv.
//   verilator --cc --exe --build -Wno-fatal -Mdir obj_controls -o tbk --top-module controls ../rtl/controls.sv tb_controls.cpp && obj_controls/tbk
#include "Vcontrols.h"
#include "verilated.h"
#include <cstdio>
int bad = 0;
void check(const char *what, bool ok, int v) { printf("%-46s %s (%02X)\n", what, ok ? "ok" : "WRONG", v & 255); bad += !ok; }
int main()
{
	auto *t = new Vcontrols;
	auto clk = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	auto frames = [&](int n) { for (; n > 0; n--) { t->frame = 1; clk(); t->frame = 0; for (int i = 0; i < 5; i++) clk(); } };
	auto hold = [&](int bit, int n) { t->joy = 1 << bit; frames(n); };
	auto none = [&]() { t->joy = 0; frames(1); };
	t->joy = 0; t->stick_x = 0; t->stick_y = 0; t->spinner = 0; t->paddle = 0; t->clear_scores = 0; t->run = 1; t->reset = 1; frames(2); t->reset = 0; frames(2);
	check("nothing pressed", t->in6 == 0x3b && t->accel == 0 && !t->pause, t->in6);
	int w = t->wheel; hold(0, 10); check("right 10 pictures: wheel down 40", (int8_t)(t->wheel - w) == -40, t->wheel - w); none();
	w = t->wheel; hold(1, 10); check("left 10 pictures: wheel up 40", (int8_t)(t->wheel - w) == 40, t->wheel - w); none();
	hold(4, 13); check("Gas 13 pictures: pedal down", t->accel == 0xff, t->accel); t->joy = 0; frames(13); check("Gas let go: pedal up", t->accel == 0, t->accel);
	hold(5, 30); check("Shift held: high gear", t->in6 & 4, t->in6); none(); check("Shift let go: stays high", t->in6 & 4, t->in6);
	hold(5, 3); check("Shift again: low gear", !(t->in6 & 4), t->in6); none();
	hold(3, 3); check("up: high gear", t->in6 & 4, t->in6); none(); hold(2, 3); check("down: low gear", !(t->in6 & 4), t->in6); none();
	// Each press is one pulse of 3 pictures. Counted by looking once per picture, as the program does.
	auto pulses = [&](int bit, int n, int &len) { int c = 0; bool p = false; len = 0; for (; n > 0; n--) { frames(1); bool x = ((t->in6 ^ 0x3b) >> (13 - bit)) & 1; c += x && !p; len += x; p = x; } return c; };
	const char *slot[] = {"Coin: bit 7", "Coin B: bit 6", "Service: bit 5 to 0"}; const int want[] = {0xbb, 0x7b, 0x1b};
	for (int b = 6; b < 9; b++) {
		int n = 0, len = 0; hold(b, 2); check(slot[b - 6], t->in6 == want[b - 6], t->in6); t->joy = 0; frames(10); check("  let go", t->in6 == 0x3b, t->in6);
		t->joy = 1 << b; clk(); t->joy = 0; n = pulses(b, 20, len); check("  pressed for one clock: one pulse of 3 pictures", n == 1 && len == 3, n << 4 | len);
		t->joy = 1 << b; n = pulses(b, 150, len); t->joy = 0; n += pulses(b, 20, len); check("  held for 150 pictures: one pulse", n == 1 && len == 0, n);
		for (int i = 0; i < 4; i++) { t->joy = 1 << b; clk(); t->joy = 0; clk(); } n = pulses(b, 40, len); check("  4 quick presses: 4 pulses", n == 4 && len == 12, n << 4 | len);
		t->run = 0; t->joy = 1 << b; frames(5); t->joy = 0; frames(5); check("  in a pause: nothing yet", t->in6 == 0x3b, t->in6); t->run = 1; n = pulses(b, 20, len); check("  after the pause: one pulse", n == 1 && len == 3, n << 4 | len);
		t->joy = 1 << b; clk(); t->joy = 0; frames(2); t->run = 0; frames(50); check("  a pause inside the pulse: it stays", t->in6 == want[b - 6], t->in6); t->run = 1; n = pulses(b, 20, len); check("  and goes on for its third picture after it", n == 1 && len == 1, len);
		t->joy = 1 << b; clk(); t->reset = 1; clk(); t->reset = 0; n = pulses(b, 20, len); t->joy = 0; check("  a reset forgets it", n == 0, n); frames(2);
	}
	hold(9, 1); check("Pause", t->pause, t->pause); none();
	t->clear_scores = 1; clk(); t->clear_scores = 0; frames(1); check("Clear High Scores: bit 1 to 0", !(t->in6 & 2), t->in6); frames(32); check("  and back", t->in6 & 2, t->in6);
	w = t->wheel; t->stick_x = 127; frames(10); t->stick_x = 0; check("stick right: wheel down", (int8_t)(t->wheel - w) < -30, t->wheel - w);
	w = t->wheel; t->stick_x = -128; frames(10); t->stick_x = 0; check("stick left: wheel up", (int8_t)(t->wheel - w) > 30, t->wheel - w);
	w = t->wheel; t->stick_x = 10; frames(50); t->stick_x = 0; check("stick nearly in the middle: nothing", t->wheel == w, t->wheel - w);
	t->stick_y = -128; frames(2); check("right stick up: pedal down", t->accel == 0xff, t->accel); t->stick_y = -64; frames(2); check("right stick half up: half", t->accel > 100 && t->accel < 150, t->accel);
	t->stick_y = 127; frames(2); check("right stick down: nothing", t->accel == 0, t->accel); t->stick_y = 0;
	w = t->wheel; t->spinner = 0x105; clk(); clk(); clk(); check("spinner +5: wheel down 5", (int8_t)(t->wheel - w) == -5, t->wheel - w);
	w = t->wheel; t->spinner = 0x0fb; clk(); clk(); clk(); check("spinner -5: wheel up 5", (int8_t)(t->wheel - w) == 5, t->wheel - w);
	w = t->wheel; t->paddle = 20; clk(); clk(); clk(); check("paddle +20: wheel down 20", (int8_t)(t->wheel - w) == -20, t->wheel - w);
	t->run = 0; w = t->wheel; int a = t->accel; t->joy = 1 << 4 | 1; t->stick_x = 100; frames(30); t->spinner ^= 0x100 | 7; clk(); clk(); t->paddle = 90; clk(); clk(); check("in a pause: wheel and pedal stay", t->wheel == w && t->accel == a, t->wheel - w);
	t->joy = 0; t->stick_x = 0; clk(); t->run = 1; frames(3); check("  and after it", t->wheel == w && t->accel == a, t->wheel - w);
	t->run = 0; t->clear_scores = 1; clk(); t->clear_scores = 0; frames(100); t->run = 1; clk(); check("Clear High Scores in a pause: still there after it", !(t->in6 & 2), t->in6);
	printf("%d wrong\n", bad);
	return bad != 0;
}
