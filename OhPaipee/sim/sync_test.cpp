// Every H and V Position with every picture length: length, number and place of the syncs, dots of each line.
// Then changes at random moments. Clock by clock, four clocks for a dot. Built by sync_test.sh
#include "Vvideo_timing.h"
#include <algorithm>
#include <cstdio>
#include <cstdlib>
const long L = 2560, F = L * 264;
struct Test {
	Vvideo_timing t; long n = 0, h0 = -1, v0 = -1, ce0 = 0, badh = 0, badv = 0, gaph = 0, gapv = 0, in = 0, hs = 0, vs = 0, dots = 0, line = 0, badline = 0, badpic = 0, pics = 0, badx = 0, ces[8] = {}, gh[2] = {1 << 30, 0}, gv[2] = {1 << 30, 0}, at = 0, vat = 0;
	bool ph = 0, pv = 0, phb = 1, pvb = 1; int want = 0;
	void clock() {
		t.ce_pix = (n & 3) == 3; t.clk = 0; t.eval(); bool ce = t.ce_out, on = !t.hblank && !t.vblank; int x = t.x;
		if (ce) { ces[std::min(n - ce0, 7L)]++; ce0 = n; if (on) { line++; dots++; } if (x < 512 && x != want && !t.vblank) badx++; want = x < 511 ? x + 1 : 0; }
		t.clk = 1; t.eval(); n++;
		if ((t.hsync && !t.hblank) || (t.vsync && !t.vblank)) in++;
		if (t.hblank && !phb) { if (!t.vblank && line != 512) badline++; line = 0; }
		if (t.vblank && !pvb) { pics++; if (dots != 512 * 240) badpic++; dots = 0; }
		if (t.hsync && !ph) { if (h0 >= 0) { long g = n - h0; if (g < L - 120 || g > L + 120) gaph++; gh[0] = std::min(gh[0], g); gh[1] = std::max(gh[1], g); } h0 = n; hs++; at = t.h; }
		if (!t.hsync && ph && h0 >= 0 && n - h0 != 47 * 4) badh++;
		if (t.vsync && !pv) { if (v0 >= 0) { long g = n - v0; if (g < F - 15 * L - 120 || g > F + 15 * L + 120) gapv++; gv[0] = std::min(gv[0], g); gv[1] = std::max(gv[1], g); } v0 = n; vs++; vat = t.v; }
		if (!t.vsync && pv && v0 >= 0 && n - v0 != 3 * L) badv++;
		ph = t.hsync; pv = t.vsync; phb = t.hblank; pvb = t.vblank;
	}
	void run(long k) { while (k--) clock(); }
	void clear() { h0 = v0 = -1; badh = badv = gaph = gapv = in = hs = vs = badline = badpic = pics = badx = 0; gh[0] = gv[0] = 1 << 30; gh[1] = gv[1] = 0; std::fill(ces, ces + 8, 0L); }
	bool bad() { return badh || badv || gaph || gapv || in || badline || badpic || badx; }
};
int main() {
	int wrong = 0;
	for (int m = 0; m < 3; m++) { Test t; for (int ha = -8; ha < 8; ha++) for (int va = -8; va < 8; va++) {
		t.t.h_adj = ha & 15; t.t.v_adj = va & 15; t.t.shorten = m; t.run(2 * F); t.clear(); t.run(2 * F);
		if (t.bad() || t.hs != 528 || t.vs != 2 || t.pics != 2 || t.vat != 255 - va || t.at != 541 - 2 * ha || t.gh[0] != L || t.gh[1] != L) { wrong++; printf("H %d V %d shorter %d: wrong\n", ha, va, m); }
	} printf("shorter %d: clocks from dot to dot 3: %ld, 4: %ld, others %ld\n", m, t.ces[3], t.ces[4], t.ces[1] + t.ces[2] + t.ces[5] + t.ces[6] + t.ces[7]); }
	printf("256 positions with 3 picture lengths, %d bad\n", wrong);
	Test t; srand(1); t.run(2 * F); t.clear();
	for (int k = 0; k < 1000; k++) { t.t.h_adj = rand() & 15; t.t.v_adj = rand() & 15; t.t.shorten = rand() % 3; t.run(rand() % (2 * F)); }
	printf("1000 changes at random moments, %ld line and %ld picture syncs: wrong length %ld and %ld, missing or extra %ld and %ld, clocks of sync in the picture %ld; line %.2f to %.2f us, picture %.2f to %.2f lines; %ld pictures, lines without 512 dots %ld, pictures without 122880 dots %ld, dots out of order %ld, clocks from dot to dot 3: %ld, 4: %ld, others %ld\n",
		t.hs, t.vs, t.badh, t.badv, t.gaph, t.gapv, t.in, t.gh[0] / 40.0, t.gh[1] / 40.0, t.gv[0] / (double)L, t.gv[1] / (double)L, t.pics, t.badline, t.badpic, t.badx, t.ces[3], t.ces[4], t.ces[1] + t.ces[2] + t.ces[5] + t.ces[6] + t.ces[7]);
	return wrong || t.bad();
}
