// tb rom.bin frames outprefix [script=file] [dsw=n] [mame=1] [start=clocks] [nopic=1] [coinraw=1]
// Writes what sim/mame.lua writes: .raw .idx .log .ram, and .s16 (31250 Hz, left and right)
#include "Vtb_top.h"
#include "Vtb_top___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>
#include <string_view>
#include <map>
#include <vector>
#include <unordered_set>
using namespace std;
static Vtb_top *t; static uint64_t cyc = 0;
static inline void tick() { t->cpu_clk = t->cpu_en; t->clk = 1; t->eval(); t->clk = 0; t->cpu_clk = 0; t->eval(); if (!t->paused) cyc++; }
int main(int c, char **v) {
	Verilated::commandArgs(c, v);
	int frames = atoi(v[2]); string out = v[3]; map<string, string> o;
	for (int i = 4; i < c; i++) { string s = v[i]; auto p = s.find('='); o[s.substr(0, p)] = s.substr(p + 1); }
	auto num = [&](const char *k, int d) { return o.count(k) ? (int)strtol(o[k].c_str(), 0, 0) : d; };
	map<int, vector<pair<string, int>>> scr;
	if (o.count("script")) { FILE *f = fopen(o["script"].c_str(), "r"); if (!f) { puts("no script"); return 1; } char l[200], n[20], x[20]; int fr;
		while (fgets(l, 200, f)) if (sscanf(l, "%d %19s %19s", &fr, n, x) == 3) scr[fr].push_back({n, (int)strtol(x, 0, 0)}); fclose(f); }
	t = new Vtb_top; auto *r = t->rootp;
	t->reset = 1; t->dsw = num("dsw", 0xf7); t->as_mame = num("mame", 0);
#ifdef CTL
	t->h_adj = num("hpos", 0); t->v_adj = num("vpos", 0); t->shorter = num("shorter", 0); t->joy0 = t->joy1 = 0; t->ana0 = t->ana1 = 0; t->mouse = 0; t->stick_speed = num("stick", 0); t->ball_speed = num("ball", 0); int mdx = 0, mdy = 0, mb = 0, mt = 0;
#else
	t->in1 = t->in2 = 63;
#endif
	FILE *f = fopen(v[1], "rb"); int ch, ad = 0;
#ifdef CHIP
	// lock=n: the PLL locks after n clocks; flap=1: it is lost again for a short time
	t->locked = 0; for (int i = 0; i < num("lock", 5000); i++) tick(); t->locked = 1;
	if (num("flap", 0)) { for (int i = 0; i < 9000; i++) tick(); t->locked = 0; for (int i = 0; i < 700; i++) tick(); t->locked = 1; }
#else
	for (int i = 0; i < 40000; i++) tick();
#endif
	while ((ch = fgetc(f)) != EOF) { while (t->ioctl_wait) tick(); t->ioctl_wr = 1; t->ioctl_addr = ad++; t->ioctl_dout = ch; tick(); t->ioctl_wr = 0; tick(); }
	fclose(f); for (int i = 0; i < 200; i++) tick();
#ifdef CHIP
	{	// every byte of the file against the memories of the board
#define N(x) r->tb_top__DOT__mem__DOT__board__DOT__##x##__DOT__mem
		FILE *q = fopen(v[1], "rb"); long i = 0, nb = 0, wrong = 0; int k; while (t->ioctl_wait) tick(); for (int j = 0; j < 100; j++) tick();
		while ((k = fgetc(q)) != EOF) { int g = -1;
			if (i < 0x10000) g = N(rom)[i]; else if (i < 0x10200) g = N(prom_hi)[i & 511]; else if (i < 0x10400) g = N(prom_lo)[i & 511]; else if (i < 0x10800) g = -1; else if (i < 0x11000) g = N(nvram)[i & 2047];
			else { uint32_t b = i - 0x11000; bool p = b >> 19; uint32_t w = p ? ((b >> 19 & 1) ^ 1) << 19 | (b & 0x7ffff) : (b >> 5 & 4095) << 7 | (b >> 4 & 1) << 6 | (b & 7) << 3 | (b >> 3 & 1) << 2 | (b >> 17 & 3);
				uint32_t ad = (p ? 1u << 21 : 0) | (w >> 10) << 9 | (w >> 1 & 511); g = r->tb_top__DOT__chip__DOT__mem[ad]; g = w & 1 ? g >> 8 & 255 : g & 255; }
			if (g >= 0) { nb++; if (g != k && wrong++ < 5) printf("load: %06lx is %02x, file %02x\n", i, g, k); } i++; }
		fclose(q); printf("loaded %ld bytes, compared %ld, wrong %ld\n", i, nb, wrong); }
#endif
	if (o.count("nvin")) { FILE *q = fopen(o["nvin"].c_str(), "rb"); if (!q) { puts("no nvin"); return 1; } for (int i = 0; i < 2048; i++) { t->ioctl_addr = i; t->ioctl_dout = fgetc(q); t->nv_wr = 1; tick(); t->nv_wr = 0; tick(); } fclose(q); }
	// the first picture ends 'start' clocks after the processor starts
	int start = num("start", 834780), len = 512 * 272 * 6;
	while (!t->frame) tick();
	for (int i = 0; i < len - start; i++) tick();
	t->reset = 0; cyc = 0;
	FILE *raw = fopen((out + ".raw").c_str(), "wb"), *idx = fopen((out + ".idx").c_str(), "w"), *log = fopen((out + ".log").c_str(), "w"),
		*ram = fopen((out + ".ram").c_str(), "wb"), *snd = fopen((out + ".s16").c_str(), "wb");
	vector<uint32_t> pic(384 * 240), last; size_t px = 0; int fr = 0, pics = 0, over = 0, overf = 0, sizes = 0; bool nopic = num("nopic", 0), log_all = !num("nolog", 0);
	int bx[4] = {0}, vel[4] = {0};
	bool raw_ball = t->as_mame || num("rawball", 0); int maxstep = 0;
	uint64_t pr = num("pauses", 0); long pw = 5000000, np = 0, hf = 0;
	// moves=seed: H and V Position get a new value at any moment, about 1000 times in 2500 pictures; every sync pulse is measured
	uint64_t mv = num("moves", 0); long mvw = 3000000, nmv = 0, hl = 0, hp = 0, vl = 0, vp = 0, hs_n = 0, vs_n = 0, hbad = 0, hpbad = 0, vbad = 0, vpbad = 0, lines = 0, hmin = 1 << 30, hmax = 0, lmin = 1 << 30, lmax = 0; bool ohs = 0, ovs = 0;
	long nd = 0, ln = 0, act = 0, first = 0, dbad = 0, abad = 0, obad = 0, gap = 0, gmin = 99, gmax = 0, lnc[3] = {0}, sbad = 0, moden = 0, cbad = 0, nce = 0; bool ohb = 1; int oce = 0;
#ifdef RST
	vector<uint8_t> file; { FILE *q = fopen(v[1], "rb"); int k; while ((k = fgetc(q)) != EOF) file.push_back(k); fclose(q); if (num("brk", 0)) file[num("brk", 0)] ^= 1; }
	uint64_t zz = num("seed", 1) * 0x9E3779B97F4A7C15ull | 1; auto rz = [&](uint32_t n) { zz ^= zz << 13; zz ^= zz >> 7; zz ^= zz << 17; return (long)((zz >> 20) % n); };
	vector<uint32_t> last_pic(384 * 240); unordered_set<size_t> known; long rr = 0, rwait = 0, words = 0, wbad = 0, badfirst = 0, kinds[2] = {0}, up = 0, fail = 0; int rst = 0, kind = 0, helper = 0, upat = 0, good = 0, other = 0, upmin = 9999, upmax = 0; bool fresh = false;
#endif
#ifdef RST
	int press = 0, asked = 0, page = 0, upstart = 0; int atfr = 0, atpc = 0, atwr = 0; long plen = 0, atlen = 0;
	auto dump = [&](string e) { FILE *q = fopen((out + e + ".ppm").c_str(), "wb"); fprintf(q, "P6 384 240 255\n"); for (auto x : last_pic) { fputc(x >> 16, q); fputc(x >> 8, q); fputc(x, q); } fclose(q);
		q = fopen((out + e + ".nv").c_str(), "wb"); for (int i = 0; i < 2048; i++) fputc(r->tb_top__DOT__mem__DOT__board__DOT__nvram__DOT__mem[i], q); fclose(q); };
#endif
	int inpause = 0;
	int every = num("every", 1);      // only each nth picture is written
	uint64_t nvc = 0, req4 = 0, lost4 = 0, wait4 = 0, max4 = 0;
	while (fr < frames) {
		tick(); if (t->nv_changed) nvc++;
		// random pauses: asked for at any moment, for up to 8 pictures; the game must not notice them
		if (pr && fr > 60 && --pw <= 0) { t->pause = !t->pause; pr = pr * 6364136223846793005ULL + 1442695040888963407ULL; pw = (pr >> 33) % (t->pause ? 6600000 : 12000000); if (t->pause) { np++; if (np == num("long", 0)) pw = 530000000; } }
#ifdef CTL
		if (mv && fr > 60) {
			if (--mvw <= 0) { mv = mv * 6364136223846793005ULL + 1442695040888963407ULL; mvw = (mv >> 33) % 4100000; int w = mv >> 30 & 3; if (w == 0 && num("sizes", 1)) { t->shorter = mv >> 50 & 3; moden++; } else if (w == 1) t->v_adj = mv >> 50 & 15; else t->h_adj = mv >> 50 & 15; nmv++; }
			hp++; vp++; if (t->hsync) hl++; if (t->vsync) vl++;
			if (t->hsync && !ohs) { if (hs_n++) { if (hp < 512 * 6 - 12 || hp > 512 * 6 + 12) hpbad++; hmin = min(hmin, hp); hmax = max(hmax, hp); } hp = 0; lines++; }
			if (!t->hsync && ohs) { if (hs_n > 1 && hl != 38 * 6) hbad++; hl = 0; }
			if (t->vsync && !ovs) { if (vs_n++) { if (lines < 271 || lines > 273) vpbad++; lmin = min(lmin, lines); lmax = max(lmax, lines); } lines = 0; }
			if (!t->vsync && ovs) { if (vs_n > 1 && vl != 3 * 512 * 6) vbad++; vl = 0; }
			// dots: each line of the picture has 384 of them in 2304, 2160 or 2016 clocks, in the middle of the same place; no sync meanwhile
			gap++; if (t->ce_pix) { if (oce) cbad++; if (!t->hblank && nd) { gmin = min(gmin, gap); gmax = max(gmax, gap); } gap = 0; nce++; } oce = t->ce_pix;
			if (!t->hblank) { act++; if (t->ce_pix) nd++; if (t->hsync) obad++; }
			if (ohb && !t->hblank) first = hp;
			if (!ohb && t->hblank && hs_n > 1 && !t->vblank) { int i = act == 2304 ? 0 : act == 2160 ? 1 : act == 2016 ? 2 : -1; if (nd != 384) dbad++; if (i < 0) abad++; else { lnc[i]++; int mid = first * 2 + act, want = (512 - 412 + 192 + 2 * (int)((t->rootp->tb_top__DOT__mem__DOT__board__DOT__h_now ^ 8) - 8)) * 12; if (mid != want && sbad++ < 5) printf("middle: frame %d line %ld at %ld, first %ld act %ld mid %d want %d h_now %d\n", fr, lines, hp, first, act, mid, want, (int)t->rootp->tb_top__DOT__mem__DOT__board__DOT__h_now); } }
			if (t->hblank) { act = 0; nd = 0; }
			ohb = t->hblank;
			ohs = t->hsync; ovs = t->vsync;
		}
#endif
#ifdef CTL
		if (o.count("coins")) { // presses of 0.02 to 2 s in real time, also while the game is paused; random slot, pad and gap
			static uint64_t z = num("coins", 1) * 0x9E3779B97F4A7C15ull | 1; static const double len[8] = {0.02, 0.03, 0.05, 0.1, 0.25, 0.5, 1, 2}; static int k = 0; static long w = 0; static bool on = false; static int last = 0;
			auto rz = [&](uint32_t n) { z ^= z << 13; z ^= z >> 7; z ^= z << 17; return (long)((z >> 20) % n); };
			if (fr > 100 && k < 8 && --w <= 0) { if (!on) { int b = rz(4); (b & 2 ? t->joy1 : t->joy0) = b & 1 ? 0x400 : 0x200; int i = (k * 3 + num("coins", 1)) & 7; w = len[i] * 48e6; if (t->paused) inpause++; } else { t->joy0 = t->joy1 = 0; w = 2400000 + rz(40000000); k++; } on = !on; }
			(void)last; }
#endif
		if (t->paused) { if (t->frame) { px = 0; hf++; } continue; }
#ifdef RST
#define B(x) r->tb_top__DOT__mem__DOT__board__DOT__##x
		{	// every byte the processor takes from the ROM; the last clock of the read counts
			static bool was = false; static uint32_t ad = 0; static uint8_t val = 0;
			if (B(cpu_ce)) { bool now = B(rd) && !t->reset && !(B(a) >> 15);
				if (was && !t->reset && (!now || B(a) != (ad & 0xffff))) { words++; if (val != file[ad >> 16]) { if (wbad++ < 10) printf("wrong byte at %04x: %02x, ROM %02x, picture %d\n", ad & 0xffff, val, file[ad >> 16], fr); }
					if (fresh) { if (ad & 0xffff) { badfirst++; printf("first read after reset at %04x\n", ad & 0xffff); } fresh = false; } }
				was = now; if (now) { ad = B(a) | (uint32_t)((B(a) >> 14 & 1) ? (B(misc) >> 4 & 3) << 14 | (B(a) & 0x3fff) : B(a)) << 16; val = B(din); } }
			if (t->reset) was = false;
			if (rr) { // rst: 0 waits for the moment, 1 reset held, 2 coming up
				if (rst == 0 && --rwait <= 0) { atfr = fr; atpc = B(a); atwr = t->wr; atlen = plen; if (kind && !helper) dump(".at" + to_string(kinds[1]) ); t->reset = 1; fresh = true; rst = 1; rwait = rz(2) ? 1 + rz(40) : 100 + rz(200000); if (helper == 0) kinds[kind]++; }
				else if (rst == 1 && --rwait <= 0) { t->reset = 0; upat = fr; good = other = 0; if (helper) { helper = 0; rst = 0; rwait = plen = rz(60 * len); } else rst = 2; }
			}
		}
#endif
		if (t->ce_pix && !t->hblank && !t->vblank) { if (px < pic.size()) { uint32_t q = t->rgb, R = q >> 10 & 31, G = q >> 5 & 31, B = q & 31; auto e = [](uint32_t x) { return x << 3 | x >> 2; }; pic[px] = e(R) << 16 | e(G) << 8 | e(B); } px++; }
		if (t->over) { over++; if (overf != fr) overf = fr; }
		if (t->snd_tick) { short s[2] = {(short)t->left, (short)t->right}; fwrite(s, 2, 2, snd); }
		if (t->wr && log_all) { int a = t->wa; const char *k = a >= 0xc000 && a < 0xe000 ? "snd" : a >= 0xe300 && a < 0xe400 || a == 0xe800 ? "ctl" : a == 0xf000 ? "msc" : a == 0xf800 ? "out" : 0;
			if (k) fprintf(log, "%llu %s %04x %02x\n", (unsigned long long)cyc / 3, k, a, t->wd); }
		if (log_all) { static int o1 = 63, o2 = 63; if (t->in1 != o1 || t->in2 != o2) { o1 = t->in1; o2 = t->in2; fprintf(log, "%llu inp %04x %02x\n", (unsigned long long)cyc / 3, o1, o2); } }
#ifdef CTL
		// interrupts: requests, those that came while the last one still waited, and the longest wait in processor clocks
		if (log_all) { static bool o4 = 0, tk = 0; static uint64_t at = 0; bool n4 = r->tb_top__DOT__mem__DOT__board__DOT__irq_4, k = r->tb_top__DOT__mem__DOT__board__DOT__tick4;
			if (k && !tk) { req4++; if (n4) lost4++; else at = cyc; } if (o4 && !n4) { uint64_t w = (cyc - at) / 12; wait4 += w; if (w > max4) max4 = w; } o4 = n4; tk = k; }
#endif
#ifdef RST
		if (t->frame && px == pic.size()) {
			last_pic = pic; if (fr == 399) dump(".ref");
			size_t h = hash<string_view>()(string_view((char *)pic.data(), pic.size() * 4)); bool flat = true; for (auto q : pic) if (q != pic[0]) { flat = false; break; }
			if (fr < 400) { if (fr >= 70 && !flat) known.insert(h); }
			else if (fr == 400) { rr = num("rrst", 15); rwait = rz(80 * len); printf("known pictures %zu\n", known.size()); }
			else if (rst == 2) {
				if (!known.count(h)) { good = 0; other++; } else if (other >= 10) good++;      // the old picture may stay for a while
				if (good == 5) { if (asked) upstart++; else up++; if (!asked) { int n = fr - upat; upmin = min(upmin, n); upmax = max(upmax, n); } }
				if (press && !--press) t->in1 = 63;
				if (good < 5 && fr - upat > 300 && !asked) { asked = 1; page++; dump(".page" + to_string(kinds[0] + kinds[1])); printf("reset %ld (kind %d) in picture %d, processor at %04x, reset %ld clocks after the one before: error page, Start pressed\n", kinds[0] + kinds[1], kind, atfr, atpc, atlen); t->in1 = 0x3b; press = 10; upat = fr; good = other = 0; }
				else if (good == 5 || fr - upat > 300) { asked = 0; if (good < 5) { printf("reset %ld (kind %d) in picture %d, processor at %04x writing %d, reset %ld clocks after the one before: not up even with Start\n", kinds[0] + kinds[1], kind, atfr, atpc, atwr, atlen); dump(".fail" + to_string(kinds[0] + kinds[1])); fail++; }
					if (!--rr) { frames = fr + 2; rst = 9; } else { kind ^= 1; helper = kind; rst = 0; rwait = rz(80 * len); } }
			}
		}
#endif
		if (t->frame) {
			if (px != pic.size() && fr) sizes++;
			px = 0;
			if (every > 1 && fr % every) fprintf(idx, "%d\n", pics - 1); else if (!nopic) { if (pic != last) { fwrite(pic.data(), 4, pic.size(), raw); last = pic; pics++; } fprintf(idx, "%d\n", pics - 1); }
			fprintf(log, "%llu frame %04x 00\n", (unsigned long long)cyc / 3, fr);
#define M(x) r->tb_top__DOT__mem__DOT__board__DOT__##x##__DOT__mem
			uint8_t b[0x2b00]; int n = 0;
			for (int i = 0; i < 0x800; i++) b[n++] = M(nvram)[i];
			for (int i = 0; i < 0x1000; i++) b[n++] = M(video__DOT__ram_lo)[i];
			for (int i = 0; i < 0x1000; i++) b[n++] = M(video__DOT__ram_hi)[i];
			for (int i = 0; i < 0x200; i++) b[n++] = M(video__DOT__ram_y)[i];
			for (int i = 0; i < 0x100; i++) b[n++] = M(video__DOT__ram_s)[i];
			fwrite(b, 1, n, ram);
			fr++;
			for (int i = 0; i < 4; i++) bx[i] += vel[i];
#ifdef CTL
			// j1, j2: pad buttons; a1, a2: analog stick; mx, my, mb: mouse movement for each picture (my: down positive) and buttons
			for (auto &s : scr[fr]) { auto &k = s.first; int x = s.second; if (k == "j1") t->joy0 = x; else if (k == "j2") t->joy1 = x; else if (k == "a1") t->ana0 = x; else if (k == "a2") t->ana1 = x;
				else if (k == "mx") mdx = x; else if (k == "my") mdy = x; else if (k == "mb") mb = x; else if (k == "dsw") t->dsw = x; }
			if (mdx || mdy || mb != (int)(t->mouse & 7)) { mt ^= 1; int dy = -mdy; t->mouse = mt << 24 | (dy & 255) << 16 | (mdx & 255) << 8 | (dy < 0) << 5 | (mdx < 0) << 4 | mb; }
#else
			for (auto &s : scr[fr]) { if (s.first == "p1") t->in1 = s.second; else if (s.first == "p2") t->in2 = s.second; else if (s.first == "dsw") t->dsw = s.second;
				else if (s.first == "bx") vel[0] = s.second; else if (s.first == "by") vel[1] = s.second; else if (s.first == "cx") vel[2] = s.second; else if (s.first == "cy") vel[3] = s.second;
				else { int a = strtol(s.first.c_str(), 0, 16); if (a >> 11 == 16) M(nvram)[a & 0x7ff] = s.second; } }
			t->x1 = bx[0]; t->y1 = bx[1]; t->x2 = bx[2]; t->y2 = bx[3];
#endif
		}
	}
	if (o.count("nvout")) { FILE *q = fopen(o["nvout"].c_str(), "wb"); t->pause = 1; for (int i = 0; i < 2048; i++) { t->ioctl_addr = i; for (int k = 0; k < 6; k++) tick(); fputc(t->nv_q, q); } fclose(q); }
#ifdef CLASH
#define W(x) (unsigned)r->tb_top__DOT__mem__DOT__board__DOT__##x##__DOT__twice
#define C(x) (unsigned)r->tb_top__DOT__mem__DOT__board__DOT__##x##__DOT__clashes
	printf("both ports at one address: sound %u, sprites %u %u, positions %u, scroll %u, battery RAM %u, line buffers %u %u, list %u; both writing: sound %u, line buffers %u %u, battery RAM %u\n", C(sound__DOT__ram), C(video__DOT__ram_lo), C(video__DOT__ram_hi), C(video__DOT__ram_y), C(video__DOT__ram_s), C(nvram), C(video__DOT__line_e), C(video__DOT__line_o), C(video__DOT__hits), W(sound__DOT__ram), W(video__DOT__line_e), W(video__DOT__line_o), W(nvram));
#endif
#ifdef RST
	printf("resets while running %ld, during start-up %ld (after a helper reset each); up %ld, after an error page and Start %d of %d, not up %ld, %d to %d pictures after the reset; first read not at 0000: %ld; ROM bytes read %ld, wrong %ld\n", kinds[0], kinds[1], up, upstart, page, fail, upmin, upmax, badfirst, words, wbad);
#endif
#ifdef CTL
	if (o.count("coins")) printf("8 coins of 0.02 to 2 s, %d of them put in while paused: %d credits\n", inpause, M(nvram)[0x30]);
#endif
	if (mv) printf("position changes %ld; line pulses %ld: wrong length %ld, wrong distance %ld (%ld to %ld clocks); picture pulses %ld: wrong length %ld, wrong distance %ld (%ld to %ld lines)\n", nmv, hs_n, hbad, hpbad, hmin, hmax, vs_n, vbad, vpbad, lmin, lmax);
	if (mv) printf("length changes %ld; lines with dots: %ld normal, %ld 15/16, %ld 7/8; not 384 dots %ld, other length %ld, not in the middle %ld; sync while dots are shown %ld clocks; dots %ld to %ld clocks, ce_pix longer than a clock %ld\n", moden, lnc[0], lnc[1], lnc[2], dbad, abad, sbad, obad, gmin, gmax, cbad);
	if (pr) printf("pauses %ld, pictures stopped %ld\n", np, hf);
	printf("battery RAM changed %llu times\n", (unsigned long long)nvc);
	printf("frames %d, lines not finished %d (last in frame %d), wrong picture sizes %d, memory timing errors %d\n", fr, over, overf, sizes, (int)t->bad);
#ifdef CTL
	printf("4 ms interrupts: %llu, merged with one still waiting %llu, mean wait %llu, longest %llu clocks\n", (unsigned long long)req4, (unsigned long long)lost4, (unsigned long long)(req4 ? wait4 / req4 : 0), (unsigned long long)max4);
#endif
	fclose(raw); fclose(idx); fclose(log); fclose(ram); fclose(snd); return 0;
}
