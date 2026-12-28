// Every H/V position from every other one: length and distance of all sync pulses, and where the picture is
#include "Vvideo_timing.h"
#include <cstdio>
#include <cstdlib>
#include <algorithm>
int main() {
	Vvideo_timing t; long n = 0, hs = 0, vs = 0, hr = -1, vr = -1; bool ph = 0, pv = 0; long hw0 = 1e9, hw1 = 0, hp0 = 1e9, hp1 = 0, vw0 = 1e9, vw1 = 0, vp0 = 1e9, vp1 = 0, bad = 0; srand(1);
	t.ce_pix = 1; t.h_adj = 0; t.v_adj = 0;
	auto pic = [&](long clocks) { for (long i = 0; i < clocks; i++) { t.clk = 0; t.eval(); t.clk = 1; t.eval(); n++;
		if (t.hsync && !ph) { if (hr >= 0) { hp0 = std::min(hp0, n - hr); hp1 = std::max(hp1, n - hr); } hr = n; } if (!t.hsync && ph) { hw0 = std::min(hw0, n - hr); hw1 = std::max(hw1, n - hr); }
		if (t.vsync && !pv) { if (vr >= 0) { vp0 = std::min(vp0, n - vr); vp1 = std::max(vp1, n - vr); } vr = n; vs++; } if (!t.vsync && pv) { vw0 = std::min(vw0, n - vr); vw1 = std::max(vw1, n - vr); }
		if ((t.hsync && !t.hblank) || (t.vsync && !t.vblank && t.v != 16 && t.v != 239)) bad++;
		ph = t.hsync; pv = t.vsync; } };
	pic(384 * 256 * 2);
	for (int k = 0; k < 1256; k++) { int a = k < 256 ? k : rand() & 255; t.h_adj = a & 15; t.v_adj = a >> 4; pic(384 * 256 * (k < 256 ? 4 + rand() % 14 : rand() % 5) + rand() % 98304); }
	printf("1256 changes (all 256 positions, then 1000 at random), %ld pictures: line pulse %ld to %ld dots, line %ld to %ld dots, picture pulse %ld to %ld dots (%.2f lines), picture %.2f to %.2f lines, sync inside the picture %ld times\n",
		vs, hw0, hw1, hp0, hp1, vw0, vw1, vw0 / 384.0, vp0 / 384.0, vp1 / 384.0, bad);
}
