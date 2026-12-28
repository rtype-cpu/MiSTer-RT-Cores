// Every H and V position, one after the other without a restart, each asked for at another moment of the picture
#include "Vsuperwng_timing.h"
#include <algorithm>
#include <cstdio>
#include <cstdlib>
int main() {
	auto *t = new Vsuperwng_timing; t->as_mame = 0; t->ce_pix = 1; const long F = 384 * 264; srand(3);
	int bad = 0; long hf0 = 9999, hb0 = 9999, vf0 = 1e9, vb0 = 1e9, tmin = 1e9, tmax = 0, vmin = 1e9, vmax = 0; long inpic = 0, cut = 0, total = 0;
	bool hs = 0, vs = 0, hb = 1, vb = 1; long k = 0, hsr = -1, vsr = -1, hbs = -1, vbs = -1, hbe = -1, vbe = -1;
	for (int n = 0; n < 256; n++) {
		int ha = n & 15, va = n >> 4; long when = rand() % F, wmin = 1e9, wmax = 0, pmin = 1e9, pmax = 0, vw = 0, vp = 0;
		for (long i = 0; i < 4 * F; i++, k++) {
			if (i == when) { t->h_adj = ha; t->v_adj = va; }
			t->clk = 0; t->eval(); t->clk = 1; t->eval(); bool on = i > 2 * F + F / 2;
			if ((t->hsync && !t->hblank) || (t->vsync && !t->vblank)) inpic++;
			if (t->hsync && !hs) { if (hsr >= 0) { long p = k - hsr; tmin = std::min(tmin, p); tmax = std::max(tmax, p); if (on) { pmin = std::min(pmin, p); pmax = std::max(pmax, p); } } if (hbs >= 0) hf0 = std::min(hf0, k - hbs); hsr = k; }
			if (!t->hsync && hs) { long w = k - hsr; if (w != 32) cut++; wmin = std::min(wmin, w); wmax = std::max(wmax, w); hbe = k; }
			if (!t->hblank && hb && hbe >= 0) hb0 = std::min(hb0, k - hbe);
			if (t->hblank && !hb) hbs = k;
			if (t->vsync && !vs) { if (vsr >= 0) { long p = k - vsr; vmin = std::min(vmin, p); vmax = std::max(vmax, p); if (on) vp = p; } if (vbs >= 0) vf0 = std::min(vf0, k - vbs); vsr = k; }
			if (!t->vsync && vs) { vw = k - vsr; if (vw != 8 * 384) cut++; vbe = k; }
			if (!t->vblank && vb && vbe >= 0) vb0 = std::min(vb0, k - vbe);
			if (t->vblank && !vb) vbs = k;
			hs = t->hsync; vs = t->vsync; hb = t->hblank; vb = t->vblank;
		}
		total++; if (pmin != 384 || pmax != 384 || wmin != 32 || wmax != 32 || vw != 8 * 384 || vp != F) { bad++; printf("bad h %d v %d: sync %ld-%ld line %ld-%ld vsync %ld picture %ld\n", ha, va, wmin, wmax, pmin, pmax, vw, vp); }
	}
	// 1000 changes to any position, 1 dot to 3 pictures after the one before
	long changes = 0; { long when = 0, i = 0, pmin = 0, pmax = 0, vp = 0, wmin = 0, wmax = 0, vw = 0; for (long q = 0; changes < 1000 || q < when + 3 * F; q++, k++) {
			if (q == when && changes < 1000) { t->h_adj = rand() & 15; t->v_adj = rand() & 15; changes++; when = q + 1 + (rand() % 4 ? rand() % (3 * F) : rand() % 2000); }
			t->clk = 0; t->eval(); t->clk = 1; t->eval(); bool on = i > 2 * F + F / 2;
			if ((t->hsync && !t->hblank) || (t->vsync && !t->vblank)) inpic++;
			if (t->hsync && !hs) { if (hsr >= 0) { long p = k - hsr; tmin = std::min(tmin, p); tmax = std::max(tmax, p); if (on) { pmin = std::min(pmin, p); pmax = std::max(pmax, p); } } if (hbs >= 0) hf0 = std::min(hf0, k - hbs); hsr = k; }
			if (!t->hsync && hs) { long w = k - hsr; if (w != 32) cut++; wmin = std::min(wmin, w); wmax = std::max(wmax, w); hbe = k; }
			if (!t->hblank && hb && hbe >= 0) hb0 = std::min(hb0, k - hbe);
			if (t->hblank && !hb) hbs = k;
			if (t->vsync && !vs) { if (vsr >= 0) { long p = k - vsr; vmin = std::min(vmin, p); vmax = std::max(vmax, p); if (on) vp = p; } if (vbs >= 0) vf0 = std::min(vf0, k - vbs); vsr = k; }
			if (!t->vsync && vs) { vw = k - vsr; if (vw != 8 * 384) cut++; vbe = k; }
			if (!t->vblank && vb && vbe >= 0) vb0 = std::min(vb0, k - vbe);
			if (t->vblank && !vb) vbs = k;
			hs = t->hsync; vs = t->vsync; hb = t->hblank; vb = t->vblank;
	} }
	printf("%ld changes at random moments\n", changes);
	printf("%ld positions, %d bad: line 384 dots = %.4f kHz, picture 264 lines = %.4f Hz, sync 32 dots and 8 lines; sync inside the picture %ld dots, shortened sync %ld\n", total, bad, 6144. / 384, 6144000. / F, inpic, cut);
	printf("least distance to the picture: %ld dots before, %ld after, %.2f lines before, %.2f after\n", hf0, hb0, vf0 / 384., vb0 / 384.);
	printf("while a position changes: line sync %ld to %ld dots apart (%.2f to %.2f kHz, once), picture sync %.2f to %.2f lines apart\n", tmin, tmax, 6144. / tmax, 6144. / tmin, vmin / 384., vmax / 384.);
	return bad || inpic || cut;
}
