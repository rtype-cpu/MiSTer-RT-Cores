// Runs the board with a ROM image. Writes pictures, sound (s16le, 48 kHz) and
// logs that can be compared with those of cap.lua.
//
//   tb rom.bin frames out_prefix [key=value ...]
//   keys: dsw0 dsw1 dsw2 p1 p2 svc (input ports, svc is active low) flip hadj vadj
//         rate=1        exactly 60 pictures per second, as in MAME
//         look=1        draw what stock MAME draws (mame_look)
//         fix=1         protection against the program's hang (hang_fix)
//         hit=<n>,nth=<m>  forces an interrupt into the m-th answer of the sound processor after
//                       picture n. Each command has two answers, the program locks up without the second
//         late=<n>      interrupts n clocks later
//         sync=<n>,ssync=<m>  processors see what another one wrote n half clocks later, the
//                       sound processor m (it reads through the AY-3-8910), as in MAME
//         first, every  which pictures to save as raw RGB (.rgb, 256 x 208)
//         ram=1         save the memory with each picture (layout of cap.lua)
//         script=<file> lines "frame name value" that change an input, or a byte in the memory of
//                       the main processor (mF800-mFFFF) or the second one (s6000-s67FF)
//         pause=<n>,plen=<m>  pause at picture n for m pictures, which aren't counted
//         log=<file>    writes to the sound chips and between the processors
//         check=1       measures every sync pulse, from the second picture on
//         watch=<a>,<b> addresses 6000-67FF (hex) of the second processor, says when they change
//         trace=1       the log gets the time of the game, which stands still in a pause (9 digits), and
//                       lines for each interrupt taken (int_0 main, int_1 second, int_2 sound) and
//                       for each picture: a sum of all memory and one of the sound since the last picture
//         ram=2         as ram=1, and the memory at the start of the drawing too (.ram0)
//         draw=<file>   changes of the picture memory while the lines are being drawn: picture, line, dot, address, old, new
//         pauses=<file> lines "k d k2 d2": the board sees the pause from d clocks after the k-th
//                       interrupt since power-on until d2 clocks after the k2-th. Interrupts in a pause count too
//         jump=<file>   lines "picture [k d k2 d2]": at the first answer of the sound processor from that
//                       picture on, the picture jumps to its end, so that the interrupt comes inside the
//                       answer. With a pause, k and k2 count from that interrupt (0). nopause=1 leaves the pauses out
//         wander=<n>    H and V Position change at random moments: all values up and down, then at random
//                       (n is the seed), mean=<m> clocks between two changes at most twice that
//                       wsize=1 changes the size too, size=<n> Shorter Picture: 0 off, 1 6 %, 2 12 %
//         dots=1        compares every dot that leaves the core with the same dot of the normal picture, and
//                       measures the lines, in clocks
//         hash=<file>   a sum of each picture that leaves the core
//         sig=<file>    a sum of all outputs in every clock, one for each picture
//         states=<file> list of saved memories (.ram): shows each with the processors stopped
#include "Vtop.h"
#include "Vtop___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <map>
#include <string>
#include <vector>
#include <fstream>
#include <sstream>
#include <random>
#include <deque>
// The normal picture inside the core. The game and the script follow it. BUILD_C: for the core before short_picture.sv
#ifdef BUILD_C
#define N_CE t->ce_pix
#define N_RGB t->rgb
#define N_HB t->hblank
#define N_VB t->vblank
#define SIZE(x)
#else
#define N_CE B(ce_dot)
#define N_RGB B(n_rgb)
#define N_HB B(n_hb)
#define N_VB B(n_vb)
#define SIZE(x) t->shorter = (x)
#endif
#define B(x) r->top__DOT__board__DOT__##x
#define MEM(m) B(m##__DOT__mem)
#define PL(n, x) B(places__BRA__##n##__KET____DOT__ppi__DOT__##x)

static const size_t RAMSIZE = 0x7c12;

int main(int argc, char **argv)
{
	if (argc < 4) { fprintf(stderr, "usage: tb rom frames prefix [key=value]\n"); return 2; }
	std::map<std::string, long> opt = {{"nth",1},{"flip",0},{"first",1},{"every",1},{"hadj",0},{"vadj",0},{"pause",-1},{"plen",0},{"rate",0},{"look",0},{"fix",0},{"ram",0},
		{"dsw0",0},{"dsw1",4},{"dsw2",0},{"p1",0},{"p2",0},{"svc",1}};
	std::multimap<long, std::pair<std::string,long>> script;
	struct Pause { long k, d, k2, d2; }; std::vector<Pause> pauses;
	struct Jump { long fr; bool p; Pause q; }; std::vector<Jump> jumps;
	std::vector<std::string> states; FILE *log = nullptr, *draw = nullptr, *hashf = nullptr, *sigf = nullptr; std::vector<int> watch; int seen[16] = {0};
	for (int i = 4; i < argc; i++) {
		std::string a = argv[i]; size_t e = a.find('=');
		std::string k = a.substr(0, e), v = a.substr(e + 1);
		if (k == "script") {
			std::ifstream f(v); std::string line;
			while (std::getline(f, line)) {
				std::istringstream s(line); long fr; std::string n, val;
				if (s >> fr >> n >> val) script.insert({fr, {n, strtol(val.c_str(), 0, 0)}});
			}
		}
		else if (k == "log") log = fopen(v.c_str(), "w");
		else if (k == "draw") draw = fopen(v.c_str(), "w");
		else if (k == "hash") hashf = fopen(v.c_str(), "w");
		else if (k == "sig") sigf = fopen(v.c_str(), "w");
		else if (k == "pauses") { std::ifstream f(v); Pause q; while (f >> q.k >> q.d >> q.k2 >> q.d2) pauses.push_back(q); }
		else if (k == "jump") { std::ifstream f(v); std::string line; while (std::getline(f, line)) { std::istringstream s(line); Jump j = {}; if (s >> j.fr) { j.p = bool(s >> j.q.k >> j.q.d >> j.q.k2 >> j.q.d2); jumps.push_back(j); } } }
		else if (k == "watch") { std::istringstream s(v); std::string x; while (std::getline(s, x, ',') && watch.size() < 16) watch.push_back(strtol(x.c_str(), 0, 16) & 0x7ff); }
		else if (k == "states") { std::ifstream f(v); std::string line; while (std::getline(f, line)) if (line.size()) states.push_back(line); }
		else opt[k] = strtol(v.c_str(), 0, 0);
	}
	std::vector<unsigned char> rom(0x1e020, 0);
	FILE *f = fopen(argv[1], "rb");
	if (!f) { perror(argv[1]); return 2; }
	size_t n = fread(rom.data(), 1, rom.size(), f); fclose(f);
	if (n != rom.size()) fprintf(stderr, "warning: rom image is %zu bytes\n", n);

	long frames = atol(argv[2]);
	std::string prefix = argv[3];
	auto *t = new Vtop;
	auto *r = t->rootp;
	auto apply = [&]() {
		t->dsw0 = opt["dsw0"]; t->dsw1 = opt["dsw1"]; t->dsw2 = opt["dsw2"]; t->in_p1 = opt["p1"]; t->in_p2 = opt["p2"]; t->service = !(opt["svc"] & 1);
		t->mame_rate = opt["rate"]; t->mame_look = opt["look"]; t->osd_flip = opt["flip"]; t->hang_fix = opt["fix"]; t->irq_late = opt["late"]; t->mame_sync = opt["sync"] | (opt["ssync"] ? opt["ssync"] : opt["sync"]) << 4;
		if (!opt["wsize"]) { t->h_adj = opt["hadj"] & 15; t->v_adj = opt["vadj"] & 15; SIZE(opt["size"]); }     // this runs after every picture
	};
	auto tick = [&]() {
		bool c = t->step_o == 4;
		t->clk = 0; t->cpu_clk = 0; t->eval();
		t->clk = 1; t->cpu_clk = c; t->eval();
	};
	auto put = [&](const std::string &name, const void *d, size_t len) { FILE *o = fopen(name.c_str(), "wb"); fwrite(d, 1, len, o); fclose(o); };
	apply(); t->pause = states.size() > 0; t->reset = 1;
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); }
	t->rom_wr = 0;
	auto script_run = [&](long fr) {
		auto q = script.equal_range(fr);
		for (auto i = q.first; i != q.second; ++i) {
			const std::string &k = i->second.first; int a = k.size() == 5 ? strtol(k.c_str() + 1, 0, 16) & 0x7ff : 0;
			if (k.size() != 5) opt[k] = i->second.second;
			else if (k[0] == 'm') MEM(wk_ram)[a] = i->second.second; else MEM(b1_ram)[a] = i->second.second;
		}
		apply();
	};
	script_run(0);
	// the machine starts at the first line of the blanking, as in MAME
	while (!N_VB) tick();
	while (N_VB) tick();
	while (!N_VB) tick();
	t->reset = 0;
	std::vector<unsigned char> img;

	if (states.size()) {
		for (int i = 0; i < 400; i++) { tick(); B(hold) = 1; }
		for (auto &s : states) {
			std::vector<unsigned char> st(RAMSIZE);
			f = fopen(s.c_str(), "rb"); if (!f || fread(st.data(), 1, RAMSIZE, f) != RAMSIZE) { perror(s.c_str()); return 2; } fclose(f);
			for (int i = 0; i < 0x2000; i++) { int a = (i & 0x1000) << 1 | (i & 0xfff); MEM(tr_ram)[i] = st[a]; MEM(ta_ram)[i] = st[a + 0x1000]; }
			for (int i = 0; i < 0x800; i++) { MEM(rd_ram)[i] = st[0x4000 + i]; MEM(o1_ram)[i] = st[0x4800 + i]; MEM(o2_ram)[i] = st[0x5000 + i]; MEM(o3_ram)[i] = st[0x5800 + i]; }
			for (int i = 0; i < 0x400; i++) { MEM(l1_ram)[i] = st[0x6000 + i]; MEM(l3_ram)[i] = st[0x6400 + i]; MEM(at_ram)[i] = st[0x6800 + i]; MEM(tx_ram)[i] = st[0x6c00 + i]; MEM(l4_ram)[i] = st[0x7000 + i]; }
			const unsigned char *g = &st[0x7c00];
			unsigned long long sc = 0; for (int i = 0; i < 8; i++) sc |= (unsigned long long)g[i] << 8 * i;
			B(scroll) = sc; B(mame_off) = 0;
#define SET(n) PL(n, a_in) = PL(n, b_in) = PL(n, ch_in) = PL(n, cl_in) = 0; PL(n, ra) = g[8 + 3 * n]; PL(n, rb) = g[9 + 3 * n]; PL(n, rc) = g[10 + 3 * n];
			SET(0) SET(1) SET(2)
			B(ppi0__DOT__cl_in) = 0; B(ppi0__DOT__rc) = g[17];
			while (!t->vblank) tick();
			img.clear();
			while (img.size() < 256 * 208 * 3) { bool ce = t->ce_pix; tick(); if (ce && !t->hblank && !t->vblank) { img.push_back(t->rgb >> 16); img.push_back(t->rgb >> 8); img.push_back(t->rgb); } }
			std::string b = s.substr(s.rfind('/') + 2, 5);
			put(prefix + "_" + b + ".rgb", img.data(), img.size());
		}
		printf("%zu states\n", states.size());
		return 0;
	}

	FILE *au = fopen((prefix + ".s16").c_str(), "wb");
	long fr = 0, held = 0; bool pvb = true, phs = false, pvs = false, phb = true, prst = false, pw = false, pb = false, pay = false, phit = false, pans = false;
	double lp[3] = {0, 0, 0};
	const double hz = 40e6; int reg[2] = {0, 0};
	long clk = 0, last_hs = 0, last_vs = 0, hs_period = 0, vs_period = 0, w = 0, width = 0, lines = 0, height = 0, sam = 0;
	// sync: 0 dots from line to line, 1 dots of a line pulse, 2 lines from picture to picture, 3 dots of a picture pulse,
	// 4 line pulses and 5 picture pulses in a picture, 6 dots from line pulse to picture, 7 lines from picture pulse to picture
	long lo[8], hi[8], dot = 0, hr = 0, vr = 0, hn = 0, vn = 0, hv = 0, hall = 0; for (int i = 0; i < 8; i++) { lo[i] = 1L << 60; hi[i] = -1; }
	bool chb = true, cvb = true, cnb = true, chs = false, cvs = false;
	std::map<long, long> hist[8];
	auto note = [&](int i, long x) { if (fr >= 2) { if (x < lo[i]) lo[i] = x; if (x > hi[i]) hi[i] = x; if (opt["wander"]) hist[i][x]++; } };
	auto snapshot = [&]() {
	std::vector<unsigned char> st(RAMSIZE);
	for (int i = 0; i < 0x2000; i++) { int a = (i & 0x1000) << 1 | (i & 0xfff); st[a] = MEM(tr_ram)[i]; st[a + 0x1000] = MEM(ta_ram)[i]; }
	for (int i = 0; i < 0x800; i++) { st[0x4000 + i] = MEM(rd_ram)[i]; st[0x4800 + i] = MEM(o1_ram)[i]; st[0x5000 + i] = MEM(o2_ram)[i]; st[0x5800 + i] = MEM(o3_ram)[i]; st[0x7400 + i] = MEM(wk_ram)[i]; }
	for (int i = 0; i < 0x400; i++) { st[0x6000 + i] = MEM(l1_ram)[i]; st[0x6400 + i] = MEM(l3_ram)[i]; st[0x6800 + i] = MEM(at_ram)[i]; st[0x6c00 + i] = MEM(tx_ram)[i]; st[0x7000 + i] = MEM(l4_ram)[i]; }
	unsigned char *g = &st[0x7c00];
	for (int i = 0; i < 8; i++) g[i] = B(scroll) >> 8 * i;
#define GET(n) g[8 + 3 * n] = PL(n, ra); g[9 + 3 * n] = PL(n, rb); g[10 + 3 * n] = PL(n, rc);
	GET(0) GET(1) GET(2)
	g[17] = B(ppi0__DOT__rc);
		return st;
	};
	// the time of the game and the pauses
	const long PIC = 320 * 264 * 8; const bool trace = opt["trace"];
	long gclk = 0, k = 0, next_t = -1, taken[3] = {0, 0, 0}, pn = 0, forced = 0, off = 0; size_t ji = 0; bool ack[3] = {false, false, false}, phold = false, want = false, armed = false;
	unsigned long long sound = 0xcbf29ce484222325ull; long held_run = 0, held_bad = 0, held_seen = 0, moved = 0; std::vector<unsigned char> last_held;
	const int dec = trace ? 9 : 6; auto now = [&]() { return (trace ? gclk : clk) / hz; };
	auto mix = [](unsigned long long &s, unsigned x) { s = (s ^ x) * 0x100000001b3ull; };
	std::mt19937 rnd(opt["wander"]); long wander_at = opt["wander"] ? PIC : -1, wander_n = 0, mean = opt["mean"] ? opt["mean"] : PIC / 2;
	if (pauses.size() || jumps.size()) t->pause = 0;
	long first = opt["first"], every = opt["every"], pstart = opt["pause"], plen = opt["plen"];
	// every dot that leaves the core
	std::deque<unsigned> normal; const bool dots = opt["dots"]; bool live = false, fhb = true, fvb = true, fhs = false; std::map<long, long> dh[4];
	long f_dots = 0, f_bad = 0, f_lines = 0, f_badl = 0, f_pics = 0, f_badp = 0, f_over = 0, f_light = 0, f_x = 0, f_y = 0, f_hs = 0, f_start = 0, f_ce = 0;
	unsigned long long fsum = 0xcbf29ce484222325ull, sig = fsum;
	while (fr < frames) {
		bool ce = N_CE;
		if (dots || hashf) {
			if (!N_VB) live = true;                     // the simulation begins at the end of a picture
			if (ce && live && !N_HB && !N_VB) normal.push_back(N_RGB);
			if (t->ce_pix) {
				if (live && !t->hblank && !t->vblank) {
					f_dots++; f_x++; mix(fsum, t->rgb); dh[0][clk - f_ce]++;
					if (normal.empty() || normal.front() != t->rgb) f_bad++;
					if (!normal.empty()) normal.pop_front();
				}
				f_ce = clk;
			}
		}
		if (trace && !opt["nopause"] && pn < (long)pauses.size() && next_t >= 0) {       // the board sees it one clock later
			const Pause &q = pauses[pn]; long kk = want ? q.k2 : q.k, d = want ? q.d2 : q.d;
			if (clk + 2 == next_t + (kk - k - 1) * PIC + d) { want = !want; t->pause = want; if (!want) pn++; }
		}
		if (clk == wander_at) {
			int n = wander_n++;
			if (n < 32) t->h_adj = (n < 16 ? n : 31 - n); else if (n < 64) t->v_adj = (n < 48 ? n : 63 - n) & 15;
			else { if (rnd() % 3) t->h_adj = rnd() & 15; if (rnd() % 3) t->v_adj = rnd() & 15; }
			if (opt["wsize"]) { SIZE(n < 96 ? n / 32 : rnd() % 3); if (n < 96) { t->h_adj = n & 15; t->v_adj = n & 16 ? n & 15 : 0; } }
			moved++; wander_at = clk + 1 + rnd() % (2 * mean);
		}
		tick(); clk++;
		if (sigf) { mix(sig, t->rgb | t->ce_pix << 24 | t->hblank << 25 | t->vblank << 26 | t->hsync << 27 | t->vsync << 28); mix(sig, t->audio); }
		if (dots || hashf) {
			bool a = !t->hblank && !t->vblank, old = !fhb && !fvb;
			if (a && (t->hsync || t->vsync)) f_over++;
			if (!a && t->rgb) f_light++;
			if (t->hsync && !fhs) f_hs = clk;
			if (live) {
				if (a && !old) { f_start = clk; dh[1][clk - f_hs]++; }
				if (!a && old) { dh[2][clk - f_start]++; f_lines++; f_y++; if (f_x != 256) f_badl++; f_x = 0; }
				if (t->hsync && !fhs && f_y) dh[3][clk - f_start]++;
				if (t->vblank && !fvb) {
					f_pics++; if (f_y != 208 || normal.size() > 256) f_badp++; f_y = 0;
					if (hashf) fprintf(hashf, "%ld %016llx\n", f_pics, fsum); fsum = 0xcbf29ce484222325ull;
				}
			}
			fhb = t->hblank; fvb = t->vblank; fhs = t->hsync;
		}
		if (!B(hold)) { gclk++; if (trace && !(clk & 31)) mix(sound, t->audio); }
		if (B(vbl_start)) {                             // the next clock is the interrupt, number k
			if (next_t >= 0 && next_t != clk + 1) off++;
			next_t = clk + 1;
		}
		else if (next_t == clk) { k++; next_t += PIC; }
		if (trace) {
			for (int n = 0; n < 3; n++) {
				bool a = !(B(iorq_n) >> n & 1) && !(B(m1_n) >> n & 1);
				if (a && !ack[n]) { taken[n]++; if (log) fprintf(log, "%.*f int_%d 00\n", dec, now(), n); }
				ack[n] = a;
			}
			if (B(hold) != phold) {
				phold = B(hold);
				if (phold) { printf("pause: picture %ld, interrupt %ld, answering %d, waiting interrupts %d\n", fr, k, (int)B(answering), (int)B(irq)); held_run = 0; }
				else printf("goes on: interrupt %ld, answering %d, waiting interrupts %d\n", k, (int)B(answering), (int)B(irq));
			}
			if (ji < jumps.size() && fr >= jumps[ji].fr && B(answering) && !pans && !B(hold)) armed = true;
			if (armed && ce) {
				B(timing__DOT__h) = 317; B(timing__DOT__v) = 215; next_t = clk + 24; armed = false; forced++;
				printf("jump in picture %ld\n", fr);
				if (jumps[ji].p) { Pause q = jumps[ji].q; q.k += k + 1; q.k2 += k + 1; pauses.push_back(q); }
				ji++;
			}
		}		// The program also plays tones of 39 and 78 kHz. Without a filter they would turn into tones that
		// can be heard in the 48 kHz file. MiSTer filters before it goes down to 48 kHz too.
		if (!(clk & 31)) { double v = (short)t->audio; for (double &z : lp) { z += (v - z) * 0.0956; v = z; } }      // 3 x 20 kHz
		if ((sam += 48000) >= 40000000) { sam -= 40000000; short s = (short)lp[2]; fwrite(&s, 2, 1, au); }
		if (B(ay_wr) && !pay && log) {
			int a = B(sa) & 0xff, d = B(sdo), c = (a >> 1) & 1;
			if (a & 1) fprintf(log, "%.*f ay%d_%X %02X\n", dec, now(), c, reg[c], d); else reg[c] = d & 15;
		}
		pay = B(ay_wr);
		if (opt["hit"] && fr >= opt["hit"] && B(answering) && !pans && --opt["nth"] <= 0) { B(irq) |= 4; printf("forced an interrupt during an answer in frame %ld\n", fr); opt["hit"] = 0; }
		pans = B(answering);
		bool hit = B(answering) && (B(irq) & 4);        // an interrupt came in the 19 cycles that matter
		if (hit && !phit) { printf("interrupt during an answer in frame %ld\n", fr); fflush(stdout); }
		phit = hit;
		if (B(mwr) && !pw && draw && B(v) >= 8 && B(v) < 216) {
			int a = B(ma), d = B(mdo), o = -1, i = a & 0x3ff, i2 = a & 0x7ff, tr = (a & 0x2000) >> 1 | (a & 0xfff);     // the memory still has the old value
			if (a >= 0x8000 && a < 0xc000) o = a & 0x1000 ? MEM(ta_ram)[tr] : MEM(tr_ram)[tr];
			else if (a >= 0xc000 && a < 0xc800) o = MEM(rd_ram)[i2]; else if (a >= 0xc800 && a < 0xd000) o = MEM(o1_ram)[i2];
			else if (a >= 0xd000 && a < 0xd800) o = MEM(o2_ram)[i2]; else if (a >= 0xd800 && a < 0xe000) o = MEM(o3_ram)[i2];
			else if (a >= 0xe000 && a < 0xe400) o = MEM(l1_ram)[i]; else if (a >= 0xe400 && a < 0xe800) o = MEM(l3_ram)[i];
			else if (a >= 0xe800 && a < 0xec00) o = MEM(at_ram)[i]; else if (a >= 0xec00 && a < 0xf000) o = MEM(tx_ram)[i];
			else if (a >= 0xf000 && a < 0xf400) o = MEM(l4_ram)[i]; else if (a >= 0xf780 && a < 0xf788) o = B(scroll) >> 8 * (a & 7) & 0xff;
			else if (a == 0xf402) o = B(ppi0__DOT__rc); else if (a == 0xf403) o = 256;
			else if (a >= 0xf480 && a < 0xf600) {
				int n = (a >> 7 & 3) - 1, x = a & 3; unsigned char g[3][3] = {{PL(0, ra), PL(0, rb), PL(0, rc)}, {PL(1, ra), PL(1, rb), PL(1, rc)}, {PL(2, ra), PL(2, rb), PL(2, rc)}};
				o = x == 3 ? 256 : g[n][x];
			}
			if (o >= 0 && o != d) fprintf(draw, "%ld %d %d %04X %02X %02X\n", fr + 1, (int)B(v), (int)B(h), a, o, d);
		}
		if (B(mwr) && !pw && log) {
			int a = B(ma), d = B(mdo);
			if (a == 0xf401) fprintf(log, "%.*f main_b %02X\n", dec, now(), d);
			if (a == 0xf402) fprintf(log, "%.*f main_c %02X\n", dec, now(), d);
			if (a >= 0xf780 && a <= 0xf787) fprintf(log, "%.*f scroll_%d %02X\n", dec, now(), a & 7, d);
		}
		pw = B(mwr);
		if (B(bwr) && !pb && log) {
			int a = B(ba), d = B(bdo);
			if (a == 0xa000) fprintf(log, "%.*f second_a %02X\n", dec, now(), d);
			if (a == 0xa002) fprintf(log, "%.*f second_c %02X\n", dec, now(), d & 15);
			if (a == 0xa003) fprintf(log, "%.*f second_m %02X\n", dec, now(), d);
		}
		pb = B(bwr);
		bool rst = B(rst_n);
		if (prst && !rst) printf("reset in frame %ld\n", fr);
		prst = rst;
		for (size_t i = 0; i < watch.size(); i++) { int x = MEM(b1_ram)[watch[i]]; if (x != seen[i]) { if (fr) printf("picture %ld: %04X %d -> %d\n", fr, 0x6000 + watch[i], seen[i], x); seen[i] = x; } }
		if (!ce) continue;
		if (opt["check"]) {
			dot++;
			if (t->hsync && !chs) { note(0, dot - hr); hr = dot; hn++; hall++; }
			if (!t->hsync && chs) note(1, dot - hr);
			if (t->vsync && !cvs) { note(2, hall - hv); hv = hall; vr = dot; vn++; }
			if (!t->vsync && cvs) note(3, dot - vr);
			if (!t->hblank && chb && !t->vblank) note(6, dot - hr);
			if (!t->vblank && cvb) note(7, hall - hv);
			if (N_VB && !cnb) { note(4, hn); note(5, vn); hn = vn = 0; }
			chs = t->hsync; cvs = t->vsync; chb = t->hblank; cvb = t->vblank; cnb = N_VB;
		}
		if (t->hsync && !phs) { hs_period = clk - last_hs; last_hs = clk; }
		if (t->vsync && !pvs) { vs_period = clk - last_vs; last_vs = clk; }
		if (!N_HB && !N_VB) {
			img.push_back(N_RGB >> 16); img.push_back(N_RGB >> 8); img.push_back(N_RGB); w++;
		}
		if (!N_VB && pvb && !B(hold) && opt["ram"] > 1 && fr + 1 >= first && (fr + 1 - first) % every == 0) {
			char name[600]; snprintf(name, sizeof name, "%s_%05ld.ram0", prefix.c_str(), fr + 1); auto st = snapshot(); put(name, st.data(), st.size());
		}
		if (N_HB && !phb && !N_VB) { width = w; w = 0; lines++; }
		if (N_VB && !pvb) {
			if (sigf) { fprintf(sigf, "%ld %016llx\n", fr, sig); sig = 0xcbf29ce484222325ull; }
			height = lines;
			if (img.size() != 256 * 208 * 3) printf("picture %ld has %zu bytes\n", fr, img.size());
			if (B(hold)) {                              // paused: every picture must look like the one before
				held++;
				if (trace) {                            // the first one can still change while it is drawn
					if (++held_run > 1) held_seen++;
					if (held_run > 2 && img != last_held) held_bad++;
					last_held = img; goto next;
				}
				char name[600]; snprintf(name, sizeof name, "%s_held%03ld.rgb", prefix.c_str(), held); put(name, img.data(), img.size());
			}
			else {
				fr++;
				if (trace && log) {
					unsigned long long s = 0xcbf29ce484222325ull;
#define SUM(m, n) for (int i = 0; i < n; i++) mix(s, MEM(m)[i]);
					SUM(tr_ram, 0x2000) SUM(ta_ram, 0x2000) SUM(rd_ram, 0x800) SUM(o1_ram, 0x800) SUM(o2_ram, 0x800) SUM(o3_ram, 0x800) SUM(l1_ram, 0x400) SUM(l3_ram, 0x400)
					SUM(at_ram, 0x400) SUM(tx_ram, 0x400) SUM(l4_ram, 0x400) SUM(wk_ram, 0x800) SUM(b1_ram, 0x800) SUM(b2_ram, 0x800) SUM(sound_ram, 0x400)
#define PORTS(n) mix(s, PL(n, ra)); mix(s, PL(n, rb)); mix(s, PL(n, rc));
					PORTS(0) PORTS(1) PORTS(2) mix(s, B(ppi0__DOT__rc)); for (int i = 0; i < 8; i++) mix(s, B(scroll) >> 8 * i & 0xff);
					fprintf(log, "%.*f picture %ld %016llx %016llx\n", dec, now(), fr, s, sound); sound = 0xcbf29ce484222325ull;
				}
				if (fr >= first && (fr - first) % every == 0) {
					char name[600]; snprintf(name, sizeof name, "%s_%05ld.rgb", prefix.c_str(), fr); put(name, img.data(), img.size());
					if (opt["ram"]) {
						std::vector<unsigned char> st = snapshot();
						snprintf(name, sizeof name, "%s_%05ld.ram", prefix.c_str(), fr); put(name, st.data(), st.size());
					}
				}
				script_run(fr);
			}
			next:
			img.clear(); lines = 0; w = 0;
			// asked for one picture ahead, because the pause starts at the next interrupt
			if (!trace) t->pause = pstart >= 0 && fr == pstart && held < plen;
		}
		phs = t->hsync; pvs = t->vsync; pvb = N_VB; phb = N_HB;
	}
	fclose(au); if (log) fclose(log);
	if (draw) fclose(draw);
	if (hashf) fclose(hashf);
	if (sigf) fclose(sigf);
	if (dots) {
		printf("dots: %ld pictures, %ld lines, %ld dots; not the dot of the normal picture %ld, lines without 256 dots %ld, pictures without 208 lines %ld, clocks with picture and sync pulse together %ld, light in the dark part %ld\n",
			f_pics, f_lines, f_dots, f_bad, f_badl, f_badp, f_over, f_light);
		const char *what[4] = {"clocks of a dot", "clocks from line pulse to picture", "clocks of a line's picture", "clocks from the picture's start to the next line pulse"};
		for (int i = 0; i < 4; i++) { printf("%s:", what[i]); int m = 0; for (auto &x : dh[i]) if (i || x.first < 100) { if (m++ == 60) { printf(" ..."); break; } printf(" %ldx%ld", x.first, x.second); } printf("\n"); }
	}
	if (trace) printf("interrupts taken: main %ld, second %ld, sound %ld; pauses %ld; pictures held %ld, all but the first of each pause %ld, not the same as the one before %ld; jumps %ld; interrupts at another time than foreseen %ld\n", taken[0], taken[1], taken[2], pn, held, held_seen, held_bad, forced, off);
	if (opt["wander"]) { printf("position changed %ld times\n", moved); for (int i = 0; i < 6; i++) for (auto &x : hist[i]) printf("times %d %ld %ld\n", i, x.first, x.second); }
	{ int lo[2] = {0xffff, 0xffff}, hi[2] = {0, 0};         // where the first two processors read their program at the end
	  for (long i = 0; i < 400000; i++) { tick(); int a[2] = {B(ma), B(ba)}; bool m[2] = {!(B(m1_n) & 1), !(B(m1_n) & 2)}; for (int n = 0; n < 2; n++) if (m[n]) { if (a[n] < lo[n]) lo[n] = a[n]; if (a[n] > hi[n]) hi[n] = a[n]; } }
	  printf("in the last 10 ms: main %04X-%04X, second %04X-%04X\n", lo[0], hi[0], lo[1], hi[1]); }
	if (opt["check"]) for (int i = 0; i < 8; i++) printf("check %d %ld %ld\n", i, lo[i], hi[i]);
	printf("hsync %.3f kHz, vsync %.3f Hz, %ld x %ld\n", hz / 1000 / hs_period, hz / vs_period, width, height);
	return 0;
}
