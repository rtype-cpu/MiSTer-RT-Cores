// the controls alone: steps of the wheel (+ right, - left) and shortest time between two of them, pedal and gear for each input
#include "Vcontrols.h"
#include "verilated.h"
#include <cstdio>
Vcontrols *t; long now = 0; int steps = 0; long last = 0, mind = 1 << 30; int code = 3, bad = 0; bool pn = false;
void frame(int n = 1) { for (long i = 0; i < n * 7864L; i++) { t->tick = i % 7864 == 0; t->clk = 1; t->eval(); t->clk = 0; t->eval(); now++;
	if (t->steer_nmi && !pn) { int r = ((code >> 1) | (code << 3)) & 15, l = ((code << 1) | (code >> 3)) & 15; if (t->steer_code == r) steps++; else if (t->steer_code == l) steps--; else bad++; code = t->steer_code; if (last && now - last < mind) mind = now - last; last = now; }
	pn = t->steer_nmi; } }
void show(const char *n) { printf("%-34s steps %4d  shortest gap %.2f ms  pedal %d%d gear %d wrong %d\n", n, steps, mind == 1 << 30 ? 0. : mind / 480., t->pedal_code >> 1, t->pedal_code & 1, t->gear, bad); steps = 0; mind = 1 << 30; last = 0; }
int main() { t = new Vcontrols; t->on = 1; t->reset = 1; frame(); t->reset = 0; frame(80); show("start");
	auto pad = [&](const char *n, int j, int f) { t->joy = j; frame(f); t->joy = 0; frame(6); show(n); };
	pad("pad right 1 picture", 1, 1); pad("pad right 4", 1, 4); pad("pad left 4", 2, 4); pad("pad left 60", 2, 60);
	for (int s : {13, 40, 127, -40 & 255, -128 & 255}) { t->stick_l = s; frame(30); char b[40]; sprintf(b, "stick %d for 30", (signed char)s); t->stick_l = 0; frame(6); show(b); }
	auto sp = [&](const char *n, int d, int k) { for (int i = 0; i < k; i++) { t->spinner = ((t->spinner & 256) ^ 256) | (d & 255); frame(); } frame(30); show(n); };
	sp("spinner +20", 20, 1); sp("spinner -20", -20, 1); sp("spinner +3 x 10", 3, 10); sp("spinner +100", 100, 1);
	auto ms = [&](const char *n, int d) { t->mouse = ((t->mouse & (1 << 24)) ^ (1 << 24)) | (d < 0 ? 16 : 0) | (d & 255) << 8; frame(10); show(n); }; ms("mouse +20", 20); ms("mouse -20", -20);
	t->paddle = 128; frame(80); show("paddle 0 to 128"); t->paddle = 108; frame(20); show("paddle -20"); t->paddle = 0; frame(80); show("paddle to 0");
	t->stick_direct = 1; t->stick_l = 50; frame(30); show("stick as a wheel to 50"); t->stick_l = 0; frame(30); show("back to 0"); t->stick_direct = 0; frame(5); show("direct off");
	for (int s = 1; s < 4; s++) { t->steer_speed = s; sp("spinner +20 other speed", 20, 1); } t->steer_speed = 0; t->steer_rev = 1; sp("spinner +20 reversed", 20, 1); t->steer_rev = 0;
	for (int y : {0, -30, -60, -127, -128, 100}) { t->stick_r = (y & 255) << 8; frame(5); char b[40]; sprintf(b, "right stick Y %d", y); show(b); } t->stick_r = 0;
	t->joy = 16; for (int i = 0; i < 4; i++) { frame(); show("gas, one picture more"); } t->joy = 0; frame(5); show("released"); t->joy = 8; frame(5); show("up"); t->joy = 0;
	t->joy = 32; frame(3); show("shift"); t->joy = 0; frame(); show("let go"); t->joy = 32; frame(3); show("shift"); t->joy = 64; frame(2); show("low"); t->joy = 64; frame(2); show("low again"); t->joy = 128; frame(2); show("high"); }
