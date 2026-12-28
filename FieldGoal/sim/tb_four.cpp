// The complete top level: tb pos seed changes | tb where h v ... | tb pause rom.bin seed pauses seconds | tb coin rom.bin slow(0/1)
// pos: random picture positions at random moments, half of them close to a sync pulse. pause: the same game with and without pauses.
#include "Vemu.h"
#include "Vemu___024root.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <random>
typedef uint64_t u64;
static Vemu *t; static Vemu___024root *r; static long n = 0;
#define H(x) r->emu__DOT__hps_io__DOT__##x
#define B(x) r->emu__DOT__board__DOT__##x
static bool ohs, ovs; static long hs0, vs0, npix, unsteady, nh, nv, cuth, cutv, minh = 1e9, maxh, minv = 1e9, maxv, outside;
static const long FR = 2560L * 262;
static void ck() {
	t->CLK_50M = 0; t->eval();
	bool ce = t->CE_PIXEL; u64 a = 0; auto all = [&] { return (u64)t->VGA_R << 32 | (u64)t->VGA_G << 24 | t->VGA_B << 16 | t->VGA_HS << 3 | t->VGA_VS << 2 | r->emu__DOT__arcade_video__DOT__hb << 1 | r->emu__DOT__arcade_video__DOT__vb; };
	if (ce) a = all();
	t->CLK_50M = 1; t->eval(); n++;
	if (ce) { npix++; if (a != all()) unsteady++; }
	if (t->VGA_HS && !ohs) { if (hs0) { minh = std::min(minh, n - hs0); maxh = std::max(maxh, n - hs0); } hs0 = n; } if (!t->VGA_HS && ohs) { nh++; if (n - hs0 != 128) cuth++; } ohs = t->VGA_HS;
	if (t->VGA_VS && !ovs) { if (vs0) { minv = std::min(minv, n - vs0); maxv = std::max(maxv, n - vs0); } vs0 = n; } if (!t->VGA_VS && ovs) { nv++; if (n - vs0 != 2560 * 8) cutv++; } ovs = t->VGA_VS;
	if ((t->VGA_HS && !r->emu__DOT__arcade_video__DOT__hb) || (t->VGA_VS && !r->emu__DOT__arcade_video__DOT__vb)) outside++;
}
static void report() { printf("picture data around the pixel clock: %ld dots, %ld change with it\n", npix, unsteady);
	printf("line pulses %ld, %ld not whole; picture pulses %ld, %ld not whole; outside the blank part %ld clocks; line %.1f to %.1f dots, picture %.2f to %.2f lines\n", nh, cuth, nv, cutv, outside, minh / 8., maxh / 8., minv / 2560., maxv / 2560.); }
static void load(const char *p) { auto wr = [&](int a, int d) { H(ad) = a; H(dat) = d; H(wr) = 1; ck(); H(wr) = 0; for (int i = 0; i < 30; i++) ck(); };
	H(dl) = 1; FILE *f = fopen(p, "rb"); int ch, a = 0; while ((ch = fgetc(f)) != EOF) wr(a++, ch); fclose(f); H(idx) = 254; wr(0, 0x5d); wr(1, 0x31); H(dl) = 0; }
int main(int c, char **v) {
	t = new Vemu; r = t->rootp; for (int i = 0; i < 5000; i++) ck(); std::string m = v[1];
	if (m == "pos") {
		std::mt19937 g(atoi(v[2])); int ch = atoi(v[3]); for (long i = 0; i < FR * 2 + 2560 * 100 + 1000; i++) ck(); hs0 = vs0 = 0;   // counting begins in line 100, in no pulse
		 nh = nv = cuth = cutv = 0;
		for (int k = 0; k < ch; k++) {
			long w = g() % (FR + FR / 2); for (long i = 0; i < w; i++) ck();
			if (k % 4 == 1) { while (!t->VGA_HS) ck(); for (int i = g() % 140; i > 0; i--) ck(); }          // in or just after a line pulse
			if (k % 4 == 3) { while (!t->VGA_VS) ck(); for (int i = g() % 21000; i > 0; i--) ck(); }        // the same with a picture pulse
			H(st) = (g() % 16) << 16 | (g() % 12) << 20;
		}
		for (long i = 0; i < FR * 2; i++) ck();
		report(); printf("RESULT %d random position changes: %ld pulses not whole\n", ch, cuth + cutv); return 0;
	}
	if (m == "where") {   // where rom h v ...: the place of the picture between the syncs for one or more settings
		for (int k = 2; k + 1 < c; k += 2) {
			int h = atoi(v[k]), w = atoi(v[k + 1]); H(st) = (h & 15) << 16 | (w < 0 ? w + 12 : w) << 20;
			for (long i = 0; i < FR * 3 + 2560 * 100; i++) ck();
			hs0 = vs0 = 0; nh = nv = cuth = cutv = outside = 0; minh = minv = 1e9; maxh = maxv = 0;
			#define HB r->emu__DOT__arcade_video__DOT__hb
			#define VB r->emu__DOT__arcade_video__DOT__vb
			bool hb = HB, vb = VB; long a = 0, b = 0, d = 0, e = 0;
			for (long i = 0; i < FR * 3; i++) { ck(); if (HB && !hb) b = n; if (!HB && hb && hs0) a = n - hs0; if (VB && !vb) e = n; if (!VB && vb && vs0) d = n - vs0; hb = HB; vb = VB; }
			printf("H %d V %d (byte 2 = %02X): line sync to first dot %.1f dots, picture sync to first line %.2f lines\n", h, w, H(st) >> 16 & 255, a / 8., d / 2560.); (void)b; (void)e; report();
		} return 0;
	}
	load(v[2]);
	if (m == "coin") {
		H(st) = atoi(v[3]) << 15; for (long i = 0; i < 60 * 6 * FR; i++) ck(); auto cr = [&] { return (int)B(work__DOT__mem)[0x18]; };
		int bad = 0; for (double s : {0.02, 0.1, 0.5, 2.0}) { int a = cr(); H(j0) = 1 << 6; for (long i = 0; i < s * 40.26e6; i++) ck(); H(j0) = 0; for (long i = 0; i < 40.26e6 * 0.8; i++) ck(); int b = cr(); bad += b != a + 1; printf("coin of %.2f s: credits %x to %x\n", s, a, b); }
		report(); printf("RESULT %s, clock %s: %d of 4 coins wrong\n", v[2], atoi(v[3]) ? "1.01 MHz" : "1.44 MHz", bad); return 0;
	}
	std::mt19937 g(atoi(v[3])); int left = atoi(v[4]), done = 0, incoin = 0; double secs = atof(v[5]); long gt = 0, end = secs * 40.26e6, next = 60 * FR, rel = 0, coinrel = 0; int kind = 0; bool was = 0, on = 0;
	u64 hw = 1469598103934665603ull, hp = hw, ha = hw; auto mix = [](u64 &h, u64 x) { h = (h ^ x) * 1099511628211ull; }; long writes = 0, coins = 0, starts = 0, stood = 0; long nextcoin = 420 * FR, nextrep = 40260000 * 2;
	while (gt < end) {
		// inputs at moments of the game's own time, the coin button is let go by the clock on the wall
		uint32_t j = H(j0) & (1 << 8 | 1 << 6);
		if (gt == nextcoin) { j |= 1 << 6; coinrel = n + 4026000; coins++; nextcoin += 37000001; }
		if ((j >> 6 & 1) && n >= coinrel) j &= ~(1 << 6);
		long s = gt % (40260000L * 7); if (s > 35000000 && s < 40000000) j |= 1 << 4;
		long q = gt / (FR * 25) % 4; if (q == 0) j |= 1; if (q == 2) j |= 2;
		// pauses at random moments, by the button and by opening the menu
		if (left && n >= next && !on) { on = 1; left--; done++; kind = g() & 1; rel = n + FR / 5 + g() % (FR * 8); if (H(j0) >> 6 & 1) incoin++; if (kind) t->OSD_STATUS = 1; else j |= 1 << 8; }
		else if (on && kind == 0 && (j >> 8 & 1) && n >= next + 60000) j &= ~(1 << 8);
		if (on && n >= rel) { if (kind) { t->OSD_STATUS = 0; on = 0; next = n + FR + g() % (FR * 14); } else { static int ph = 0; if (!ph) { j |= 1 << 8; ph = 1; next = n; rel = n + 60000; } else { j &= ~(1 << 8); ph = 0; on = 0; next = n + FR + g() % (FR * 14); } } }
		H(j0) = j;
		bool stand = B(paused); if (stand) stood++; else gt++;
		if (!stand && B(cpu_ce) && !B(rw)) { mix(hw, gt); mix(hw, (u64)B(a) << 8 | B(d)); writes++; }
		if (!stand && t->CE_PIXEL) mix(hp, gt * 16777619 + (t->VGA_R << 16 | t->VGA_G << 8 | t->VGA_B));
		if (!stand) mix(ha, t->AUDIO_L);
		if (!stand && gt == nextrep) { u64 hr = 0; for (int i = 0; i < 1024; i++) mix(hr, B(work__DOT__mem)[i]); printf("GAME %4.0f s: writes %ld %016lx picture %016lx sound %016lx memory %016lx credits %x\n", gt / 40.26e6, writes, hw, hp, ha, hr, B(work__DOT__mem)[0x18]); nextrep += 40260000 * 2; }
		ck();
	}
	report(); printf("RESULT %d pauses, %d of them began while the coin button was held; %ld coins; the board stood still for %.3f pictures\n", done, incoin, coins, stood / (double)FR);
}
