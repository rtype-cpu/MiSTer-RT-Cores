// Checks every control: verilator --cc --exe --build --top-module controls rtl/controls.sv sim/tb_controls.cpp
#include "Vcontrols.h"
#include <cstdio>
#include <vector>
static Vcontrols *t; static long pic = 0; static int bad = 0;
static void clk(int tick) { t->tick = tick; t->clk = 0; t->eval(); t->clk = 1; t->eval(); }
static void frame() { for (int i = 0; i < 50; i++) clk(i == 40); pic++; }
static void need(bool ok, const char *n, long v) { if (!ok) bad++; printf("%s %s (%ld)\n", ok ? "ok  " : "BAD ", n, v); }
int main() {
	t = new Vcontrols; t->sw3 = 7; t->sw4 = 1; for (int i = 0; i < 5; i++) frame();
	need(t->in0 == 0xFF && t->in1 == 0xFF && t->in2 == 0xFF && t->wheel == 0x80 && t->pedal == 0, "rest", t->wheel);
	const char *n[] = {"right", "left", "down", "up", "shoot", "jump", "brake"}; int bit[] = {1, 0, 3, 2, 4, 5, 6};
	for (int p = 0; p < 2; p++) for (int b = 0; b < 7; b++) { (p ? t->joy_1 : t->joy_0) = 1 << b; clk(0); clk(0);
		need((p ? t->in2 : t->in1) == (0xFF ^ 1 << bit[b]) && (p ? t->in1 : t->in2) == 0xFF, n[b], p + 1); t->joy_0 = t->joy_1 = 0; }
	for (int i = 0; i < 40; i++) frame();
	const char *m[] = {"start 1", "start 2", "coin 1", "coin 2", "service"}; int ib[] = {3, 4, 0, 1, 2};
	for (int p = 0; p < 2; p++) for (int b = 0; b < 5; b++) for (int len : {6, 30, 120}) {
		int low = 0, edges = 0, old = 1; (p ? t->joy_1 : t->joy_0) = 1 << (7 + b);
		for (int i = 0; i < len + 20; i++) { if (i == len) t->joy_0 = t->joy_1 = 0; for (int k = 0; k < 50; k++) { clk(k == 49); int v = t->in0 >> ib[b] & 1; if (!v && old) edges++; old = v; } if (!old) low++; }
		char s[80]; sprintf(s, "%s by player %d for %d pictures: %d edge(s), pictures low", m[b], p + 1, len, edges); need(edges == 1 && (b < 2 ? low == len : low == 5 || low == 6), s, low); }
	auto run = [&](int k) { for (int i = 0; i < k; i++) frame(); };
	t->stick_l = 0x007F; run(3); need(t->wheel == 0xFF, "stick right: wheel high", t->wheel); t->stick_l = 0x0080; run(3); need(t->wheel == 0, "stick left: wheel low", t->wheel); t->stick_l = 0; run(2); need(t->wheel == 0x80, "stick let go", t->wheel);
	t->joy_0 = 1; run(10); need(t->wheel == 0x80 + 60, "pad right for 10 pictures", t->wheel); run(40); need(t->wheel == 0xFF, "pad right held", t->wheel); t->joy_0 = 0; run(15); need(t->wheel == 0x80, "pad let go", t->wheel);
	t->joy_0 = 2; run(50); need(t->wheel == 0, "pad left held", t->wheel); t->joy_0 = 0; run(15); need(t->wheel == 0x80, "pad let go", t->wheel);
	int tg = 0; auto spin = [&](int d) { tg ^= 256; t->spin = tg | (d & 255); frame(); };
	int sp[] = {2, 4, 8, 1}; for (int s = 0; s < 4; s++) { t->speed = s; spin(5); need(t->wheel == 0x80 + 5 * sp[s], "spinner +5", t->wheel); run(30); need(t->wheel == 0x80 + 5 * sp[s], "stays", t->wheel); spin(-5); need(t->wheel == 0x80, "spinner -5", t->wheel); }
	t->speed = 2; for (int i = 0; i < 40; i++) spin(30); need(t->wheel == 0xFF, "spinner end right", t->wheel); for (int i = 0; i < 40; i++) spin(-30); need(t->wheel == 0, "spinner end left", t->wheel);
	t->paddle = 0x20; run(2); need(t->wheel == 0x20, "wheel by paddle", t->wheel); run(20); need(t->wheel == 0x20, "stays", t->wheel); t->reverse = 1; run(1); need(t->wheel == 0xDF, "reversed", t->wheel); t->reverse = 0; t->paddle = 0x80; run(2); need(t->wheel == 0x80, "paddle middle", t->wheel);
	t->joy_0 = 1 << 12; run(10); need(t->pedal == 80, "gas for 10 pictures", t->pedal); run(40); need(t->pedal == 255, "gas held", t->pedal); t->joy_0 = 0; run(20); need(t->pedal == 0, "gas let go", t->pedal);
	t->joy_0 = 8; run(40); need(t->pedal == 255, "pad up is gas", t->pedal); t->joy_0 = 0; run(20);
	t->stick_l = 0x8000; run(2); need(t->pedal == 255, "stick up", t->pedal); t->stick_l = 0xC000; run(2); need(t->pedal == 129, "stick half up", t->pedal); t->stick_l = 0x7F00; run(2); need(t->pedal == 0, "stick down", t->pedal); t->stick_l = 0;
	t->stick_r = 0x8100; run(2); need(t->pedal == 255, "right stick up", t->pedal); t->stick_r = 0; run(2);
	t->joy_1 = 1 << 13; clk(0); need(t->pause, "pause", t->pause); t->joy_1 = 0;
	for (int v = 0; v < 8; v++) { t->sw3 = v; t->sw4 = v & 1; clk(0); need(t->in0 >> 5 == v && t->in1 >> 7 == (v & 1), "switch 3", v); }
	printf("%d wrong\n", bad); return bad != 0;
}
