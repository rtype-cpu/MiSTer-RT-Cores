// sync.cpp: every value of H and V Position on video_timing alone: sync width and rate, and the place of the picture
#include "Vvideo_timing.h"
#include <cstdio>
#include <random>
#include <set>
int main() {
	int bad = 0; std::set<long> front, top; Vvideo_timing t; long clk = 0;
	auto tick = [&]() { t.ce_pix = 1; t.clk = 0; t.eval(); t.clk = 1; t.eval(); clk++; };
	for (int hv = 0; hv < 256; hv++) {
		t.h_adj = hv & 15; t.v_adj = hv >> 4; for (int i = 0; i < 384 * 278 * 2; i++) tick();
		bool hs = t.hsync, vs = t.vsync; long hr = -1, vr = -1, lines = 0, f = 0, l = 0; std::set<long> hw, hp, vw, vp, hf, vf; bool inpic = false; long pe = -1, ve = -1; bool hb = t.hblank, vb = t.vblank;
		for (int i = 0; i < 384 * 278 * 3; i++) {
			tick();
			if (t.hblank && !hb) pe = clk;
			if (t.vblank && !vb) ve = clk;
			if (t.hsync && !hs) { if (hr >= 0) hp.insert(clk - hr); hr = clk; if (pe >= 0) hf.insert(clk - pe); }
			if (!t.hsync && hs && hr >= 0) hw.insert(clk - hr);
			if (t.vsync && !vs) { if (vr >= 0) vp.insert(clk - vr); vr = clk; if (ve >= 0) vf.insert((clk - ve) / 384); if (hr != clk) inpic = true; }
			if (!t.vsync && vs && vr >= 0) vw.insert(clk - vr);
			if ((t.hsync && !t.hblank) || (t.vsync && !t.vblank)) inpic = true;
			hs = t.hsync; vs = t.vsync; hb = t.hblank; vb = t.vblank;
		}
		bool ok = !inpic && hw == std::set<long>{32} && hp == std::set<long>{384} && vw == std::set<long>{6 * 384} && vp == std::set<long>{384 * 278} && hf.size() == 1 && vf.size() == 1;
		if (!ok) { bad++; printf("h %d v %d: not whole (in the picture or not at a line start: %d, hw %ld, vw %ld)\n", hv & 15, hv >> 4, inpic, hw.size() ? *hw.begin() : 0, vw.size() ? *vw.begin() : 0); }
		if (hf.size()) front.insert(*hf.begin()); if (vf.size()) top.insert(*vf.begin());
	}
	printf("%d of 256 H and V Position values: line sync 32 pixels every 384, picture sync 6 lines every 278, none inside the picture. ", 256 - bad);
	printf("Sync starts %ld to %ld pixels after the right edge (%zu places), %ld to %ld lines after the bottom (%zu places)\n", *front.begin(), *front.rbegin(), front.size(), *top.begin(), *top.rbegin(), top.size());
	// the same while the values change at random moments, up to several times in a frame
	std::mt19937 r(5); long changes = 0, hn = 0, vn = 0, cut = 0, hmin = 1 << 30, hmax = 0, vmin = 1 << 30, vmax = 0, next = 1; bool hs = t.hsync, vs = t.vsync; long hr = -1, vr = -1;
	for (long i = 0; i < 384L * 278 * 2000; i++) {
		if (!--next) { t.h_adj = r() & 15; t.v_adj = r() & 15; changes++; next = 1 + r() % (r() & 1 ? 2000 : 384 * 278 * 3); }
		tick();
		if (t.hsync && !hs) { if (hr >= 0) { long p = clk - hr; if (p < hmin) hmin = p; if (p > hmax) hmax = p; } hr = clk; hn++; }
		if (!t.hsync && hs && hr >= 0 && clk - hr != 32) cut++;
		if (t.vsync && !vs) { if (vr >= 0) { long p = clk - vr; if (p < vmin) vmin = p; if (p > vmax) vmax = p; } vr = clk; vn++; if (hr != clk) cut++; }
		if (!t.vsync && vs && vr >= 0 && clk - vr != 6 * 384) cut++;
		if ((t.hsync && !t.hblank) || (t.vsync && !t.vblank)) cut++;
		hs = t.hsync; vs = t.vsync;
	}
	printf("%ld changes at random moments in 2000 frames: %ld line syncs and %ld picture syncs, %ld of them cut, too long or in the picture. Line %ld to %ld pixels, picture %.2f to %.2f lines long\n", changes, hn, vn, cut, hmin, hmax, vmin / 384.0, vmax / 384.0);
	return bad != 0 || cut;
}
