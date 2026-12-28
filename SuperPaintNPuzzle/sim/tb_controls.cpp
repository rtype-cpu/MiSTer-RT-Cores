// controls.sv alone: every place of the pointer against the arithmetic of the program, limits, coins, colour steps
#include "Vcontrols.h"
#include "Vcontrols___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
static Vcontrols *t; static int bad = 0;
static void c() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); }
static void fr(int n = 1) { while (n--) { t->frame = 1; c(); t->frame = 0; for (int i = 0; i < 40; i++) c(); } }
static void mouse(int dx, int dy, int b = 0) { static int k = 0; k ^= 1; t->mouse = (k << 24) | ((dy & 255) << 16) | ((dx & 255) << 8) | ((dy < 0) << 5) | ((dx < 0) << 4) | b; for (int i = 0; i < 6; i++) c(); }
#define CHECK(x, ...) do { if (!(x)) { if (bad++ < 20) { printf("BAD " __VA_ARGS__); puts(""); } } } while (0)
int main() {
	t = new Vcontrols; t->reset = 1; t->run = 1; t->ball_speed = 0; for (int i = 0; i < 9; i++) c(); t->reset = 0; for (int i = 0; i < 9; i++) c();
	// every place
	auto *r = t->rootp; int far = 0;
	for (int px = 0; px < 200; px++) for (int py = 0; py < 320; py++) { r->controls__DOT__x = px * 8 + 3; r->controls__DOT__y = py * 8 + 5; for (int i = 0; i < 4; i++) c();
		CHECK(t->px == px && t->py == py, "place"); int X = t->touch_x, Y = t->touch_y; CHECK(X == (49 * py + 15) / 16 + 20 && Y == 38 + (47 * (px + 1) + 9) / 10, "panel numbers %d %d: %d %d", px, py, X, Y);
		int nx = ((X - 20) * 16 & 0xFFFF) / 49, ny = 200 - ((Y - 38) * 10 & 0xFFFF) / 47; if (nx != py || ny != 199 - px) { far++; CHECK(abs(nx - py) <= 1 && abs(ny - 199 + px) <= 1, "program sees %d %d for %d %d", nx, ny, py, 199 - px); } }
	printf("places: 64000, not the same dot for the program: %d\n", far);
	// limits
	auto lim = [&](int j, int x, int y) { t->joy0 = j; fr(200); t->joy0 = 0; CHECK((x < 0 || t->px == x) && (y < 0 || t->py == y), "limit %d: %d %d", j, t->px, t->py); };
	lim(1, 199, -1); lim(2, 0, -1); lim(4, -1, 319); lim(8, -1, 0);
	for (int i = 0; i < 50; i++) mouse(127, -127); CHECK(t->px == 199 && t->py == 319, "mouse limit %d %d", t->px, t->py); for (int i = 0; i < 50; i++) mouse(-127, 127); CHECK(t->px == 0 && t->py == 0, "mouse limit"); mouse(100, -60); CHECK(t->px == 50 && t->py == 30, "mouse step %d %d", t->px, t->py);
	t->ana0 = 0x7F7F; fr(200); CHECK(t->px == 199 && t->py == 319, "stick limit %d %d", t->px, t->py); t->ana0 = 0x8080; fr(200); CHECK(t->px == 0 && t->py == 0, "stick limit"); t->ana0 = 0x0C0C; fr(100); CHECK(t->px == 0, "stick middle"); t->ana0 = 0;
	// coins: closed how long, open again
	for (int s = 0; s < 2; s++) for (int n : {1, 3, 6, 30, 120}) { int on = 0, up = 0, old = 0; t->joy0 = 128 << s; for (int i = 0; i < 300; i++) { if (i == n) t->joy0 = 0; fr(); int v = s ? t->coin2 : t->in1 & 1; on += v; up += v & !old; old = v; } CHECK(on == 2 && up == 1, "coin %d held %d: closed %d pictures, %d times", s, n, on, up); printf("coin %d held %d pictures: %d pulse of %d\n", s + 1, n, up, on); }
	// colours: next through all ten, then back
	const int bit[10] = {0x80, 0x40, 0x20, 0x10, 0x08, 0x8000, 0x4000, 0x2000, 0x1000, 0x800}; int sel = 4;
	for (int k = 0; k < 22; k++) { int d = k < 11 ? 1 : 9, on = 0, wrong = 0; sel = (sel + d) % 10; t->joy1 = d == 1 ? 64 : 32; for (int i = 0; i < 14; i++) { if (i == 3) t->joy1 = 0; fr(); int v = (t->in0 & 0xF8) << 8 | (t->in1 & 0xF8); if (v == bit[sel]) on++; else if (v) wrong++; } CHECK(on == 5 && !wrong, "colour %d: %d %d", sel, on, wrong); }
	// three quick steps: the last one arrives
	for (int k = 0; k < 3; k++) { t->joy1 = 64; fr(); t->joy1 = 0; fr(); } int last = 0; for (int i = 0; i < 20; i++) { fr(); int v = (t->in0 & 0xF8) << 8 | (t->in1 & 0xF8); if (v) last = v; } sel = (sel + 3) % 10; CHECK(last == bit[sel], "quick steps");
	for (int k = 0; k < 10; k++) { t->joy0 = 1 << (11 + k); fr(3); CHECK(((t->in0 & 0xF8) << 8 | (t->in1 & 0xF8)) == bit[k], "button %d", k); t->joy0 = 0; fr(3); }
	for (int k = 0; k < 6; k++) { (k & 1 ? t->service_menu = 1 : t->joy0 = 1 << 9); fr(k * 9 + 1); t->joy0 = 0; t->service_menu = 0; fr(20); CHECK((t->in0 & 1) == !(k & 1), "service switch %d", k); } t->joy0 = 16; fr(2); CHECK(t->press, "touch"); t->joy0 = 0; fr(2); CHECK(!t->press && !(t->in0 & 1), "open"); mouse(0, 0, 1); fr(); CHECK(t->press, "mouse button");
	mouse(0, 0, 0); fr(12);
	// the program sets the colour itself: the next step counts from there, but a step that still waits is not lost
	for (int k = 0; k < 10; k++) for (int d = 0; d < 2; d++) { t->cur = k; t->cur_set = 1; c(); t->cur_set = 0; t->joy0 = d ? 64 : 32; fr(); t->joy0 = 0; int last = 0; for (int i = 0; i < 12; i++) { int v = (t->in0 & 0xF8) << 8 | (t->in1 & 0xF8); if (v) last = v; fr(); } CHECK(last == bit[(k + (d ? 1 : 9)) % 10], "step from %d", k); }
	t->cur = 2; t->cur_set = 1; c(); t->cur_set = 0; for (int k = 0; k < 2; k++) { t->joy0 = 64; fr(); t->joy0 = 0; fr(); } t->cur = 3; t->cur_set = 1; c(); t->cur_set = 0; { int last = 0; for (int i = 0; i < 20; i++) { fr(); int v = (t->in0 & 0xF8) << 8 | (t->in1 & 0xF8); if (v) last = v; } CHECK(last == bit[4], "waiting step"); }
	// 60 presses of each coin button at random clocks, 1 to 120 pictures long, with random pauses in which more are pressed
	for (int p = 0; p < 2; p++) for (int k = 0; k < 2; k++) { int left = 60, on = 0, old = 0, up = 0, len = 0, gap = 9, w = 5, pl = 0, inp = 0, most = 0, here = 0; bool down = false; t->joy0 = 0; fr(20);
		for (int f = 0; f < 20000 && (left || down || f < 6000); f++) { int at = rand() % 38;
			if (p) { if (pl) { if (!--pl) { t->run = 1; } } else if (rand() % 25 == 0) { pl = 1 + rand() % 40; t->run = 0; here = 0; } }
			t->frame = 1; c(); t->frame = 0; for (int i = 0; i < 40; i++) { if (i == at && --w <= 0) { if (down) { down = false; w = 1 + rand() % 12; } else if (left) { down = true; left--; w = rand() % 3 ? 1 + rand() % 12 : 1 + rand() % 120; if (!t->run) { inp++; if (++here > most) most = here; } } t->joy0 = down ? 128 << k : 0; } c(); }
			int v = k ? t->coin2 : t->in1 & 1; if (v && !old) { up++; len = 0; CHECK(gap >= 5 || up == 1, "coins %d pictures apart", gap); } if (t->run) { if (v) len++; else gap++; } if (!v && old) { CHECK(len == 2, "coin of %d pictures", len); gap = t->run; } old = v; }
		t->run = 1; fr(300); CHECK(up == 60, "coin %d: %d of 60", k + 1, up); printf("coin %d, %s: 60 presses, %d pulses, %d pressed in a pause, up to %d in one\n", k + 1, p ? "with pauses" : "no pauses", up, inp, most); }
	printf("bad %d\n", bad); return bad != 0; }
