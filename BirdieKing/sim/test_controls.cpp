// Checks the trackball logic of rtl/controls.sv.
#include "Vcontrols.h"
#include <cstdio>
static Vcontrols *t; static int bad = 0, n = 0;
static void clk(int k = 1) { while (k--) { t->clk = 0; t->eval(); t->clk = 1; t->eval(); } }
static void frames(int k) { clk(3); while (k--) { t->frame = 1; clk(); t->frame = 0; clk(9); } }
static void check(const char *what, int got, int want) { n++; if ((got & 255) != (want & 255)) { bad++; printf("FAIL %s: got %d, want %d\n", what, got & 255, want & 255); } }
static int X0, Y0, X1, Y1;
static void mark() { X0 = t->x0; Y0 = t->y0; X1 = t->x1; Y1 = t->y1; }
static void moved(const char *what, int a, int b, int c, int d) {
	char s[80]; int v[4] = {t->x0 - X0, t->y0 - Y0, t->x1 - X1, t->y1 - Y1}, w[4] = {a, b, c, d};
	for (int i = 0; i < 4; i++) { snprintf(s, 80, "%s [%c%d]", what, "xy"[i & 1], i / 2 + 1); check(s, v[i], w[i]); }
	mark();
}
static int mt = 0;
static void mouse(int x, int y) { mt ^= 1; t->mouse = mt << 24 | (y & 255) << 16 | (x & 255) << 8 | (y < 0) << 5 | (x < 0) << 4; clk(4); }
int main() {
	t = new Vcontrols; clk(10); t->upright = 0; mark();
	frames(50); moved("idle", 0, 0, 0, 0);
	mouse(20, 0); moved("mouse right", 10, 0, 10, 0);
	mouse(-20, 40); moved("mouse left and up", -10, 20, -10, 20);
	mouse(0, -40); moved("mouse down", 0, -20, 0, -20);
	t->speed = 2; mouse(100, 0); moved("mouse, faster", 100, 0, 100, 0); mouse(-100, 0); mark(); t->speed = 0;
	mouse(127, 127); mouse(127, 127); mouse(127, 127); mouse(127, 127); moved("wrap around", 254, 254, 254, 254);
	t->dir_0 = 1; frames(1); moved("right, first picture", 2, 0, 0, 0);
	frames(40); mark(); frames(10); moved("right, held", 120, 0, 0, 0);
	t->dir_0 = 2; frames(10); moved("left, held", -120, 0, 0, 0);
	t->dir_0 = 0; frames(2); mark(); t->dir_0 = 8; frames(1); moved("up", 0, 2, 0, 0);
	t->dir_0 = 0; frames(2); mark(); t->dir_0 = 4; frames(1); moved("down", 0, -2, 0, 0);
	t->dir_0 = 12; frames(5); mark(); frames(5); moved("up and down together", 0, 0, 0, 0); t->dir_0 = 0;
	t->stick_0 = 127; frames(2); mark(); frames(10); moved("stick right", 120, 0, 0, 0);
	t->stick_0 = 0x8000; frames(2); mark(); frames(10); moved("stick up", 0, 125, 0, 0);
	t->stick_0 = 0x0f0f; frames(2); mark(); frames(10); moved("stick near the centre", 0, 0, 0, 0); t->stick_0 = 0;
	t->dir_1 = 1; frames(40); mark(); frames(10); moved("player 2", 0, 0, 120, 0);
	t->upright = 1; frames(10); moved("player 2, one trackball", 120, 0, 120, 0);
	printf("controls: %d of %d passed\n", n - bad, n); return bad != 0;
}
