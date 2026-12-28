// Runs the board and writes pictures, memory, sound (s16le, 48 kHz) and writes of
// the programs in the same form as mame_frames.lua.
//   tb rom.bin frames out_prefix [key=value ...]
//   keys: dsw1-3 p1 p2 sys coins, joy joy1 usejoy (MiSTer controls), hadj vadj pause filter, script=<file>
//   lead: clocks between the end of the reset and the first frame start; late: clocks that inputs come after a frame start
//   replay=<prefix>: no program. The memory of every frame of a MAME run is put in and drawn.
//   every=n: only every n-th frame of it, the others are marked -1
#include "Vtop.h"
#include "Vtop___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <map>
#include <string>
#include <vector>
#include <random>
#include <fstream>
#include <sstream>
#define B(x) r->top__DOT__board__DOT__##x
#define V(x) B(video__DOT__##x)
#define DIV (SHORT ? 2 : 8)
const long FRAME = 256 * 384 * DIV;
typedef std::vector<unsigned char> bytes;
int main(int argc, char **argv)
{
	if (argc < 4) return 2;
	std::string replay, nvin, nvout;
	std::map<std::string, long> o = {{"dsw1",0x0f},{"dsw2",0x0f},{"dsw3",0},{"lead",2*DIV},{"every",1},{"late",1},{"from",100},{"run",60},{"len",12}};
	std::multimap<long, std::pair<std::string,long>> script;
	for (int i = 4; i < argc; i++) {
		std::string a = argv[i]; size_t e = a.find('='); std::string k = a.substr(0, e), v = a.substr(e + 1);
		if (k == "script") {
			std::ifstream f(v); if (!f) { fprintf(stderr, "script\n"); return 2; } std::string line;
			while (std::getline(f, line)) { std::istringstream s(line); long fr; std::string n, val;
				if (s >> fr >> n >> val) script.insert({fr, {n, strtol(val.c_str(), 0, 0)}}); }
		} else if (k == "replay") replay = v; else if (k == "nv") nvin = v; else if (k == "nvout") nvout = v; else o[k] = strtol(v.c_str(), 0, 0);
	}
	bytes rom(0x26000, 0);
	FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) { fprintf(stderr, "rom\n"); return 2; } fclose(f);
	long frames = atol(argv[2]); std::string p = argv[3];
	auto *t = new Vtop; auto *r = t->rootp;
	auto apply = [&]() { t->sw1 = o["dsw1"]; t->sw2 = o["dsw2"]; t->sw3 = o["dsw3"]; t->p1 = o["p1"]; t->p2 = o["p2"]; t->sys = o["sys"]; t->coins = o["coins"]; t->filter = o["filter"];
		t->joy_0 = o["joy"]; t->joy_1 = o["joy1"]; t->use_joy = o["usejoy"]; t->h_adj = o["hadj"] & 15; t->v_adj = o["vadj"] & 15; t->pause = o["pause"]; t->reset = o["reset"]; };
	auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	// memory as in the file of MAME: c000-cbff, d000-f7ff
	struct Part { unsigned char *m; int n; };
	std::vector<Part> parts = {{&V(spr_ram0__DOT__mem)[0], 0x400}, {&V(spr_ram1__DOT__mem)[0], 0x400}, {&V(spr_ram2__DOT__mem)[0], 0x400}, {&V(pal_ram0__DOT__mem)[0], 0x400}, {&V(pal_ram1__DOT__mem)[0], 0x400},
		{&V(vid_ram__DOT__mem)[0], 0x800}, {&V(col_ram__DOT__mem)[0], 0x800}, {&V(txt_ram__DOT__mem)[0], 0x800}, {&B(nvr__DOT__mem)[0], 0x800}};
	const int RAM = 0x3400;
	apply(); t->reset = 1;
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); }
	t->rom_wr = 0;
	if (!nvin.empty()) { std::ifstream n(nvin, std::ios::binary); for (int i = 0; i < 0x400; i++) { t->nv_wr = 1; t->nv_addr = i; t->nv_din = n.get(); tick(); } t->nv_wr = 0; }
	// MAME starts at the vertical blanking. T80 needs some clocks to come out of the reset.
	do { tick(); } while (!t->s_frame);
	for (long i = 0; i < FRAME - o["lead"]; i++) tick();
	t->reset = 0;
	for (long i = 0; i <= o["lead"]; i++) tick();
	B(irq) = 0;
	bytes img, last; long pics = 0; FILE *ix = fopen((p + ".idx").c_str(), "w"), *rw = fopen((p + ".raw").c_str(), "wb");
	auto pix = [&]() { img.push_back(t->rgb); img.push_back(t->rgb >> 8); img.push_back(t->rgb >> 16); img.push_back(0); };
	auto save = [&]() { if (img != last) { fwrite(img.data(), 1, img.size(), rw); last = img; pics++; } img.clear(); };
#if !SHORT
	if (!replay.empty()) {
		std::ifstream l(replay + ".log"), m(replay + ".ram", std::ios::binary); std::string line; bytes st(RAM), regs(0x20), old; long n = 0;
		t->reset = 1; for (int i = 0; i < 64; i++) tick();
		while (std::getline(l, line)) {
			long T; char kind[16]; unsigned a, d; if (sscanf(line.c_str(), "%ld %15s %x %x", &T, kind, &a, &d) != 4) continue;
			if (!strcmp(kind, "reg")) { if (a < 0xcd00) regs[a & 15] = d; else regs[a >> 8 == 0xce ? 16 : 17] = d; }
			if (!strcmp(kind, "lat")) { if (a == 0xc000) regs[18] = d & 1; if (a == 0xc007) regs[19] = d & 1; }
			if (strcmp(kind, "frame")) continue;
			m.read((char *)st.data(), st.size());
			bytes now(st.begin(), st.begin() + 0x2c00); now.insert(now.end(), regs.begin(), regs.end());
			if (++n % o["every"] == 0 && now != old) {
				old = now; int k = 0; for (auto &q : parts) { memcpy(q.m, &st[k], q.n); k += q.n; }
				for (int i = 0; i < 16; i++) V(scroll)[i] = regs[i];
				V(fg_scroll) = regs[16]; V(fg_bank) = regs[17] & 3;
				// the latch is held by the reset, so it is set for every clock
				auto tock = [&]() { t->clk = 0; t->eval(); t->clk = 1; B(lat) = regs[18] | regs[19] << 7; t->eval(); };
				for (long i = 0; i < 1; i++) do { tock(); } while (!t->s_frame);
				t->reset = 0; t->pause = 1;
				for (long i = 0; i < FRAME; i++) { bool ce = t->ce_pix; tock(); if (ce && !t->hblank && !t->vblank) pix(); }
				if (img.size() != 256 * 224 * 4) fprintf(stderr, "replay %ld: %zu pixels\n", n, img.size() / 4);
				save();
			}
			fprintf(ix, "%ld\n", n % o["every"] ? -1 : pics - 1);
		}
		fclose(rw); fclose(ix); return 0;
	}
#endif
	FILE *pa = fopen((p + ".parts").c_str(), "wb"); FILE *au = fopen((p + ".s16").c_str(), "wb"), *lg = fopen((p + ".log").c_str(), "w"), *rm = fopen((p + ".ram").c_str(), "wb");
	long fr = 0, clk = 0, start = 0, lhs = 0, lvs = 0, hp = 0, vp = 0, hmin = 1e9, hmax = 0, vmin = 1e9, vmax = 0; bool phs = 0, pvs = 0, pw = 0, pi = 0, ps = 0; double at = 0; int peak = 0; bytes ram(RAM);
	std::mt19937_64 rnd(o["rpause"]); long real = 0, next = o["from"] * FRAME, wfr = 0, wstart = 0, wclk = 0, edge = 0, edgebad = 0;
	bytes before; long pn = 0, stopped = 0;
	while (fr < frames) {
		bool ce = t->ce_pix;
		bool ad = t->adp_wr; unsigned dd = t->adp_d;
		// rpause=seed: pauses of random length at random moments. Clocks of a pause do not count, so the files must be the same as without.
		// from=frame: first pause, run=, len=: longest time between two and longest pause, in pictures. wall=1: the script goes on during a pause.
		if (o["rpause"] && ++real >= next) { bool on = !o["pause"]; o["pause"] = on; t->pause = on; pn += on; next = real + (on ? rnd() % (o["len"] * FRAME) : FRAME + rnd() % (o["run"] * FRAME)); }
		bool held = B(hold);
		if (ce && !SHORT && !held && !t->hblank && !t->vblank) { before.push_back(t->rgb); before.push_back(t->rgb >> 8); before.push_back(t->rgb >> 16); before.push_back(0); }
		tick();
		if (o["wall"]) {
			if (++wclk == wstart + o["late"] && wfr) { auto e = script.equal_range(wfr); for (auto i = e.first; i != e.second; ++i) o[i->second.first] = i->second.second; if (e.first != e.second) apply(); }
			if (t->s_frame) { wstart = wclk; wfr++; }
		}
		if (held) { stopped++; continue; } clk++;
		bool w = t->m_mem, io = t->m_io, si = t->s_io;
		if (w && !pw) { unsigned a = t->m_a; if (a >= 0xcc00 && a <= 0xcfff) fprintf(lg, "%ld reg %04x %02x\n", clk / DIV, a, t->m_dout); }
		if (io && !pi) { unsigned a = t->m_a; const char *k = (a & 0xf8) == 0 ? "lat" : (a & 0xfe) == 0x9e ? "mw" : (a & 0xfe) == 0xc0 ? "uw" : 0; if (k) fprintf(lg, "%ld %s %04x %02x\n", clk / DIV, k, a, t->m_dout); }
		if (si && !ps) { unsigned a = t->s_a; const char *k = a < 2 ? "ym" : (a & 0xf8) == 0xa0 ? "fc" : a == 0xe0 ? "cmd" : !o["link"] ? 0 : (a & 0xe0) == 0x20 ? "sw" : (a & 0xe0) == 0x80 ? "xw" : (a & 0xe0) == 0x40 ? "ack" : 0; if (k) fprintf(lg, "%ld %s %04x %02x\n", clk / DIV, k, a, t->s_dout); }
		if (ad) fprintf(lg, "%ld adp 1000 %02x\n", clk / DIV, dd);
		if (o["link"]) {
			if (t->l_mr) fprintf(lg, "%ld mr %04x %02x\n", clk / DIV, t->m_a, t->l_mq);
			if (t->l_sr) fprintf(lg, "%ld sr %04x %02x\n", clk / DIV, t->s_a, t->l_sq);
		}
		pw = w; pi = io; ps = si;
		if (clk >= at) { at += 6000.0 / 48 * DIV; short x = (short)t->audio; if (abs(x) > peak) peak = abs(x); fwrite(&x, 2, 1, au); short q[3] = {(short)t->o_fm, (short)t->o_psg, (short)t->o_voice}; fwrite(q, 2, 3, pa); }
		if (ce) {
			if (t->hsync && !phs) { if (lhs) { hp = clk - lhs; hmin = std::min(hmin, hp); hmax = std::max(hmax, hp); } lhs = clk; }
			if (t->vsync && !pvs) { if (lvs) { vp = clk - lvs; vmin = std::min(vmin, vp); vmax = std::max(vmax, vp); } lvs = clk; }
			phs = t->hsync; pvs = t->vsync;
			if (!SHORT && !t->hblank && !t->vblank) pix();
		}
		if (!o["wall"] && fr && clk == start + o["late"]) {
			auto e = script.equal_range(fr);
			for (auto i = e.first; i != e.second; ++i) {
				const std::string &n = i->second.first;
				if (n.size() == 4 && n[0] == 'f') B(nvr__DOT__mem)[strtol(n.c_str(), 0, 16) & 0x7ff] = i->second.second;
				else o[n] = i->second.second;
			}
			apply();
		}
		if (t->s_frame) {
			start = clk;
			if (o["norand"] && fr == 199) for (int i = 0; i < 0xbfff; i++) { auto &m = B(prg__DOT__mem); if (m[i] == 0xed && m[i + 1] == 0x5f) { m[i] = 0x3e; m[i + 1] = 0x0e; } }
			if (!SHORT) {
				if (fr && img.size() != 256 * 224 * 4) fprintf(stderr, "frame %ld: %zu pixels\n", fr, img.size() / 4);
				edge++; edgebad += img != before; before.clear();
				img.resize(256 * 224 * 4); save(); fprintf(ix, "%ld\n", pics - 1);
			}
			int k = 0; for (auto &q : parts) { memcpy(&ram[k], q.m, q.n); k += q.n; }
			fprintf(lg, "%ld frame %04lx 00\n", clk / DIV, fr); fwrite(ram.data(), 1, ram.size(), rm);
			fr++;
		}
	}
	if (hp) printf("line %.4f kHz (%ld to %ld clocks), picture %.4f Hz (%ld to %ld clocks), %.2f lines, highest sample %d\n", 6000.0 * DIV / hp, hmin, hmax, 6e6 * DIV / vp, vmin, vmax, double(vp) / hp, peak);
	if (!SHORT) printf("%ld pictures read just before and just after the pixel clock, %ld differ\n", edge, edgebad);
	if (o["rpause"]) printf("%ld pauses, together %.4f pictures\n", pn, double(stopped) / FRAME);
	if (!nvout.empty()) { FILE *n = fopen(nvout.c_str(), "wb"); for (int i = 0; i < 0x400; i++) { t->nv_addr = i; tick(); tick(); fputc(t->nv_dout, n); } fclose(n); }
	fclose(pa); fclose(au); fclose(lg); fclose(ix); fclose(rw); fclose(rm);
}
