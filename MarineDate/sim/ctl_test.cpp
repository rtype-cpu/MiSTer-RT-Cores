// Mouse packets: nothing may be lost, down is +Y and right is -X; also the limits of one picture
#include "Vcontrols.h"
#include "verilated.h"
#include <cstdio>
int main() {
	auto *t = new Vcontrols; int bad = 0; long n = 0; int phase = 0;
	auto tick = [&](bool fr = false) { t->frame = fr; t->clk = 0; t->eval(); t->clk = 1; t->eval(); n++; };
	auto ball = [&](int i) { return (signed char)(t->ball >> (8 * i)); };
	t->reset = 1; tick(); t->reset = 0; tick();
	auto packet = [&](int dx, int dy) { phase ^= 1; t->mouse = phase << 24 | (dy & 255) << 16 | (dx & 255) << 8 | (dy < 0) << 5 | (dx < 0) << 4; };
	int ox, oy;
	auto run = [&](int dx, int dy, int packets, int on, const char *w, int ex, int ey) {   // packet number "on" arrives in the same clock as the picture pulse
		ox = ball(0); oy = ball(2); int sx = 0, sy = 0;
		for (int f = 0; f < 6; f++) { int px = ball(0), py = ball(2);
			for (int i = 0; i < 100; i++) { if (f < 1 && i % 10 == 5 && i / 10 < packets) packet(dx, dy); if (f == 1 && i == 99 && on) packet(dx, dy); tick(i == 99); }
			sx += (signed char)(ball(0) - px); sy += (signed char)(ball(2) - py); }
		bool ok = sx == ex && sy == ey; if (!ok) bad++; printf("%-34s x %4d y %4d %s\n", w, sx, sy, ok ? "ok" : "BAD"); };
	run(3, 0, 4, 0, "right 4 x 3", -12, 0); run(-3, 0, 4, 1, "left 5 x 3, one on the pulse", 15, 0);
	run(0, 5, 3, 1, "up 4 x 5, one on the pulse", 0, -20); run(0, -5, 3, 0, "down 3 x 5", 0, 15);
	run(-7, -9, 3, 1, "left and down", 28, 36); run(100, -100, 3, 0, "too fast is limited to 60", -60, 60);
	t->ball_speed = 1; run(4, -4, 2, 0, "1/2x", -4, 4); run(1, -1, 2, 0, "1/2x keeps single steps", -2, 2);
	t->ball_speed = 2; run(3, -3, 2, 0, "2x", -12, 12); t->ball_speed = 3; run(3, -3, 2, 0, "4x", -24, 24); t->ball_speed = 0;
	auto stick = [&](int j0, int a0, int frames, const char *w) { int px = ball(0), py = ball(2); t->joy_0 = j0; t->ana_0 = a0; int sx = 0, sy = 0;
		for (int f = 0; f < frames; f++) { px = ball(0); py = ball(2); for (int i = 0; i < 100; i++) tick(i == 99); sx = (signed char)(ball(0) - px); sy = (signed char)(ball(2) - py); }
		t->joy_0 = 0; t->ana_0 = 0; for (int i = 0; i < 100; i++) tick(i == 99); printf("%-34s x %4d y %4d per picture\n", w, sx, sy); };
	const char *sp[4] = {"normal", "slow", "fast", "fastest"};
	for (int s = 0; s < 4; s++) { t->stick_speed = s; printf("stick speed %s\n", sp[s]); stick(1, 0, 10, "pad right"); stick(8, 0, 10, "pad up"); }
	stick(0, 0x7f, 5, "analogue right, full"); stick(0, 0x8100, 5, "analogue up, full"); stick(0, 0x0a0a, 5, "analogue, centre play");
	t->joy_0 = 0; t->mouse |= 1; tick(); printf("mouse button: port 3 = %02x\n", t->sys); t->mouse &= ~7;
	for (int b = 4; b < 12; b++) { t->joy_0 = 1 << b; tick(); printf("button %d: port 3 = %02x pause %d\n", b, t->sys, t->pause); }
	printf("%d bad\n", bad); return bad;
}
