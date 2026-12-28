// Runs the board with a ROM image. Writes pictures, sound (s16le, 48 kHz) and
// logs that can be compared with those of cap.lua.
//
//   tb rom.bin frames out_prefix [key=value ...]
//   keys: dswa dswb in2 in3 (input ports) flip pause hadj vadj
//         pauses=<seed> pauses at random moments; paused time is left out of frames, logs and sound
//         coin=<in3 value> hold=<us>  presses a coin button 6 times at random moments, prints the credits
//         mame=0        the timing of the core and not that of MAME
//         first, every  which pictures to save as raw RGB (.rgb, 256 x 224)
//         ram=1         save the memory with each picture (layout of cap.lua)
//         script=<file> lines "frame name value" that change an input
//         log=<file>    writes to the sound chips and the latch, scroll, coin counters, sound commands
//         lead=<dots>   how long before the first blanking the reset ends
//         state=<file>  shows a saved memory with the processors stopped
//         pc=<hex,...>  prints when the program comes to these addresses for the first time
//         reset         1 holds the reset (for scripts)
//         nvload, nvsave=<file>  battery RAM, through the port that MiSTer uses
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
#define CREDITS 0x179
#define LEAD 68
#define STATE 0x2802        // C000-DFFF, F800-FBFF, sound memory, scroll, latch
#define B(x) r->top__DOT__board__DOT__##x

int main(int argc, char **argv)
{
	if (argc < 4) { fprintf(stderr, "usage: tb rom frames prefix [key=value]\n"); return 2; }
	std::map<std::string, long> opt = {{"first",1},{"every",1},{"hadj",0},{"vadj",0},{"pause",0},{"ram",0},{"lead",LEAD},{"dswa",0xDB},{"dswb",0xC0},{"in2",0xFF},{"in3",0xFF},{"flip",0},{"pauses",0},{"coin",0},{"hold",0},{"mame",1}};
	std::multimap<long, std::pair<std::string,long>> script;
	std::multimap<int, int> pcs;
	std::string state, nvload, nvsave; FILE *log = nullptr;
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
		else if (k == "pc") { std::istringstream s(v); std::string p; while (std::getline(s, p, ',')) pcs.insert({(int)strtol(p.c_str(), 0, 16), 0}); }
		else if (k == "nvload") nvload = v;
		else if (k == "nvsave") nvsave = v;
		else opt[k] = strtol(v.c_str(), 0, 0);
	}
	if (state.size()) opt["reset"] = 1;
	std::vector<unsigned char> rom(0x16220, 0);
	FILE *f = fopen(argv[1], "rb");
	if (!f) { perror(argv[1]); return 2; }
	size_t n = fread(rom.data(), 1, rom.size(), f); fclose(f);
	if (n != rom.size()) fprintf(stderr, "warning: rom image is %zu bytes\n", n);

	long frames = atol(argv[2]);
	std::string prefix = argv[3];
	auto *t = new Vtop;
	auto *r = t->rootp;
	bool fr0 = false;      // the run has begun
	auto apply = [&]() {
		t->dswa = opt["dswa"]; t->dswb = opt["dswb"]; t->in2 = opt["in2"]; t->in3 = opt["in3"]; t->flip = opt["flip"]; t->mame_t = opt["mame"];
		t->pause = opt["pause"]; if (fr0) t->reset = opt["reset"];
		t->h_adj = opt["hadj"] & 15; t->v_adj = opt["vadj"] & 15;
	};
	auto tick = [&]() {
		bool c = t->div_o == 7 || !B(rst_n), b = t->div_o == 4;
		t->clk = 0; t->cpu_clk = 0; t->bus_clk = 0; t->eval();
		t->clk = 1; t->cpu_clk = c; t->bus_clk = b; t->eval();
	};
	apply(); t->reset = 1;
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); }
	t->rom_wr = 0;
#define MEM(m) B(m##__DOT__mem)
	auto script_run = [&](long fr) {
		auto q = script.equal_range(fr);
		for (auto i = q.first; i != q.second; ++i) opt[i->second.first] = i->second.second;
		apply();
	};
	script_run(0);
	std::vector<unsigned char> st;
	// MAME starts at line 240, the first one of the blanking
	const long W = opt["mame"] ? 400 : 384;
	{ long pos = 224L * W - opt["lead"]; while (B(h) != pos % W || B(v) != pos / W || t->div_o) tick(); }
	if (state.size()) {
		f = fopen(state.c_str(), "rb"); st.resize(STATE); if (!f || fread(st.data(), 1, st.size(), f) != st.size()) { perror("state"); return 2; }
		for (int i = 0; i < 0x400; i++) { MEM(at_ram)[i] = st[0x800 + i]; MEM(bg_ram)[i] = st[0x1000 + i]; MEM(fg_ram)[i] = st[0x2000 + i]; }
		for (int i = 0; i < 0x800; i++) MEM(obj_ram)[i] = st[0x1800 + i];
	}
	else { for (int i = 0; i < 0x800; i++) MEM(work_ram)[i] = 0; 
		if (nvload.size()) {
			unsigned char d[0x800]; f = fopen(nvload.c_str(), "rb"); if (!f || fread(d, 1, 0x800, f) != 0x800) { perror("nvload"); return 2; } fclose(f);
			for (int i = 0; i < 0x800; i++) { t->nv_addr = i; t->nv_din = d[i]; t->nv_we = 1; tick(); } t->nv_we = 0;
			while (B(h) != (224L * W - opt["lead"]) % W || B(v) != (224L * W - opt["lead"]) / W || t->div_o) tick();
		}
		t->reset = 0; }      // new battery RAM is 0 in MAME
	for (long i = 0; i < opt["lead"] * 8; i++) tick();

	fr0 = true;
	FILE *au = fopen((prefix + ".s16").c_str(), "wb");
	std::vector<unsigned char> img; long fr = -1; bool pvb = false, phs = false, pvs = false, phb = true, prst = false, pw = false, pay = false;
	const double hz = 49.152e6; int reg[2] = {0, 0}, lat = 0, scr = 0, coin = 0;
	long clk = 0, last_hs = 0, last_vs = 0, hs_period = 0, vs_period = 0, w = 0, width = 0, lines = 0;
	int changed = 0, pma = 0, at_r = -1;
	long first = opt["first"], every = opt["every"];
	long pre_bad = 0, pre_n = 0, npause = 0, next_pause = 0, real = 0, next_coin = 0, coins = 0, credits = 0; bool pressed = false;
	std::vector<unsigned char> pre;
	srand(opt["pauses"] + opt["hold"] + 1);
	auto rnd = [&](long a, long b) { return a + (long)(rand() / (RAND_MAX + 1.0) * (b - a)); };
	const long FR = 811008;
	while (fr < frames) {
		if (st.size()) { B(scroll) = st[0x2800]; B(latch) = st[0x2801]; }
		bool ce = t->ce_pix;
		if (ce && !t->hblank && !t->vblank) { pre.push_back(t->rgb >> 16); pre.push_back(t->rgb >> 8); pre.push_back(t->rgb); }   // as arcade_video sees it
		if (opt["pauses"] && real > next_pause) { opt["pause"] = t->pause = !t->pause; npause += t->pause; next_pause = real + (t->pause ? rnd(1000, 3 * FR) : rnd(1000, 14 * FR)); }
		if (opt["coin"] && fr > 60 && real > next_coin) {
			if (pressed) { opt["in3"] = t->in3 = 0xFF; pressed = false; next_coin = real + rnd(20 * FR, 24 * FR); if (++coins == 6) frames = fr + 25; }
			else if (coins < 6) { opt["in3"] = t->in3 = opt["coin"]; pressed = true; next_coin = real + (long)(opt["hold"] * 49.152); }
		}
		if (opt["coin"] && MEM(work_ram)[CREDITS] != credits) printf("coin: frame %ld, %ld presses, credits %02X\n", (long)fr, (long)coins + pressed, credits = MEM(work_ram)[CREDITS]);
		tick(); real++; bool go = B(run); clk += go;
		if (go && clk % 1024 == 0) { short s = (short)t->audio; fwrite(&s, 2, 1, au); }
		bool ay = B(ay1_wr) || B(ay2_wr);
		if (ay && !pay && log) {
			int d = B(sdo), c = B(ay2_wr);
			if (!B(ay_num)) fprintf(log, "%.7f ay%d_%X %02X\n", clk / hz, c, reg[c], d); else reg[c] = d & 15;
		}
		pay = ay;
		if (B(ma) != pma) {
			if (log && pma == at_r) fprintf(log, "%.7f random_%04X %02X\n", clk / hz, pma - 1, B(ma) & 127);
			if (pcs.count(B(ma))) { printf("PC %04X %.7f\n", (int)B(ma), clk / hz); pcs.erase(B(ma)); }
			pma = B(ma); at_r = (pma == 0xCA7 || pma == 0x18E4 || pma == 0x299E || pma == 0x320B) ? pma : -1;
		}
		if (B(mwr) && !pw && log && B(ma) >= 0xe000) {
			int a = B(ma), d = B(mdo), b = a & 7;
			if (a >= 0xfc00) fprintf(log, "%.7f cmd %02X\n", clk / hz, d);
			else if (a >= 0xf800) ;
			else if (a >= 0xf000) {
				if (((lat >> b) & 1) != (d & 1)) fprintf(log, "%.7f latch%d %02X\n", clk / hz, b, d & 1);
				lat = (lat & ~(1 << b)) | (d & 1) << b;
			}
			else if (a >= 0xe800) { if (d != scr) fprintf(log, "%.7f scroll %02X\n", clk / hz, d); scr = d; }
			else { if (d != coin) fprintf(log, "%.7f coin %02X\n", clk / hz, d); coin = d; }
		}
		pw = B(mwr);
		if (t->nv_changed && !changed) { printf("scores changed in frame %ld\n", fr); changed = 1; }
		bool rst = B(rst_n);
		if (prst && !rst) printf("reset in frame %ld\n", fr);
		prst = rst;
		if (!ce) continue;
		if (t->hsync && !phs) { hs_period = real - last_hs; last_hs = real; }
		if (t->vsync && !pvs) { vs_period = real - last_vs; last_vs = real; }
		if (!t->hblank && !t->vblank) {
			img.push_back(t->rgb >> 16); img.push_back(t->rgb >> 8); img.push_back(t->rgb); w++;
		}
		if (t->hblank && !phb && !t->vblank) { width = w; w = 0; lines++; }
		if (t->vblank && !pvb && !go) { img.clear(); pre.clear(); lines = 0; w = 0; }
		else if (t->vblank && !pvb) {
			fr++;
			if (fr > 1) { pre_n++; pre_bad += pre != img; } pre.clear();
			if (fr >= first && (fr - first) % every == 0) {
				if (img.size() != 256 * 224 * 3) printf("picture %ld has %zu bytes\n", fr, img.size());
				char name[600]; snprintf(name, sizeof name, "%s_%05ld.rgb", prefix.c_str(), fr);
				FILE *o = fopen(name, "wb"); fwrite(img.data(), 1, img.size(), o); fclose(o);
				if (opt["ram"]) {
					snprintf(name, sizeof name, "%s_%05ld.ram", prefix.c_str(), fr); o = fopen(name, "wb");
					for (int i = 0; i < 0x800; i++) fputc(MEM(work_ram)[i], o);
					for (int i = 0; i < 0x800; i++) fputc(i < 0x400 ? MEM(at_ram)[i] : 0, o);
					for (int i = 0; i < 0x800; i++) fputc(i < 0x400 ? MEM(bg_ram)[i] : 0, o);
					for (int i = 0; i < 0x800; i++) fputc(MEM(obj_ram)[i], o);
					for (int i = 0; i < 0x400; i++) fputc(MEM(fg_ram)[i], o);
					for (int i = 0; i < 0x400; i++) fputc(MEM(snd_ram)[i], o);
					fputc(B(scroll), o);
					fputc(B(latch), o); fclose(o);
				}
			}
			img.clear(); lines = 0; w = 0;
			script_run(fr);
		}
		phs = t->hsync; pvs = t->vsync; pvb = t->vblank; phb = t->hblank;
	}
	if (nvsave.size()) {
		f = fopen(nvsave.c_str(), "wb"); for (int i = 0; i < 0x800; i++) { t->nv_addr = i; tick(); tick(); fputc(t->nv_dout, f); } fclose(f);
	}
	printf("scores changed %d\n", changed);
	printf("pictures read before the clock edge: %ld of %ld the same\n", pre_n - pre_bad, pre_n);
	if (opt["pauses"]) printf("pauses %ld, %ld frames of pause\n", npause, (real - clk) / FR);
	if (opt["coin"]) printf("coin %02lX held %ld us: 6 presses, credits %02X\n", opt["coin"], opt["hold"], MEM(work_ram)[CREDITS]);
	fclose(au); if (log) fclose(log);
	printf("hsync %.3f kHz, vsync %.3f Hz, width %ld\n", hz / 1000 / hs_period, hz / vs_period, width);
	return 0;
}
