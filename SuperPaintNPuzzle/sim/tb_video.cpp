// video.sv alone: rates, every screen position, a change at any time, flip
#include "Vvideo.h"
#include "Vvideo___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <vector>
static Vvideo *t; static int bad = 0;
#define CHECK(x, ...) do { if (!(x)) { if (bad++ < 20) { printf("BAD " __VA_ARGS__); puts(""); } } } while (0)
static unsigned char vm[65536]; static std::vector<unsigned> pic; static long clk = 0;
static int hl = 0, hs = 0, ho = 0, vs = 0, vl = 0, lines = 0; static bool ohs, ovs, obl = true, got; static long tvs = 0, ths = 0;
static int fp = 0, bp = 0, x = 0;
static void c() { t->clk = 0; t->eval(); int a = t->vaddr; t->clk = 1; t->eval(); t->vdata = vm[a * 2] | vm[a * 2 + 1] << 8; clk++;
	if (!t->ce_pix) return; }
// one dot is taken when ce_pix is up, as the framework does
static void dot() { do c(); while (!t->ce_pix); }
int main() {
	t = new Vvideo; for (int i = 0; i < 65536; i++) vm[i] = rand(); t->reset = 1; for (int i = 0; i < 20; i++) c(); t->reset = 0;
	auto w = [&](int a, int d) { t->dac_sel = 1; t->dac_a = a; t->dac_d = d; c(); t->dac_sel = 0; c(); }; w(2, 255); w(0, 0); for (int i = 0; i < 256; i++) { w(1, i >> 2); w(1, i & 3); w(1, (i * 7) & 63); }
	int n = 0; for (int f = 0; f < 2; f++) for (int h = 0; h < 16; h++) { int v = (h * 7 + 3) & 15;
		// change somewhere in the picture; one picture to settle, then two are measured
		for (int i = rand() % 114400; i > 0; i--) dot(); t->h_adj = h; t->v_adj = v; t->flip = f;
		for (int k = 0; k < 3; k++) { while (!t->vblank) dot(); while (t->vblank) dot(); }
		long c0 = clk; int L = 0, vsl = 0, first = -1, last = -1; unsigned long sum = 0;
		for (int y = 0; y < 260; y++) { int a = -1, b = 0, vis = 0; bool vs0 = t->vsync, chg = false; for (int d = 0; d < 440; d++) { if (t->hsync) { if (a < 0) a = d; b++; CHECK(t->hblank, "sync in the picture h %d", h); } if (t->vsync != vs0) chg = true;
				if (!t->hblank && !t->vblank) { vis++; int nx = f ? 319 - d : d, ny = f ? 199 - y : y; int p = vm[(ny & 7) * 0x2000 + (ny >> 3) * 320 + nx]; unsigned r = p >> 2, g = p & 3, bl = (p * 7) & 63; unsigned e = (r << 2 | r >> 4) << 16 | (g << 2 | g >> 4) << 8 | (bl << 2 | bl >> 4); if (t->rgb != e) CHECK(false, "dot %d %d: %06X %06X", d, y, t->rgb, e); }
				dot(); }
			int ha = h > 7 ? h - 16 : h; CHECK(b == 32 && a == 360 - 3 * ha, "line sync %d at %d, h %d", b, a, ha); CHECK(vis == (y < 200 ? 320 : 0), "width %d", vis); CHECK(!chg, "vertical sync changes inside a line %d", y);
			if (vs0) { if (first < 0) first = y; last = y; vsl++; CHECK(y >= 200, "vertical sync in the picture"); } }
		int va = v > 7 ? v - 16 : v; CHECK(vsl == 16 && first == 224 - va, "vertical sync %d lines at %d, v %d", vsl, first, va); CHECK(clk - c0 == 915200, "picture %ld clocks", clk - c0); n++; }
	// 1000 changes at random moments, several in one picture too. Every clock is looked at.
	{ int hh = t->h_adj, vv = t->v_adj; bool hs = t->hsync, vs = t->vsync, hb = t->hblank, vb = t->vblank, ce = t->ce_pix; long hr = -1, vr = -1, hbr = -1, vbr = -1; int nh = 0, lines = 0, pics = 0, takes = 0, offH = -1, offV = -1, nc = 0, seen = 0; bool sure = false;
		unsigned long long sig = 0; long same = 0, since = 99; int early = 0, latec = 0; long nce = 0; int curh = hh, curv = vv;
		while (nc < 1000 || pics < seen + 3) {
			long wait = nc < 1000 ? rand() % (rand() % 4 ? 915200 : 20000) : 915200 * 3; if (nc >= 1000) seen = pics; else { t->h_adj = rand() & 15; t->v_adj = rand() & 15; if (rand() % 8 == 0) t->flip = rand() & 1; nc++; }
			for (long i = 0; i < wait; i++) { 
				c(); unsigned long long n = (unsigned long long)t->rgb | (unsigned long long)t->hsync << 24 | (unsigned long long)t->vsync << 25 | (unsigned long long)t->hblank << 26 | (unsigned long long)t->vblank << 27;
				if (n != sig) { CHECK(since >= 3, "a signal changes %ld clocks after ce_pix", since); same = 0; sig = n; } else same++;
				since++; if (t->ce_pix && !ce) { CHECK(same >= 3, "a signal changed %ld clocks before ce_pix", same); CHECK(nce == 0 || since == 8, "ce_pix after %ld clocks", since); since = 0; nce++; } ce = t->ce_pix;
				if (t->hblank && !hb) { CHECK(hbr < 0 || clk - hbr == 3520, "line of %ld clocks", clk - hbr); hbr = clk; lines++; } if (t->vblank && !vb) { CHECK(vbr < 0 || clk - vbr == 915200, "picture of %ld clocks", clk - vbr); vbr = clk; pics++;
					if (lines > 260 && sure) CHECK(nh == 260, "%d line syncs in a picture", nh); nh = 0; sure = vbr >= 0;
					// taken at this place only: the values of the inputs when line 199 ends
				} hb = t->hblank; vb = t->vblank;
				auto *r = t->rootp; if (r->video__DOT__ha != curh || r->video__DOT__va != curv) { takes++; CHECK(r->video__DOT__h == 0 && r->video__DOT__v == 200 && r->video__DOT__div == 0, "taken at dot %d line %d", r->video__DOT__h, r->video__DOT__v); CHECK(!t->hsync && !t->vsync, "taken inside a sync"); curh = r->video__DOT__ha; curv = r->video__DOT__va; }
				if (t->hsync && !hs) { hr = clk; nh++; int a = (clk - hbr) / 8 + 320, e = curh > 7 ? curh - 16 : curh; CHECK(hbr < 0 || (a == 360 - 3 * e && (clk - hbr) % 8 == 0), "line sync at %d", a); } if (!t->hsync && hs) CHECK(hr < 0 || clk - hr == 256, "line sync of %ld clocks", clk - hr); hs = t->hsync;
				if (t->vsync && !vs) { vr = clk; long a = clk - vbr; int e = curv > 7 ? curv - 16 : curv; long w = (224 - e - 200) * 3520L; CHECK(vbr < 0 || a == w, "picture sync %ld clocks after the picture, not %ld", a, w); } if (!t->vsync && vs) CHECK(vr < 0 || clk - vr == 16 * 3520, "picture sync of %ld clocks", clk - vr); vs = t->vsync;
				if (t->hsync) CHECK(t->hblank, "sync in the picture"); if (t->vsync) CHECK(t->vblank, "sync in the picture"); } }
		printf("%d random changes, %d pictures, taken %d times, always at the first clock of line 200; %ld dots, all steady 3 clocks before and after ce_pix\n", nc, pics, takes, nce); }
	printf("%d positions and flips, line 440 dots = 15625.0 Hz, picture 260 lines = 60.096 Hz, bad %d\n", n, bad); return bad != 0; }
