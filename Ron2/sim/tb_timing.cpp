// Every H and V position: length of the sync pulses and their distance to the picture
#include "Vron2_timing.h"
#include <cstdio>
int main() {
	int bad = 0, n = 0; int hf0 = 999, hb0 = 999, vf0 = 999, vb0 = 999;
	for (int sh = 0; sh < 3; sh++) for (int ha = 0; ha < 16; ha++) for (int va = 0; va < 16; va++) {
		auto *t = new Vron2_timing; t->as_mame = 0; t->h_adj = ha; t->v_adj = va; t->shorter = sh; t->ce_pix = 1;
		long k = 0, hsr = 0, vsr = 0, hbs = 0, vbs = 0, hbe = 0, vbe = 0; bool hs = 0, vs = 0, hb = 1, vb = 1; int e = 0; long wmin = 1e9, wmax = 0, pmin = 1e9, pmax = 0, vw = 0, vp = 0, hf = 0, hbk = 1e9, vf = 0, vbk = 1e9; int pulses = 0, inpic = 0;
		for (; k < 328 * 262 * 4; k++) {
			t->clk = 0; t->eval(); t->clk = 1; t->eval(); bool on = k > 328 * 262;
			if ((t->hsync && !t->hblank) || (t->vsync && !t->vblank)) inpic++;
			if (t->hsync && !hs) { if (on) { long p = k - hsr; pmin = p < pmin ? p : pmin; pmax = p > pmax ? p : pmax; hf = k - hbs; } hsr = k; }
			if (!t->hsync && hs) { if (on) { long w = k - hsr; wmin = w < wmin ? w : wmin; wmax = w > wmax ? w : wmax; } hbe = k; }
			if (!t->hblank && hb && on) hbk = k - hbe < hbk ? k - hbe : hbk;
			if (t->hblank && !hb) hbs = k;
			if (t->vsync && !vs) { if (on) { vp = k - vsr; vf = k - vbs; pulses++; } vsr = k; }
			if (!t->vsync && vs) { if (on) vw = k - vsr; vbe = k; }
			if (!t->vblank && vb && on) vbk = k - vbe;
			if (t->vblank && !vb) vbs = k;
			hs = t->hsync; vs = t->vsync; hb = t->hblank; vb = t->vblank;
		}
		if (wmin != 24 || wmax != 24 || pmin != 328 || pmax != 328 || vw != 4 * 328 || vp != 328 * 262 || inpic || hf < 1 || hbk < 1 || vf < 328 || vbk < 328) { bad++; printf("bad shorter %d h %d v %d: sync %ld-%ld period %ld-%ld vsync %ld period %ld in picture %d\n", sh, ha, va, wmin, wmax, pmin, pmax, vw, vp, inpic); }
		if (hf < hf0) hf0 = hf; if (hbk < hb0) hb0 = hbk; if (vf < vf0 * 328) vf0 = vf / 328; if (vbk < vb0 * 328) vb0 = vbk / 328; n++; delete t;
	}
	printf("%d settings (H, V, Shorter Picture), %d bad; always 24 dots and 4 lines of sync, period 328 dots and 262 lines; least distance to the picture: %d dots before, %d after, %d lines before, %d after\n", n, bad, hf0, hb0, vf0, vb0);
}
