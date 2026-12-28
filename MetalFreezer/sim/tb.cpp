// Runs the board with a ROM image. Writes pictures, sound (s16le, 46.875 kHz)
// and logs that can be compared with those of cap.lua.
//
//   tb rom.bin frames out_prefix [key=value ...]
//   keys: dsw1 dsw2 p1 p2 start coin (input ports) pause reset hadj vadj
//         rate=1        exactly 60 pictures per second, as in MAME
//         first, every  which pictures to save as raw RGB (.rgb, 256 x 224)
//         ram=1         save the memory with each picture (layout of cap.lua)
//         script=<file> lines "frame name value" that change an input
//         log=<file>    sound chip and output writes
//         sync=<dir>    memory saved by cap.lua. When the program ends a job within microseconds
//                       of an interrupt, it is chance whether a counter in the core or in MAME
//                       steps first. A byte of D800-FCFF that is off by the same amount in two
//                       pictures in a row, with at most 8 such bytes, is set to MAME's and
//                       reported, and the run can go on. Anything else is left as it is.
//         pauses=<n>    n pauses at random moments in the run, seed=<n>. Paused pictures and
//                       sound are left out, so the results must be those of a run without them
//         watch=1        counts restarts, interrupts and messages between the processors, and says when
//                        one is lost, that is, comes while the one before still waits
//         state=<file>  shows a saved memory with the processors stopped
#include "Vtop.h"
#include "Vtop___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <random>
#include <map>
#include <string>
#include <vector>
#include <fstream>
#include <sstream>
#define B(x) r->top__DOT__board__DOT__##x
#define MEM(m) B(m##__DOT__mem)

int main(int argc, char **argv)
{
	if (argc < 4) { fprintf(stderr, "usage: tb rom frames prefix [key=value]\n"); return 2; }
	std::map<std::string, long> opt = {{"first",1},{"every",1},{"hadj",0},{"vadj",0},{"pause",0},{"reset",0},{"rate",0},{"ram",0},{"pauses",0},{"watch",0},{"seed",1},
		{"dsw1",0xfe},{"dsw2",0x7f},{"p1",0xff},{"p2",0xff},{"start",0xcf},{"coin",0}};
	std::multimap<long, std::pair<std::string,long>> script;
	std::string state, sync; FILE *log = nullptr;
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
		else if (k == "state") state = v;
		else if (k == "sync") sync = v;
		else opt[k] = strtol(v.c_str(), 0, 0);
	}
	std::vector<unsigned char> rom(0xc0000, 0);
	FILE *f = fopen(argv[1], "rb");
	if (!f) { perror(argv[1]); return 2; }
	size_t n = fread(rom.data(), 1, rom.size(), f); fclose(f);
	if (n != rom.size()) fprintf(stderr, "warning: rom image is %zu bytes\n", n);

	long frames = atol(argv[2]);
	std::string prefix = argv[3];
	auto *t = new Vtop;
	auto *r = t->rootp;
	auto apply = [&]() {
		t->dsw1 = opt["dsw1"]; t->dsw2 = opt["dsw2"]; t->in_p1 = opt["p1"]; t->in_p2 = opt["p2"]; t->in_start = opt["start"]; t->coin = opt["coin"];
		t->mame_rate = opt["rate"]; t->pause = opt["pause"];
		t->h_adj = opt["hadj"] & 15; t->v_adj = opt["vadj"] & 15;
	};
	auto tick = [&]() {
		int d = t->div_o & 3; bool rs = !B(rst_n), c = d == 3 || rs, b = d == 2, s = (d == 3 && B(s_tick)) || rs, y = B(ym_cen) || rs;
		t->clk = 0; t->cpu_clk = 0; t->bus_clk = 0; t->snd_clk = 0; t->ym_clk = 0; t->eval();
		t->clk = 1; t->cpu_clk = c; t->bus_clk = b; t->snd_clk = s; t->ym_clk = y; t->eval();
	};
	apply(); t->reset = 1;
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); }
	t->rom_wr = 0; tick(); tick(); tick();
	auto script_run = [&](long fr) {
		auto q = script.equal_range(fr);
		for (auto i = q.first; i != q.second; ++i) opt[i->second.first] = i->second.second;
		apply();
	};
	script_run(0);
	std::vector<unsigned char> st;
	// the machine starts at the first line of the blanking, as in MAME
	while (!t->vblank) tick();
	while (t->vblank) tick();
	while (!t->vblank) tick();
	if (state.size()) {                 // 4000 bytes from C000 (D606, D617 and D700 hold what was written there)
		f = fopen(state.c_str(), "rb"); st.resize(0x4000); if (!f || fread(st.data(), 1, st.size(), f) != st.size()) { perror("state"); return 2; }
		for (int i = 0; i < 0x4000; i++) MEM(main_ram)[i] = st[i];
		for (int i = 0; i < 0x800; i++) { MEM(tile_code)[i] = st[i*2]; MEM(tile_attr)[i] = st[i*2+1]; }
		for (int i = 0; i < 0x200; i++) { MEM(pal_gr)[i] = st[0x1000+i]; MEM(pal_b)[i] = st[0x1200+i]; }
	}
	else t->reset = 0;

	std::vector<unsigned char> off(0x4000, 0); long offs = -1;
	auto compare = [&](long fr) {
		char name[600]; snprintf(name, sizeof name, "%s/f%05ld.ram", sync.c_str(), fr);
		FILE *o = fopen(name, "rb"); std::vector<unsigned char> m(0x4000);
		if (!o) return;
		if (fread(m.data(), 1, m.size(), o) == m.size()) {
			std::vector<unsigned char> now(0x4000, 0); std::vector<int> bad;
			for (int i = 0x1800; i < 0x3d00; i++) {
				now[i] = m[i] - MEM(main_ram)[i];
				if (now[i] && offs == fr - 1 && now[i] == off[i]) bad.push_back(i);
			}
			if (bad.size() > 8) printf("frame %ld: %zu bytes differ\n", fr, bad.size());
			else for (int i : bad) {
				printf("frame %ld: %04X set from %02X to %02X\n", fr, 0xc000 + i, MEM(main_ram)[i], m[i]);
				MEM(main_ram)[i] = m[i]; now[i] = 0;
			}
			off = now; offs = fr; fflush(stdout);
		}
		fclose(o);
	};

	FILE *au = fopen((prefix + ".s16").c_str(), "wb");
	std::vector<unsigned char> img; long fr = 0; bool pvb = true, phs = false, pvs = false, phb = true, prst = false;
	const double hz = 48e6; int reg = 0;
	long clk = 0, last_hs = 0, last_vs = 0, hs_period = 0, vs_period = 0, w = 0, width = 0, busy = 0;
	long first = opt["first"], every = opt["every"];
	// random pauses: when they start and end, in clocks
	std::mt19937_64 rnd(opt["seed"]); std::vector<long> at; const long picture = 384 * 262 * 8; size_t p_i = 0; long real = 0, left_out = 0;
	for (long i = 0; i < opt["pauses"]; i++) {
		long a = (i * 2 + 1) * (frames * picture / (opt["pauses"] * 2)) + rnd() % (picture * 4);
		at.push_back(a); at.push_back(a + 1000 + rnd() % (picture * 3));
	}
	enum { L240, L0, V10, V08, LOST240, LOST0, RST, SRST, SINT, MSG, LOSTMSG, TICK, LOSTTICK, CNT };
	const char *names[CNT] = {"line 240 interrupts", "line 0 interrupts", "RST 10 run", "RST 08 run", "line 240 lost", "line 0 lost", "main starts",
		"sound starts", "sound interrupts run", "messages to sound", "messages lost", "timer ticks", "timer ticks joined"};
	long n_[CNT] = {}; bool pm = false, ps = false, watch = opt["watch"];
	auto lost = [&](int what) { n_[what]++; if (clk > 2 * hz) printf("%.3f s: %s\n", clk / hz, names[what]); };
	auto look = [&]() {
		if (B(line_start) && !B(paused) && (B(v) == 240 || B(v) == 0)) { bool e = B(v) == 240; n_[e ? L240 : L0]++; if (B(irq)) lost(e ? LOST240 : LOST0); }
		bool m = !B(m1_n) && !B(mreq_n), s = !B(t5182__DOT__m1_n) && !B(t5182__DOT__mreq_n);
		if (m && !pm) { int a = B(ma); if (a == 0x10) n_[V10]++; if (a == 8) n_[V08]++; if (a == 0) lost(RST); }
		if (s && !ps) { int a = B(t5182__DOT__a); if (a == 0x38) n_[SINT]++; if (a == 0) lost(SRST); }
		pm = m; ps = s;
		if (B(mwr) && B(ma) == 0xd710) { n_[MSG]++; if (B(t5182__DOT__irq_main)) lost(LOSTMSG); }
		if (!B(ym_irq_n) && B(t5182__DOT__ym_old)) { n_[TICK]++; if (B(t5182__DOT__irq_ym)) n_[LOSTTICK]++; }
	};
	while (fr < frames) {
		if (watch) look();
		if (st.size()) { B(out) = st[0x1700]; B(scroll) = st[0x1617] | (st[0x1606] & 1) << 8; }
		bool ce = t->ce_pix;
		if (p_i < at.size() && real == at[p_i]) { opt["pause"] = t->pause = !(p_i & 1); p_i++; }
		tick(); real++;
		bool run = B(run);
		if (run || at.empty()) clk++;
		if ((run || at.empty()) && clk % 1024 == 0) { short s = (short)t->audio; fwrite(&s, 2, 1, au); }
		if (B(t5182__DOT__ym_log) && log) {
			int d = B(t5182__DOT__d);
			if (B(t5182__DOT__a) & 1) fprintf(log, "%.6f ym_%02X %02X\n", clk / hz, reg, d); else reg = d;
		}
		if (B(mwr) && log) {
			int a = B(ma), d = B(mdo);
			if (a == 0xd700) fprintf(log, "%.6f out %02X\n", clk / hz, d);
			if (a == 0xd617 || a == 0xd606) fprintf(log, "%.6f scr%02X %02X\n", clk / hz, a & 255, d);
		}
		bool rst = B(rst_n);
		if (prst && !rst) printf("reset in frame %ld\n", fr);
		prst = rst;
		if (!ce) continue;
		if (t->hsync && !phs) { hs_period = clk - last_hs; last_hs = clk; }
		if (t->vsync && !pvs) { vs_period = clk - last_vs; last_vs = clk; }
		if (!t->hblank && !t->vblank) {
			img.push_back(t->rgb >> 16); img.push_back(t->rgb >> 8); img.push_back(t->rgb); w++;
		}
		if (B(video__DOT__state)) { if (++busy >= 383) printf("line not finished in frame %ld\n", fr); } else busy = 0;
		if (t->hblank && !phb) { if (w) width = w; w = 0; busy = busy > 256 ? busy : 0; }
		if (t->vblank && !pvb && !run && at.size()) { left_out++; img.clear(); w = 0; }
		else if (t->vblank && !pvb) {
			fr++;
			if (fr >= first && (fr - first) % every == 0) {
				if (img.size() != 256 * 224 * 3) printf("picture %ld has %zu bytes\n", fr, img.size());
				char name[600]; snprintf(name, sizeof name, "%s_%05ld.rgb", prefix.c_str(), fr);
				FILE *o = fopen(name, "wb"); fwrite(img.data(), 1, img.size(), o); fclose(o);
				if (opt["ram"]) {
					snprintf(name, sizeof name, "%s_%05ld.ram", prefix.c_str(), fr); o = fopen(name, "wb");
					for (int i = 0; i < 0x4000; i++) fputc(MEM(main_ram)[i], o);
					fclose(o);
				}
			}
			if (sync.size()) compare(fr);
			img.clear(); w = 0;
			script_run(fr); if (st.empty()) t->reset = opt["reset"];
		}
		phs = t->hsync; pvs = t->vsync; pvb = t->vblank; phb = t->hblank;
	}
	if (watch) { printf("%ld pictures, %.1f s\n", fr, clk / hz); for (int i = 0; i < CNT; i++) printf("%s: %ld\n", names[i], n_[i]); }
	if (at.size()) printf("%ld paused pictures left out\n", left_out);
	fclose(au); if (log) fclose(log);
	printf("hsync %.3f kHz, vsync %.3f Hz, width %ld\n", hz / 1000 / hs_period, hz / vs_period, width);
	return 0;
}
