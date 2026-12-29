// video_timing alone: at each of the 16 x 16 positions every line has one full
// horizontal sync and every picture one full vertical sync.
//   verilator --cc --exe --build --top-module video_timing ../rtl/video_timing.sv sync_test.cpp
#include "Vvideo_timing.h"
#include "verilated.h"
#include <cstdio>
#include <set>
int main()
{
	Vvideo_timing t; int bad = 0, early = 0; std::set<int> hp, vp;
	auto tick = [&]() { t.clk = 0; t.eval(); t.clk = 1; t.eval(); };
	t.ce_pix = 1;
	for (int p = 0; p < 256; p++) {
		t.h_adj = p & 15; t.v_adj = p >> 4;
		do tick(); while (t.h || t.v);
		for (int i = 0; i < 474 * 262; i++) tick();           // one picture to settle
		int hs = 0, vs = 0, hlen = 0, vlen = 0, over = 0, hstart = -1, vstart = -1; bool ph = t.hsync, pv = t.vsync, wrong = false; int run = 0; std::set<int> starts;
		for (int i = 0; i < 474 * 262; i++) {
			int h = t.h, v = t.v; tick();
			if (t.hsync && !ph) { hs++; starts.insert(h); hstart = h; run = 0; }
			if (t.hsync) { run++; hlen++; }
			if (!t.hsync && ph && run != 32) wrong = true;
			if (t.vsync && !pv) { vs++; vstart = v; }
			vlen += t.vsync; over += (t.hsync && h < 320) + (t.vsync && v < 240);
			ph = t.hsync; pv = t.vsync;
		}
		hp.insert(hstart); vp.insert(vstart);
		if (hs != 262 || hlen != 262 * 32 || wrong || starts.size() != 1 || vs != 1 || vlen != 4 * 474) { bad++; printf("H %d V %d: %d hsyncs, %d dots, %d vsyncs, %d dots, %d in the picture\n", p & 15, p >> 4, hs, hlen, vs, vlen, over); }
		early += over > 0;
	}
	printf("256 positions, %d bad, %d where a sync begins before the picture has ended; hsync begins at dot %d to %d (%zu places), vsync at line %d to %d (%zu places)\n", bad, early, *hp.begin(), *hp.rbegin(), hp.size(), *vp.begin(), *vp.rbegin(), vp.size());
	// Positions changed at random moments: every pulse stays whole and none is lost.
	// A change moves the next vertical sync by up to 15 lines and one horizontal sync by up to 30 dots.
	unsigned seed = 1; auto rnd = [&]() { seed = seed * 1103515245u + 12345u; return seed >> 16; };
	int cut = 0, changes = 0, hlen = 0, vlen = 0, hs = 0, vs = 0; bool ph = t.hsync, pv = t.vsync; long next = 1000; const long PICTURES = 1000;
	do { tick(); } while (t.h || t.v);
	ph = pv = false;
	for (long i = 0; i < PICTURES * 474 * 262; i++) {
		if (i == next) { t.h_adj = rnd() & 15; t.v_adj = rnd() & 15; changes++; next += 1 + rnd() * 3 % 90000; }
		tick();
		if (t.hsync && !ph) { hs++; hlen = 0; } if (t.vsync && !pv) { vs++; vlen = 0; }
		hlen += t.hsync; vlen += t.vsync;
		if (!t.hsync && ph && hlen != 32) cut++;
		if (!t.vsync && pv && vlen != 4 * 474) cut++;
		ph = t.hsync; pv = t.vsync;
	}
	bool lost = hs != PICTURES * 262 || vs != PICTURES;
	printf("%d changes in %ld pictures: %d cut syncs, %d of %ld horizontal and %d of %ld vertical syncs\n", changes, PICTURES, cut, hs, PICTURES * 262, vs, PICTURES);
	return bad != 0 || early || cut || lost;
}
