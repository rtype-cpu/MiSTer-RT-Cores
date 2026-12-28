// Checks rtl/controls.sv: direction and speed of the ball, who moves it, buttons and coins.
#include "Vcontrols.h"
#include <cstdio>
#include <cstdlib>
Vcontrols *t; int bad = 0, checks = 0;
void tick() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); }
void frame() { t->frame = 1; tick(); t->frame = 0; for (int i = 0; i < 20; i++) tick(); }
void check(const char *n, int got, int want) { checks++; if (got != want) { bad++; printf("FAIL %s: %d, expected %d\n", n, got, want); } }
void run(const char *n, int x16, int y16) {  // counts per 16 pictures
	int x = 0, y = 0, ox = t->ball_x, oy = t->ball_y;
	for (int i = 0; i < 16; i++) { frame(); x += (signed char)(t->ball_x - ox); y += (signed char)(t->ball_y - oy); ox = t->ball_x; oy = t->ball_y; }
	char b[99]; snprintf(b, 99, "%s x", n); check(b, x, x16); snprintf(b, 99, "%s y", n); check(b, y, y16);
}
void mouse(int dx, int dy, int btn) {  // PS/2: up is positive
	t->mouse = ((t->mouse ^ (1 << 24)) & (1 << 24)) | (dy & 255) << 16 | (dx & 255) << 8 | (dy < 0) << 5 | (dx < 0) << 4 | btn; tick(); tick();
}
int main() {
	enum { R = 1, L = 2, D = 4, U = 8, B = 16, S1 = 32, S2 = 64, C = 128, SV = 256 };
	t = new Vcontrols; t->reset = 1; tick(); t->reset = 0; t->coin_ok = 1; tick(); tick();
	run("still", 0, 0);
	const int y[4] = {160, 200, 260, 100}, x[4] = {64, 80, 104, 40};
	for (int s = 0; s < 4; s++) {
		t->speed = s;
		t->joy_0 = U; run("up", 0, -y[s]); t->joy_0 = D; run("down", 0, y[s]);
		t->joy_0 = R; run("right", -x[s], 0); t->joy_0 = L; run("left", x[s], 0);
		t->joy_0 = U | L; run("up left", x[s], -y[s]); t->joy_0 = 0;
	}
	t->speed = 0;
	t->joy_0 = U | D; run("up and down", 0, 0); t->joy_0 = 0;
	t->joy_1 = U; run("pad 2 upright", 0, -160);
	t->cocktail = 1; run("pad 2, player 1's turn", 0, 0); t->player2 = 1; run("pad 2, player 2's turn", 0, -160);
	t->joy_1 = 0; t->joy_0 = U; run("pad 1, player 2's turn", 0, 0); t->joy_0 = 0;
	t->stick_1 = 0x8000; run("stick 2 up", 0, -256); t->stick_1 = 0; t->stick_0 = 0x8000; run("stick 1, player 2's turn", 0, 0);
	t->player2 = 0; run("stick 1 up", 0, -256); t->stick_0 = 0x0C0C; run("stick in the middle", 0, 0); t->stick_0 = 0x0060; run("stick 1 right", -192, 0); t->stick_0 = 0;
	// mouse: half a count each, the sum of a picture is limited
	int o = t->ball_y, q = t->ball_x; mouse(10, 20, 0); mouse(10, 20, 0); frame(); check("mouse up", (signed char)(t->ball_y - o), -20); check("mouse right", (signed char)(t->ball_x - q), -10);
	o = t->ball_y; frame(); check("mouse stopped", (signed char)(t->ball_y - o), 0);
	for (int i = 0; i < 9; i++) mouse(0, 127, 0); frame(); check("fast mouse", (signed char)(t->ball_y - o), -60);
	mouse(0, 0, 1); check("click, both buttons", t->in1, 0x30); mouse(0, 0, 0); check("released", t->in1, 0);
	// switches
	t->joy_0 = B; tick(); check("button 1 cocktail", t->in1, 0x10); t->joy_0 = 0; t->joy_1 = B; tick(); check("button 2 cocktail", t->in1, 0x20);
	t->cocktail = 0; tick(); check("pad 2 button upright", t->in1, 0x10); t->joy_1 = 0;
	t->joy_0 = S1; tick(); check("start 1", t->in1, 0x40); t->joy_0 = S2; tick(); check("start 2", t->in1, 0x80);
	t->joy_0 = SV; tick(); check("service", t->in0, 0x10); t->joy_0 = 0; tick();
	auto coin = [&](int p) { (p ? t->joy_1 : t->joy_0) = C; tick(); tick(); int r = t->in1; t->joy_0 = t->joy_1 = 0; tick(); tick(); return r; };
	check("coin", coin(0), 1); check("coin of pad 2, one slot", coin(1), 1); t->slot2 = 1; check("coin of pad 1", coin(0), 1); check("coin of pad 2, two slots", coin(1), 2);
	t->coin_ok = 0; check("coin, slots closed", coin(0), 0); check("coin of pad 2, slots closed", coin(1), 0);
	t->joy_0 = C; tick(); tick(); t->coin_ok = 1; tick(); tick(); check("coin that began with the slots closed", t->in1, 0); t->joy_0 = 0; tick(); tick();
	t->joy_0 = C; tick(); tick(); t->coin_ok = 0; tick(); tick(); check("coin that began with the slots open", t->in1, 1); t->joy_0 = 0; tick(); tick(); check("coin over", t->in1, 0);
	printf("controls: %d checks, %d failed\n", checks, bad); return bad != 0;
}
