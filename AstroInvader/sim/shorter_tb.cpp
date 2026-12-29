// shorter_tb v_first v_last v_sync h_adj v_adj changes
// changes = 0: the pictures on both sides must be the same, dot for dot, and
// the sync must only be one line later. Otherwise the option and the position
// are changed at random moments and every sync pulse must stay whole.
#include "Vshorter_top.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <deque>
#include <vector>
typedef std::vector<unsigned> Pic;
struct Grab {
	Pic pic, done; long lines = 0, w = 0, bad = 0; bool phb = true, pvb = true, fresh = false; int width = 0, height = 0;
	void dot(unsigned rgb, bool hb, bool vb) {
		if (!hb && !vb) { pic.push_back(rgb); w++; } else if (rgb) bad++;
		if (hb && !phb && w) { width = w; lines++; w = 0; }
		if (vb && !pvb) { done = pic; height = lines; pic.clear(); lines = 0; fresh = true; }
		phb = hb; pvb = vb;
	}
};
int main(int argc, char **argv)
{
	auto *t = new Vshorter_top; long changes = argc > 6 ? atol(argv[6]) : 0;
	t->v_first = atoi(argv[1]); t->v_last = atoi(argv[2]); t->v_sync = atoi(argv[3]); t->h_adj = atoi(argv[4]) & 15; t->v_adj = atoi(argv[5]) & 15;
	srand(5); t->enable = !changes;
	const long T = 819200, end = changes ? changes * T / 3 : 14 * T;
	Grab a, b; std::deque<bool> vs(3200, false);
	long same = 0, diff = 0, vsbad = 0, hsbad = 0, hr = 0, vr = 0, hn = 0, vn = 0, len = 0, ce_last = 0, ce_bad = 0, next = 1000, done = 0, offs = 0;
	long a0 = 0, a1 = 0, b0 = 0, b1 = 0; bool ph = false, pv = false, pa = true, pb = true;
	for (long n = 0; n < end; n++) {
		if (changes && n == next && done < changes) {
			if (rand() % 3) t->enable = !t->enable; else { t->h_adj = rand() & 15; t->v_adj = rand() & 15; }
			done++; next = n + 1 + rand() % (T / 2);
		}
		t->dots = rand() >> 5 & 7;
		// just before the edge, as MiSTer reads it
		if (t->ce_in)  a.dot(t->rgb_in, t->hblank_in, t->vblank_in);
		if (t->ce_out) { b.dot(t->rgb_out, t->hblank_out, t->vblank_out); if (!t->hblank_out && b.w > 1 && n > 3 * T && n - ce_last != 9) ce_bad++; ce_last = n; }
		if (!changes && n > 3 * T) {
			if (t->vsync_out != vs.front()) vsbad++;
			if (b.fresh) { if (b.done == a.done) same++; else diff++; }
		}
		b.fresh = false;
		if (!changes && n > 3 * T) {
			if (!t->hblank_in && pa) a0 = n - hr; if (t->hblank_in && !pa) a1 = n - hr;
			if (!t->hblank_out && pb) b0 = n - hr; if (t->hblank_out && !pb) b1 = n - hr;
		}
		pa = t->hblank_in; pb = t->hblank_out;
		vs.pop_front(); vs.push_back(t->vsync_in);
		if (t->hsync_out != t->hsync_in) hsbad++;
		if (t->hsync_out && !ph) { long p = n - hr; if (hn++ && (p < 2900 || p > 3500)) len++; hr = n; }
		if (!t->hsync_out && ph && n - hr != 240) len++;
		if (t->vsync_out && !pv) { long p = n - vr; if (vn++ && (p < T - 16 * 3200 || p > T + 16 * 3200)) len++; vr = n; }
		if (!t->vsync_out && pv && n - vr != 25600) len++;
		ph = t->hsync_out; pv = t->vsync_out;
		t->clk = 0; t->eval(); t->clk = 1; t->eval();
	}
	bool ok = !diff && (changes || same > 8) && !vsbad && !hsbad && !len && labs(hn - end / 3200) < 2 && labs(vn - end / T) < 2 && (changes || (!ce_bad && !b.bad && b.width == 256));
	if (changes) printf("%ld changes, ", done);
	else printf("%dx%d, pictures equal %ld, different %ld, from the line sync %ld-%ld clk (was %ld-%ld), uneven dots %ld, light in the blank %ld, ", b.width, b.height, same, diff, b0, b1, a0, a1, ce_bad, b.bad);
	printf("%ld line syncs in %ld lines, %ld screen syncs in %ld screens, wrong %ld, screen sync not one line later %ld clk: %s\n", hn, end / 3200, vn, end / T, len + hsbad, vsbad, ok ? "PASS" : "FAIL");
	return !ok;
}
