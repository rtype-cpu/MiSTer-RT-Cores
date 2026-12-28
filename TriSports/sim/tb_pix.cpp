// tb_pix: random background, tiles and colours; the picture is read just before the clock edge at which ce_pix is high (as the MiSTer video stage does),
// both at the output of video.sv and behind video_mixer, and every pixel is compared with a picture worked out here.
// tb_pix jumps|all <mode> <shorter, 3: changed too> <count> <seed>: positions changed at random moments, or every position; each pulse and period judged
#include "Vsync_top.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <map>
#include <vector>
using namespace std;
typedef unsigned char u8; typedef unsigned u32;
Vsync_top *t; long n = 0;	// n: clocks of clk2, 80 MHz
void lo() { t->clk2 = 0; if (n & 1) t->clk = 0; t->eval(); }
void hi() { t->clk2 = 1; if (!(n & 1)) t->clk = 1; t->eval(); n++; }
void step() { lo(); hi(); }
void clk() { step(); step(); }
const int DE[4] = {4096, 3840, 3584, 3584};
// what = 0: <cnt> changes at random moments, half of them aimed at the sync pulses. what = 1: every H and V Position in turn, two frames each
int jumps(int what, int mode, int sh, int cnt, int seed) {
	t->progressive = mode; t->shorter = sh; srand(seed); for (int i = 0; i < 3000000; i++) clk();
	bool ph = t->hs, pv = t->vs, pd = t->de; long hs0 = -1, vs0 = -1, d0 = -1; int dl = 0; long hsn = 0, vsn = 0, badhp = 0, badhw = 0, badvw = 0, badl = 0, badd = 0, in = 0, inh = 0, inv = 0, shn = 0; long mn = 1e9, mx = 0; map<long,long> vp, off;
	map<int,long> len; auto watch = [&] {	// one clock of clk2, nothing goes by unseen
		step(); bool h = t->hs, v = t->vs, d = t->de;
		if (h && !ph) { if (hs0 >= 0) { long p = n - hs0; hsn++; if (p < mn) mn = p; if (p > mx) mx = p; if (p != 5120) badhp++; } hs0 = n; if (d0 >= 0) off[n - d0]++; }
		if (!h && ph && hs0 >= 0 && n - hs0 != 376) badhw++;
		if (v && !pv) { if (vs0 >= 0) { vp[n - vs0]++; if (dl != 240) badl++; } dl = 0; vs0 = n; vsn++; }
		if (!v && pv && vs0 >= 0 && (n - vs0 < 15360 - 160 || n - vs0 > 15360 + 160)) badvw++;
		if (d && !pd) d0 = n; if (!d && pd) { dl++; int l = n - d0; if (d0 >= 0) { len[l]++; int k = 0; for (int q = 0; q < 3; q++) k |= (sh == q || (sh == 3 && !what)) && abs(l - DE[q]) <= 4; badd += !k; } } if (d && (h || v)) in++;
		ph = h; pv = v; pd = d;
	};
	n &= 1; int total = what ? 192 : cnt; int want = sh;
	for (int i = 0; i < total; i++) {
		long w;
		if (what) { t->h_adj = i % 16; int v = i / 16; t->v_adj = v < 8 ? v : v + 4; w = 2 * 2688000; }
		else {
			if (i & 1) { bool y = rand() & 1; for (long k = 0; k < 3000000 && !(y ? t->vs : t->hs); k++) { watch(); watch(); } for (int k = rand() % (y ? 7000 : 90); k > 0; k--) { watch(); watch(); } }
			if (t->hs) inh++; if (t->vs) inv++;
			if (rand() & 1) { if (rand() & 1) t->h_adj = (t->h_adj + (rand() & 1 ? 1 : 15)) & 15; else t->v_adj = (t->v_adj + (rand() & 1 ? 1 : 15)) & 15; } else { t->h_adj = rand() & 15; t->v_adj = rand() & 15; }
			if (((signed char)(t->v_adj << 4) >> 4) < -4) t->v_adj ^= 4;
			if (sh == 3 && !(rand() & 3)) { t->shorter = want = rand() % 3; shn++; }
			w = i % 4 == 0 ? rand() % 6000 : rand() % 3000000;
		}
		for (long k = 0; k < w || (n & 1); k++) watch();
	}
	printf("%s, %s, shorter %d, seed %d: %d settings, %ld with Shorter Picture too, %ld in a line pulse, %ld in a picture pulse; %ld hsyncs, %ld vsyncs\n line of another length (a moved position) %ld, %.2f to %.2f us; hsync not 4.7 us %ld; vsync not three lines %ld; pictures without 240 lines %ld; picture lines of a wrong length %ld; sync inside picture %ld\n between vsyncs:", what ? "all positions" : "random changes", mode ? "no interlace" : "interlaced", sh, seed, total, shn, inh, inv, hsn, vsn, badhp, mn / 80., mx / 80., badhw, badvw, badl, badd, in);
	long a = 1e9, b = 0; for (auto &e : vp) { if (e.first < a) a = e.first; if (e.first > b) b = e.first; } printf(" %.2f to %.2f Hz; picture begins %.2f to %.2f us before hsync\n", 8e7 / b, 8e7 / a, off.begin()->first / 80., off.rbegin()->first / 80.);
	bool f = badhw || badvw || badl || badd || in || !vsn; printf(" picture lines, clocks of 12.5 ns:"); for (auto &e : len) printf(" %d (%ld)", e.first, e.second); puts(f ? "\nFAIL" : "\nPASS"); return f;
}
int main(int c, char **v) {
	t = new Vsync_top;
	t->rst = 1; for (int i = 0; i < 10; i++) clk(); t->rst = 0;
	if (c > 5) return jumps(!strcmp(v[1], "all"), atoi(v[2]), atoi(v[3]), atoi(v[4]), atoi(v[5]));
	for (int i = 0; i < 768; i++) { t->gw = 1; t->gwa = i; t->gwd = (i & 255) ^ (i >> 8 == 0 ? 0x5a : i >> 8 == 1 ? 0xc3 : 0xff); clk(); } t->gw = 0;
	srand(7); static u8 rom[0x20000], bg[0x800]; static u32 pal[64];
	auto lev = [](int x) { return x << 5 | x << 2 | x >> 1; };
	for (int i = 0; i < 0x20000; i++) { rom[i] = rand() >> 5; t->ld_we = 1; t->ld_a = i; t->ld_d = rom[i]; clk(); } t->ld_we = 0;
	for (int i = 0; i < 0x800; i++) { bg[i] = rand() >> 5; t->we_bg = 1; t->a = i; t->din = bg[i]; clk(); } t->we_bg = 0;
	for (int i = 0; i < 64; i++) { int d = (i * 7 + 1) * 5 & 511; pal[i] = lev(d >> 6) << 16 | lev(d & 7) << 8 | lev(d >> 3 & 7); t->we_pal = 1; t->a = i; t->din = d; clk(); } t->we_pal = 0;
	int fail = 0;
	for (int q = 0; q < 24; q++) { int m = q & 3, sho = q / 4 % 3; bool gam = q >= 12;
		t->shorter = sho; t->gamma = gam; t->progressive = m & 1; t->flip = m >> 1 & 1; for (int i = 0; i < 2900000; i++) clk();
		for (int s = gam; s < 2; s++) {	// 0: output of video.sv, 1: behind video_mixer
			vector<vector<u32>> img; vector<u32> ln; bool started = 0, seen = 0; int pics = 0, wrong = 0, shape = 0, first = 0, lastc = 0, sh[5] = {}; bool pvb = 1, pde = 0; long quiet = 0;
			while (pics < 4) {
				lo();			// the values as they stand before the rising edge
				bool e = s ? t->ce : t->ce_pix, de = s ? t->de : !(t->hb | t->vb); u32 px = s ? t->vga : t->rgb;
				if (e) {
					if (de) { ln.push_back(px); quiet = 0; } else { quiet++; if (pde) { if (seen) img.push_back(ln); ln.clear(); } }
					if (!de && quiet == 2000) {
						if (seen) { pics++; if (img.size() != 240) shape++;
							for (int y = 0; y < (int)img.size() && y < 240; y++) { if (img[y].size() != 512) shape++;
								for (int x = 0; x < (int)img[y].size() && x < 512; x++) for (int k = -2; k <= 2; k++) { int xx = x + k; if (xx < 0 || xx > 511) continue;
									int dx = m >> 1 ? 511 - xx : xx, dy = m >> 1 ? 239 - y : y, w = (dy >> 3) * 32 + (dx >> 4); int cell = bg[w * 2 + 1] << 8 | bg[w * 2];
									int tx = (dx >> 1 & 7) ^ (cell >> 10 & 1 ? 7 : 0), ty = (dy & 7) ^ (cell >> 11 & 1 ? 7 : 0); int ta = (cell >> 14) << 14 | (cell & 1023) << 4 | ty << 1 | tx >> 2, sf = 6 - (tx & 3) * 2;
									int p = (~rom[0x10000 + ta] >> sf & 3) << 2 | (~rom[ta] >> sf & 3); u32 ex = pal[(~cell >> 12 & 3) << 4 | p]; if (gam) ex ^= 0x5ac3ff;
									if (img[y][x] == ex) sh[k + 2]++; else if (!k) { wrong++; if (x == 0) first++; if (x == 511) lastc++; } } } }
						seen = 1; img.clear(); }
					pde = de;
				}
				hi();
			}
			printf("%s, %s, shorter %d, gamma %d, %s: %d pictures, wrong size %d, wrong pixels %d of %d (first column %d, last column %d); equal when moved by -2..2 dots: %d %d %d %d %d\n", m & 1 ? "no interlace" : "interlaced", m >> 1 ? "turned" : "normal", sho, gam, s ? "behind video_mixer" : "video.sv", pics, shape, wrong, pics * 122880, first, lastc, sh[0], sh[1], sh[2], sh[3], sh[4]);
			fail |= wrong || shape;
		}
	}
	puts(fail ? "FAIL" : "PASS"); return fail;
}
