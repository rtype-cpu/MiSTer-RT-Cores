// Every CRT Position with every picture length in both line rates, then all of them changed at random moments while it
// runs. All lengths are in clocks (8 a pixel of the board). The pixels are read just before the clock edge at the start
// of ce_pix, as the MiSTer framework does it, and each must have the colour of its place.
//   sync <rate 0|1|2> <shorter 0-2>   rate 2: random changes
#include "Vsync_top.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <map>
#include <random>
typedef std::map<long, long> M;
static Vsync_top *t; static long now = 0;
static M hw, hp, vw, vp, dots, shown, lines, gapl, gapr, cegap; static long wrong = 0, over = 0, pixels = 0;
static long hs0 = -1, vs0 = -1, hf = -1, hb0 = -1, hb1 = -1, nd = 0, nl = 0, lastce = -1; static bool in_pic = false, started = false;
static bool ohs, ovs, fhb = true, fvb = true, oce = false;
static void clear() { hw.clear(); hp.clear(); vw.clear(); vp.clear(); dots.clear(); shown.clear(); lines.clear(); gapl.clear(); gapr.clear(); cegap.clear(); wrong = over = pixels = 0; hs0 = vs0 = hf = hb0 = hb1 = lastce = -1; nd = nl = 0; started = false; }
static void tick()
{
	t->clk = 0; t->eval();
	if (t->ce_pix && !oce) {         // the framework takes a pixel
		if (lastce >= 0) cegap[now - lastce]++; lastce = now;
		bool hb = t->hblank, vb = t->vblank;
		if (!hb && !vb) { int h = 96 + nd, v = 16 + nl; if (t->o_q != ((h * 7 + v * 29 + (h >> 8)) & 255)) wrong += started; nd++; pixels++; }
		if (hb && !fhb && nd) { if (started) dots[nd]++; nd = 0; nl++; }
		if (vb && !fvb) { if (started) lines[nl]++; started = true; nl = 0; nd = 0; }
		fhb = hb; fvb = vb;
	}
	oce = t->ce_pix; bool phb = t->hblank;
	t->clk = 1; t->eval(); now++;
	bool hs = t->hsync, vs = t->vsync, hb = t->hblank, vb = t->vblank;
	if (hs && !ohs) { if (hs0 >= 0) hp[now - hs0]++; hs0 = now; if (hb1 >= 0) gapr[now - hb1]++; }
	if (!hs && ohs) { if (hs0 >= 0) hw[now - hs0]++; hf = now; }
	if (vs && !ovs) { if (vs0 >= 0) vp[now - vs0]++; vs0 = now; }
	if (!vs && ovs && vs0 >= 0) vw[now - vs0]++;
	if (!hb && phb) { hb0 = now; if (hf >= 0) gapl[now - hf]++; }
	if (hb && !phb) { if (hb0 >= 0) shown[now - hb0]++; hb1 = now; }
	over += (hs && !hb) || (vs && !vb); ohs = hs; ovs = vs;
}
static void print(const char *n)
{
	printf("%s\n", n);
	auto p = [](const char *k, M &m) { long c = 0; for (auto &i : m) c += i.second; printf("  %-30s %8ld:", k, c); if (m.size() < 7) for (auto &i : m) printf(" %ld (%ld x)", i.first, i.second); else printf(" %ld to %ld", m.begin()->first, m.rbegin()->first); printf("\n"); };
	p("line pulse length", hw); p("line pulse to line pulse", hp); p("picture pulse length", vw); p("picture pulse to picture pulse", vp); p("pixels in a line", dots); p("length of these pixels", shown);
	p("lines in a picture", lines); p("line pulse to first pixel", gapl); p("last pixel to line pulse", gapr); p("ce_pix to ce_pix", cegap);
	printf("  pixels %ld, with a wrong colour %ld; clocks with sync while pixels are shown %ld\n", pixels, wrong, over);
}
int main(int argc, char **argv)
{
	t = new Vsync_top; int rate = atoi(argv[1]), m = atoi(argv[2]); char s[100]; const long F = 448 * 256 * 8;
	if (rate < 2) {
		t->orig = rate; t->shorter = m; M a[10]; long w = 0, o = 0, px = 0; M *all[] = {&hw, &hp, &vw, &vp, &dots, &shown, &lines, &gapl, &gapr, &cegap};
		for (int k = 0; k < 256; k++) {
			t->h_adj = k & 15; t->v_adj = k >> 4; for (long i = 0; i < F + F / 4; i++) tick();
			clear(); for (long i = 0; i < 3 * F + F / 2; i++) tick();
			for (int j = 0; j < 10; j++) for (auto &i : *all[j]) a[j][i.first] += i.second; w += wrong; o += over; px += pixels;
		}
		for (int j = 0; j < 10; j++) *all[j] = a[j]; wrong = w; over = o; pixels = px;
		sprintf(s, "%s, shorter %d, all 256 positions", rate ? "14.9 kHz" : "15.7 kHz", m); print(s);
	} else {
		std::mt19937 r(7 + m); clear();
		for (int i = 0; i < 1000; i++) { for (long k = r() % 1500000; k > 0; k--) tick(); t->h_adj = r() & 15; t->v_adj = r() & 15; t->shorter = r() % 3; if (!(r() % 3)) t->orig = !t->orig; }
		print("1000 changes of positions, picture length and line rate at random moments");
	}
}
