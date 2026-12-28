// Shorter Picture without the game: see short_top.sv. Measured at the output of the framework, in clocks of 25 ns.
//   short_tb all <part> <parts>         every H and V Position in the three sizes, two pictures each, in random order
//   short_tb random <pictures> <seed>   size, H and V Position change at random moments, about twice in a picture
//   short_tb off <pictures> <seed>      size 0, H and V change: all signals against the core without short_picture
#include "Vshort_top.h"
#include "verilated.h"
#include <algorithm>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <map>
#include <random>
#include <vector>
typedef std::map<long, long> Hist;
static void show(const char *what, const Hist &h) {
	long n = 0; int k = 0; for (auto &x : h) n += x.second;
	if (!n) { printf("%s: none\n", what); return; }
	printf("%s: %ld measured, shortest %ld, longest %ld;", what, n, h.begin()->first, h.rbegin()->first);
	for (auto &x : h) { if (k++ == 24) { printf(" ..."); break; } printf(" %ldx%ld", x.first, x.second); }
	printf("\n");
}
int main(int argc, char **argv)
{
	const bool all = !strcmp(argv[1], "all"), off = !strcmp(argv[1], "off"); long a = atol(argv[2]), b = atol(argv[3]);
	std::mt19937 rnd(all ? 1 : b); auto *t = new Vshort_top;
	struct Set { int s, h, v; }; std::vector<Set> list;
	if (all) {
		for (int s = 0; s < 3; s++) for (int h = 0; h < 16; h++) for (int v = 0; v < 16; v++) list.push_back({s, h, v});
		std::shuffle(list.begin(), list.end(), rnd); std::vector<Set> part; for (size_t i = a; i < list.size(); i += b) part.push_back(list[i]); list = part;
	}
	const long PIC = 320 * 264 * 8, pics = all ? 2 * (long)list.size() + 3 : a;
	Hist hper, hwid, vper, vwid, hcount, vcount, dotw[3], len[3], place[3][16];
	long clk = 0, p = 0, hr = 0, vr = 0, hn = 0, vn = 0, vlines = 0, dots = 0, bad = 0, lines = 0, badl = 0, pictures = 0, badp = 0, over = 0, light = 0, unlike = 0, asked = 0, taken = 0, uneven = 0;
	long start = 0, lastce = 0, lastw = 0, change = PIC / 3; int x = 0, y = 0; bool hs = 0, vs = 0, de = 0, nvb = 0; Set cur = {0, 0, 0}, was = {0, 0, 0}, set = {0, 0, 0}; unsigned char now = 1, shown = 1;
	t->pic = 1;
	while (p < pics) {
		t->clk = 0; t->eval(); t->clk = 1; t->eval(); clk++;
		if (t->ce && t->v == 0 && t->h == 0) t->pic = ++now;               // a new test picture from line 0 on
		if (all) { if (t->ce && t->v == 100 && t->h == 5 && p >= 2 && !(p & 1) && (size_t)(p - 2) / 2 < list.size()) set = list[(p - 2) / 2]; }
		else if (clk == change) {
			if (!off && rnd() % 3) set.s = rnd() % 3;
			if (rnd() % 3) set.h = rnd() & 15;
			if (rnd() % 3) set.v = rnd() & 15;
			asked++; change = clk + 1 + rnd() % PIC;
		}
		t->want = set.s; t->h_adj = set.h; t->v_adj = set.v;
		if (off && p >= 1 && ((t->p_ce ^ t->p_ce >> 1 | t->p_hb ^ t->p_hb >> 1 | t->p_vb ^ t->p_vb >> 1 | t->p_hs ^ t->p_hs >> 1 | t->p_vs ^ t->p_vs >> 1 |
			t->g_ce ^ t->g_ce >> 1 | t->g_de ^ t->g_de >> 1 | t->g_hs ^ t->g_hs >> 1 | t->g_vs ^ t->g_vs >> 1) & 1 || (t->p_rgb >> 24) != (t->p_rgb & 0xffffff) || (t->g_rgb >> 24) != (t->g_rgb & 0xffffff))) unlike++;
		bool nhs = t->g_hs & 1, nvs = t->g_vs & 1, nde = t->g_de & 1; unsigned rgb = t->g_rgb & 0xffffff; int s = t->size;
		if (nhs && !hs) { if (p >= 2) hper[clk - hr]++; hr = clk; hn++; vlines++; }
		if (!nhs && hs && p >= 2) hwid[clk - hr]++;
		if (nvs && !vs) { if (p >= 2) vper[vlines]++; vlines = 0; vr = clk; vn++; }
		if (!nvs && vs && p >= 2) vwid[clk - vr]++;
		if (nde && (nhs || nvs)) over++;
		if (!nde && rgb) light++;
		if (nde && !de) { start = clk; x = 0; lastw = 0; if (!y) shown = rgb >> 16; if (p >= 2) place[s][cur.h][clk - hr]++; }
		if (!nde && de) { if (p >= 1) { lines++; if (x != 256) badl++; } if (p >= 2) len[s][clk - start]++; y++; }
		// The dot is there from the clock after CE_PIXEL on. The next CE_PIXEL ends it.
		if ((t->g_ce & 1) && nde) {
			unsigned want = (unsigned)shown << 16 | (y + 8) << 8 | x; if (p >= 1) { dots++; if (rgb != want) bad++; }
			long w = x ? clk - lastce : 0; if (w) { if (p >= 2) dotw[s][w]++; if (s == 1 && lastw && w + lastw != 15) uneven++; } lastw = w; x++;
		}
		if (t->g_ce & 1) lastce = clk;
		if (t->ce && t->v == 217 && t->h == 306) {                          // new settings have been taken, in one of two places
			cur = set; if (cur.s != was.s || cur.h != was.h || cur.v != was.v) taken++; was = cur;
			if (p >= 1) { pictures++; if (y != 208 || shown != now) badp++; } y = 0;
			if (p >= 2) { hcount[hn]++; vcount[vn]++; } hn = vn = 0; p++;
		}
		hs = nhs; vs = nvs; de = nde;
	}
	printf("%s %ld %ld: %ld pictures, settings changed %ld times, taken in %ld pictures\n", argv[1], a, b, p, asked, taken);
	printf("%ld dots in %ld lines; wrong dots %ld, lines without 256 dots %ld, pictures without 208 lines or of the wrong moment %ld, clocks with picture and sync pulse together %ld, light in the dark part %ld\n", dots, lines, bad, badl, badp, over, light);
	if (off) printf("clocks in which a signal is not the one of the core without short_picture: %ld of %ld\n", unlike, clk);
	show("line pulse to line pulse (2560)", hper); show("line pulse (192)", hwid); show("lines from picture pulse to picture pulse (264)", vper); show("picture pulse (7680)", vwid);
	show("line pulses in a picture (264)", hcount); show("picture pulses in a picture (1)", vcount);
	const char *name[3] = {"Off", "6 %", "12 %"};
	for (int s = 0; s < 3; s++) if (len[s].size()) {
		printf("%s ", name[s]); show("clocks of a line's picture", len[s]); printf("%s ", name[s]); show("clocks of a dot", dotw[s]);
		if (all) { printf("%s clocks from line pulse to picture, H Position -8 to 7:", name[s]); for (int h = 8; h < 24; h++) { for (auto &q : place[s][h & 15]) if (q.second > 100) printf(" %ld", q.first); printf(";"); } printf("\n"); }
	}
	printf("pairs of dots with 6 %% that don't have 15 clocks: %ld\n", uneven);
	return bad || badl || badp || over || light || unlike;
}
