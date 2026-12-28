// Runs the board and writes pictures and register writes in the same form as tools/cap.lua.
//   tb rom.bin frames out_prefix [key=value ...]
//   game=n one game alone with in0= in1= in2= ; without it the menu board runs: joy= joy1= dsw=
//   pauses=<seed>: random pauses that are left out of the log, so the files must be the same as without
//   cmp waits turn names pause reset hadj vadj firenext pics=0/1 ram=0/1 every=n wav=1 reads=1 script=<file>
// script lines: "frame name value", name as above ; with reads=1 the values of in0-in2 count from the n-th read of
//   the port on (value list made by tools/reads.lua: "R port n value")
// prefix.log "clock w addr data", "clock f n", in menu mode "clock m sel out8 playing" ; prefix.ram ; prefix.raw 768 x 224 x 32 bit
#include "Vtop.h"
#include "Vtop___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <map>
#include <string>
#include <vector>
#include <fstream>
#include <sstream>
#define B(x) r->top__DOT__board__DOT__##x
int main(int argc, char **argv)
{
	if (argc < 4) return 2;
	std::map<std::string, unsigned long long> o = {{"pics",1},{"every",1},{"ram",1},{"game",99}};
	std::multimap<long, std::pair<std::string,unsigned long long>> script; std::string sf, rf, kf;
	for (int i = 4; i < argc; i++) {
		std::string a = argv[i]; size_t e = a.find('='); std::string k = a.substr(0, e), v = a.substr(e + 1);
		if (k == "script") sf = v; else if (k == "reads") rf = v; else if (k == "stars") kf = v; else o[k] = strtoull(v.c_str(), 0, 0);
	}
	if (!sf.empty()) { std::ifstream f(sf); if (!f) { fprintf(stderr, "script\n"); return 2; } std::string line;
		while (std::getline(f, line)) { std::istringstream s(line); long fr; std::string n, val;
			if (s >> fr >> n >> val) script.insert({fr, {n, strtoull(val.c_str(), 0, 0)}}); } }
	std::map<long, int> rd[3]; long rn[3] = {0, 0, 0}; int rv[3] = {0, 0, 0};
	if (!rf.empty()) { std::ifstream f(rf); if (!f) { fprintf(stderr, "reads\n"); return 2; } int p, v; long n; while (f >> std::dec >> p >> n >> std::hex >> v) rd[p][n] = v; }
	// where the beam was in MAME each time the program turned the stars on: stars=<log of MAME>
	std::vector<int> sp; size_t sn = 0; int so = 0; std::vector<bool> lost; int ie = 0;   // lost: MAME had the interrupt switched off at that picture
	// (the program may turn the picture right after it: that counts for the first step of the stars)
	if (!kf.empty()) { FILE *q = fopen(kf.c_str(), "r"); char l[200], a1[50], b1[50], k1[9]; long t1; int on = 0, fl = 0, pend = 0, just = 0; long lf = 0;
		while (q && fgets(l, 200, q)) { int c1 = sscanf(l, "%ld %8s %49s %49s", &t1, k1, a1, b1); if (c1 < 3) continue;
			if (k1[0] == 'f') { lost.push_back(!ie); if (pend) sp.back() += 6; just = pend; lf = t1; for (auto &z : sp) if (z >= 131072) z -= 131070; pend = 0; }
			if (k1[0] != 'w' || c1 < 4) continue;
			int v1 = strtol(b1, 0, 16) & 1;
			// turned round just after the first picture with stars: MAME counts that picture the other way
			if (!strcmp(a1, "7006")) { if (v1 && !fl && just && t1 - lf < 2880) sp.back()++; fl = v1; }
			if (!strcmp(a1, "7001")) ie = v1;
			if (!strcmp(a1, "7004")) { if (v1 && !on) { if (pend) sp.back() += 6; long px = t1 * 2 % 101376; sp.push_back(((240 + px / 384) % 264) * 512 + px % 384 * 3); pend = 1; } on = v1; } }
		if (q) fclose(q); }
	std::vector<unsigned char> rom(0x3D000, 0);
	FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) { fprintf(stderr, "rom\n"); return 2; } fclose(f);
	long frames = atol(argv[2]); std::string p = argv[3]; const bool pc = o["pics"]; const long every = o["every"]; const bool solo = o["game"] < 10;
	auto *t = new Vtop; auto *r = t->rootp;
	auto apply = [&]() { t->cmp = o["cmp"]; t->waits = o["waits"]; t->turn = o["turn"]; t->names = o["names"]; t->solo = solo; t->solo_game = solo ? o["game"] : 0;
		if (rf.empty()) t->solo_in = o["in0"] | o["in1"] << 8 | o["in2"] << 16; t->dsw = o["dsw"]; t->joy_0 = o["joy"]; t->joy_1 = o["joy1"]; t->fire_next = o["firenext"];
		t->h_adj = o["hadj"] & 15; t->v_adj = o["vadj"] & 15; t->pause = o["pause"]; t->reset = o["reset"]; };
	auto tick = [&]() { t->clk = !t->clk; t->eval(); };
	auto ev = [&](long n) { auto e = script.equal_range(n); for (auto i = e.first; i != e.second; ++i) o[i->second.first] = i->second.second; };
	ev(0); apply(); t->reset = 1;
	tick();   // Verilator does not count the first change of the clock
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); }
	t->rom_wr = 0;
	do { tick(); } while (!t->frame);       // MAME starts at the vertical blanking
	t->reset = o["reset"];
	FILE *lg = fopen((p + ".log").c_str(), "w"), *rw = pc ? fopen((p + ".raw").c_str(), "wb") : 0, *rm = o["ram"] ? fopen((p + ".ram").c_str(), "wb") : 0, *wv = o["wav"] ? fopen((p + ".pcm").c_str(), "wb") : 0;
	std::vector<unsigned char> img; long fr = 0, clk = 0, hc = 0, lhs = 0, lvs = 0, hp = 0, vp = 0; bool phs = 0, pvs = 0, pw = 0, pr = 0, pce = t->ce_out; int pm = -1; long waits = 0;
	std::map<std::pair<long,long>, long> sync; long hp0 = 0, bad = 0, hsv = 0;
	unsigned rs = o["pauses"]; const bool rp = rs; long left = 40, np = 0, pf = 0;
	bool pn = 0; long vetoed = 0;
	// rpos=<seed>: new H and V Position at any clock; mid=<seed>: buttons change at any clock of the picture; plong=<n>: one pause of 650 pictures at picture n
	unsigned qs = o["rpos"], ms = o["mid"]; const bool rq = qs, rm2 = ms; long nq = rq ? 100000 : -1, nr = 0, nm = -1, pl = o["plong"], plf = 0, cp = 0; int nj = 0;
	std::map<long, long> hw, vw; long h0 = 0, v0 = 0; bool h1 = 0, v1_ = 0; std::map<int, int> hvals;
	while (fr < frames) {
		tick(); if (!t->halt) clk++; hc++;
		if (t->hsync != h1) { h1 = t->hsync; if (h1) h0 = hc; else if (h0) hw[hc - h0]++; }
		if (t->vsync != v1_) { v1_ = t->vsync; if (v1_) v0 = hc; else if (v0) vw[hc - v0]++; }
		if (hc == nq) { qs = qs * 1103515245 + 12345; int z = qs >> 16 & 255; t->h_adj = z & 15; t->v_adj = z >> 4; hvals[z]++; nr++; nq = hc + 1 + (qs >> 4) % 1216000; }
		if (hc == nm) { t->joy_0 = nj; nm = -1; }
		// an interrupt that falls into the few clocks in which the program has switched it off: lost where MAME lost it
		if (B(nmi) && !pn && size_t(fr) < lost.size() && lost[fr]) { B(nmi) = 0; vetoed++; }
		pn = B(nmi);
		int a = B(a); bool w = B(mem_wr) && a >= 0x6000 && a < 0x8000, rd_ = B(mem_rd) && a >= 0x6000 && a < 0x7800;
		if (w && !pw) { int k = a & 0xf807; if (k >= 0x7800) k = 0x7800; fprintf(lg, "%ld w %x %02x\n", clk / 12, k, B(dout)); }
		if (!rf.empty()) {
			if (rd_ && !pr) { int q = (a >> 11) & 3; auto it = rd[q].find(rn[q]); if (it != rd[q].end()) rv[q] = it->second; rn[q]++; }
			t->solo_in = rv[0] | rv[1] << 8 | rv[2] << 16;
		}
		if (w && !pw && (a & 0xf807) == 0x7004) { int v1 = B(dout) & 1; if (v1 && !so && sn < sp.size()) t->star_at = sp[sn++]; so = v1; }
		pw = w; pr = rd_;
		if (!B(wait_n)) waits++;
		if (!solo) { int m = B(sel) << 16 | B(out8) << 8 | B(playing); if (m != pm) { fprintf(lg, "%ld m %02x %02x %d\n", clk / 12, m >> 16, m >> 8 & 255, m & 1); pm = m; } }
		if (wv && hc % 768 == 0) { short s = t->audio; fwrite(&s, 2, 1, wv); }
		if (t->ce_out != pce) { pce = t->ce_out;
			if (t->hsync && !phs) { hp = hc - lhs; lhs = hc; if (fr > 2 && hp != 2304) bad++; }
			if (t->vsync && !pvs) { vp = hc - lvs; lvs = hc; if (fr > 2) sync[{hp, vp}]++; }
			if ((t->hsync || t->vsync) && !t->hblank && !t->vblank) hsv++;
			phs = t->hsync; pvs = t->vsync;
			if (!t->hblank && !t->vblank && pc && fr % every == 0) { img.push_back(t->rgb); img.push_back(t->rgb >> 8); img.push_back(t->rgb >> 16); img.push_back(0); }
		}
		if (plf) { if (pf >= plf) { plf = 0; t->pause = 0; } }
		else if (rp && hc % 1000 == 500) {   // at any moment of the picture
			if (left > 0) left--;
			else { rs = rs * 1103515245 + 12345; t->pause = !t->pause; np += t->pause; if (t->pause && (t->joy_0 & 0x300)) cp++; left = (rs >> 8) % (t->pause ? 2000 : 6000) + (rs >> 28 == 0 ? 0 : 20); }
		}
		if (t->frame && t->halt) { pf++; img.clear(); }
		else if (t->frame) {
			const bool ps = t->pause;
			// the picture ends one line before this point has moved out, so it is complete
			if (pc && fr % every == 0) { if (fr && img.size() != 768 * 224 * 4) fprintf(stderr, "frame %ld: %zu pixels\n", fr, img.size() / 4); img.resize(768 * 224 * 4); fwrite(img.data(), 1, img.size(), rw); }
			img.clear();
			fprintf(lg, "%ld f %ld\n", clk / 12, fr);
			if (rm) { fwrite(&B(ram__DOT__mem)[0], 1, 1024, rm); fwrite(&B(video__DOT__vram__DOT__mem)[0], 1, 1024, rm); fwrite(&B(video__DOT__obj__DOT__mem)[0], 1, 256, rm); }
			const int oj = t->joy_0, oh = t->h_adj, ov = t->v_adj;
			fr++; ev(fr); apply(); if (rp || plf) t->pause = ps; if (rq) { t->h_adj = oh; t->v_adj = ov; }
			if (rm2) { nj = o["joy"]; t->joy_0 = oj; if (nj != oj) { ms = ms * 1103515245 + 12345; nm = hc + 1 + (ms >> 8) % 600000; } }
			if (pl && fr == pl) { t->pause = 1; plf = pf + 650; np++; if (t->joy_0 & 0x300) cp++; }
		}
	}
	for (auto &s : sync) printf("line %.4f kHz, picture %.4f Hz, %.3f lines: %ld pictures\n", 36864.0 / s.first.first, 36864000.0 / s.first.second, (double)s.first.second / s.first.first, s.second);
	printf("odd lines %ld, sync inside the picture %ld, wait clocks %ld\n", bad, hsv, waits / 12);
	if (vetoed) printf("interrupts left out as in MAME: %ld\n", vetoed);
	if (rp || pl) printf("pauses %ld (%ld during a coin), pictures in them %ld\n", np, cp, pf);
	if (rq) { printf("position changes %ld, %zu different values\n", nr, hvals.size()); for (auto &z : hw) printf("line pulse %ld clocks: %ld\n", z.first, z.second); for (auto &z : vw) printf("picture pulse %ld clocks: %ld\n", z.first, z.second); }
	fclose(lg); if (rw) fclose(rw); if (rm) fclose(rm); if (wv) fclose(wv);
}
