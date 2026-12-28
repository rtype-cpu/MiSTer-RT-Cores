// Runs the board with a ROM image and writes frames (PPM), memory dumps,
// sound (s16le at 48 kHz) and a log of the register writes.
//
//   tb rom.bin frames out_prefix [key=value ...]
//   keys: dsw in1 in2 (input ports) flip pause hadj vadj first every
//         script=<file> log=<file> state=<file> au=0
//
// script is a text file with lines "frame name value" that change an input.
// state shows one picture from a memory dump of cap.lua, with the CPU stopped.
// Entries for frame 0 count from the start.
// mame=N puts the interrupt, the inputs and the memory dumps (every Nth frame) on the exact
// times MAME uses (60 per second, the first one after a whole frame), so that both must do
// the same step by step. The picture starts again at the same moment.
// ram=N writes the memory dumps every Nth frame without mame=.
// watch=1 adds to the log: restarts of both processors, vertical blankings whose interrupt was still
// waiting (lost) and sound commands replaced before the sound part read them; a summary at the end.
// pauses=N seed=S pauses the game N times at random moments, the last time for long=<ms>; frames, inputs,
// memory dumps and the log then count without the pauses, so that they must equal a run without them.
// moves=1 changes H and V Position at random moments; every sync pulse is measured, see the last lines.
// cal=<CPU cycles> moves these times.
// multi=<file> with lines "prefix script [key=value ...]" runs all of them, jobs=N at a time. The first
// fork=N frames (the memory test after power-on, which reads no input) are only made once.
#include "Vboard.h"
#include "Vboard___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <map>
#include <string>
#include <vector>
#include <fstream>
#include <sstream>
#include <unistd.h>
#include <sys/wait.h>
#define B(x) r->board__DOT__##x
#define MEM(m) r->board__DOT__##m##__DOT__mem

int main(int argc, char **argv)
{
	if (argc < 4) { fprintf(stderr, "usage: tb rom frames prefix [key=value]\n"); return 2; }
	std::map<std::string, long> opt = {{"flip",0},{"first",0},{"every",1},{"hadj",0},{"vadj",0},{"pause",0},{"dsw",0x80},{"in1",0},{"in2",0},{"au",1},{"mame",0},{"cal",0},{"fork",1725},{"jobs",4},{"sound",1},{"ram",0},{"watch",0},{"pauses",0},{"seed",1},{"long",1000},{"moves",0},{"from",0}};
	std::multimap<long, std::pair<std::string,long>> script;
	std::string state, multi; FILE *log = nullptr;
	auto load = [&](const std::string &v) {
		std::ifstream f(v); std::string line;
		while (std::getline(f, line)) {
			std::istringstream s(line); long fr; std::string n, val;
			if (s >> fr >> n >> val) script.insert({fr, {n, strtol(val.c_str(), 0, 0)}});
		}
	};
	for (int i = 4; i < argc; i++) {
		std::string a = argv[i]; size_t e = a.find('=');
		std::string k = a.substr(0, e), v = a.substr(e + 1);
		if (k == "script") load(v);
		else if (k == "multi") multi = v;
		else if (k == "log") log = fopen(v.c_str(), "w");
		else if (k == "state") state = v;
		else opt[k] = strtol(v.c_str(), 0, 0);
	}
	std::vector<unsigned char> rom(0xf040, 0);
	FILE *f = fopen(argv[1], "rb");
	if (!f) { perror(argv[1]); return 2; }
	size_t n = fread(rom.data(), 1, rom.size(), f); fclose(f);
	if (n != rom.size()) { fprintf(stderr, "rom image is %zu bytes\n", n); return 2; }

	long frames = atol(argv[2]);
	std::string prefix = argv[3];
	auto *t = new Vboard;
	auto *r = t->rootp;
	auto apply = [&]() {
		t->dsw = opt["dsw"]; t->in1 = opt["in1"]; t->in2 = opt["in2"];
		t->osd_flip = opt["flip"];
		if (!opt["pauses"]) t->pause = opt["pause"];
		if (!opt["moves"]) { t->h_adj = opt["hadj"] & 15; t->v_adj = opt["vadj"] & 15; }
	};
	bool vid = true;
	auto tick = [&]() {
		bool cpu = (t->count_o & 3) == 3 || !B(rst_n);
		// One evaluation per clock: the clock inputs stay high and Verilator's note of
		// their last state is set by hand (names of Verilator 5.020).
		bool sc = cpu && ((t->count_o & 7) == 7 || !B(rst_n));
		r->__Vtrigprevexpr___TOP__clk__0 = 0; r->__Vtrigprevexpr___TOP__cpu_clk__0 = !cpu;
		r->__Vtrigprevexpr___TOP__scpu_clk__0 = !sc; r->__Vtrigprevexpr___TOP__vid_clk__0 = !vid;
		r->__Vtrigprevexpr___TOP__di_clk__0 = (t->count_o & 3) != 1;
		t->eval();
	};

	{ auto q = script.equal_range(0); for (auto i = q.first; i != q.second; ++i) opt[i->second.first] = i->second.second; }
	apply(); t->reset = 1; t->eval(); t->clk = t->cpu_clk = t->scpu_clk = t->vid_clk = t->di_clk = 1;
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); }
	t->rom_wr = 0;
	for (int i = 0; i < 200; i++) tick();
	std::vector<unsigned char> st;
	if (state.size()) {                 // 9000-97FF, 9800-98FF, registers 8805, 8806 and 8807
		f = fopen(state.c_str(), "rb"); st.resize(0x903);
		if (!f || fread(st.data(), 1, st.size(), f) != st.size()) { perror("state"); return 2; }
		fclose(f);
		for (int i = 0; i < 0x400; i++) { MEM(vram)[i] = st[i]; MEM(attr)[i] = st[0x400 + i]; }
		for (int i = 0; i < 0x100; i++) MEM(sprram)[i] = st[0x800 + i];
	}
	else t->reset = 0;

	FILE *au = opt["au"] && st.empty() ? fopen((prefix + ".s16").c_str(), "wb") : nullptr;
	std::vector<unsigned char> img; long fr = 0; bool pvb = true, phs = false, pvs = false, phb = true;
	const double hz = 24.576e6, PHASE = 1; int ay[2] = {0, 0}, reg[8]; for (int &x : reg) x = -1;
	bool psio = false;
	long clk = 0, last_hs = 0, last_vs = 0, hs_period = 0, vs_period = 0, w = 0, width = 0, lines = 0, sum = 0;
	long first = opt["first"], every = opt["every"], t0 = -1;
	auto dump = [&](long k) {
		char name[600]; snprintf(name, sizeof name, "%s_%05ld.ram", prefix.c_str(), k);
		FILE *o = fopen(name, "wb");
		for (int i = 0; i < 0x400; i++) fputc(MEM(vram)[i], o);
		for (int i = 0; i < 0x400; i++) fputc(MEM(attr)[i], o);
		for (int i = 0; i < 0x100; i++) fputc(MEM(sprram)[i], o);
		fputc(B(bg_n) & 1, o); fputc(B(bg_n) >> 1, o); fputc(B(flip), o);
		for (int i = 0; i < 0x800; i++) fputc(MEM(ram)[i], o);
		fclose(o);
	};
	auto inputs = [&](long k) {
		auto q = script.equal_range(k);
		for (auto i = q.first; i != q.second; ++i) opt[i->second.first] = i->second.second;
		apply();
	};
	long held = 0;      // clocks spent in a pause
	auto now = [&]() { return (clk - held - (t0 < 0 ? 0 : t0)) / hz; };
	srand48(opt["seed"]); long pauses = 0, moves = 0, next_p = opt["from"] * 405504 + 1, next_m = next_p; bool want = false;
	auto rnd = [](double lo, double hi) { return long((lo + drand48() * (hi - lo)) * 24.576e6); };
	std::map<long, long> hs_len, vs_len, hs_per, vs_per; long hs_on = 0, vs_on = 0; int edge = 0;
	long blanks = 0, nmis = 0, lost = 0, off = 0, res_m = 0, res_s = 0, cmds = 0, cmd_lost = 0, cmd_read = 0; long last_nmi = 0; bool pnmi = false, pf = false, pg = false, waiting = false, pvbl = true;
	unsigned rgb_a = 0; bool hb_a = false, vb_a = false, prev_ce_valid = false;
	long mk = 1; t->replay = opt["mame"] != 0;
	while (fr < frames) {
		if (st.size()) { B(bg_n) = (st[0x900] & 1) | (st[0x901] & 1) << 1; B(flip) = st[0x902] & 1; }
		bool ce = t->ce_pix;
		if (t0 < 0 && B(rst_n)) t0 = clk + 8 * opt["cal"];
		if (opt["mame"]) {
			t->nmi_in = t0 >= 0 && clk >= t0 + long((mk - 1 + PHASE) * hz / 60);
			if (t->nmi_in) { if (mk % opt["mame"] == 0) dump(mk); inputs(mk); mk++; B(timing__DOT__h) = 0; B(timing__DOT__v) = 240; }
		}
		if (multi.size() && mk == opt["fork"]) {
			std::ifstream f(multi); std::string line; multi = ""; int running = 0; bool child = false;
			while (!child && std::getline(f, line)) {
				std::istringstream l(line); std::string p, sc, a;
				if (!(l >> p >> sc)) continue;
				if (running >= opt["jobs"]) { wait(nullptr); running--; }
				fflush(nullptr);                                 // or each copy writes the rest of the log again
				if (fork()) { running++; continue; }
				child = true; prefix = p; load(sc); inputs(0);
				while (l >> a) { size_t e = a.find('='); opt[a.substr(0, e)] = strtol(a.c_str() + e + 1, 0, 0); }
				apply(); first = opt["first"]; every = opt["every"]; frames = opt.count("frames") ? opt["frames"] : frames;
				log = fopen((p + ".log").c_str(), "w"); au = opt["sound"] ? fopen((p + ".s16").c_str(), "wb") : nullptr;
				if (au) { std::vector<short> z(clk / 512, 0); fwrite(z.data(), 2, z.size(), au); }
			}
			if (!child) { while (wait(nullptr) > 0); return 0; }
		}
		if (opt["pauses"] && clk >= next_p && (want || pauses < opt["pauses"])) {
			want = !want; if (want) pauses++;
			t->pause = want; next_p = clk + (!want ? rnd(0.05, 0.6) : pauses == opt["pauses"] ? opt["long"] * 24576 : rnd(0.0001, 0.15));
		}
		if (opt["moves"] && clk >= next_m) { t->h_adj = lrand48() & 15; t->v_adj = lrand48() & 15; moves++; next_m = clk + rnd(0.0001, 0.05); }
		// what MiSTer's video part sees: the values before the clock edge
		unsigned rgb_b = t->rgb; bool hb_b = t->hblank, vb_b = t->vblank;
		if (ce && prev_ce_valid && (rgb_b != rgb_a || hb_b != hb_a || vb_b != vb_a)) edge++;
		tick(); clk++;
		if (ce) { rgb_a = t->rgb; hb_a = t->hblank; vb_a = t->vblank; prev_ce_valid = true; }
		if (!B(run) && t0 >= 0) held++;
		if (au) { sum += (short)t->audio; if (clk % 512 == 0) { short s = sum / 512; sum = 0; fwrite(&s, 2, 1, au); } }
		if (log) {
			int a = B(a), d = B(cpu_do);
			if (B(wr) && (a & 0xfff8) == 0x8800) {
				if ((a & 7) != 3 && d != reg[a & 7]) fprintf(log, "%.6f reg%X %02X\n", now(), a & 7, d);
				reg[a & 7] = d;
			}
			if (B(wr) && a == 0xb800 && d) fprintf(log, "%.6f snd %02X\n", now(), d);
			bool s = B(sio_wr);
			if (s && !psio) {
				int p = B(sa) & 0xff, v = B(scpu_do);
				if (p == 0x20) ay[0] = v & 15; else if (p == 0x30) ay[1] = v & 15;
				else if (p == 0x21 || p == 0x31) fprintf(log, "%.6f ay%d%X %02X\n", now(), p == 0x21 ? 1 : 2, ay[p == 0x31], v);
			}
			psio = s;
			if (opt["watch"] && B(rst_n)) {
				bool nm = B(nmi), f = !B(mreq_n) && !B(rd_n), g = !B(smreq_n) && !B(srd_n);
				if (nm && !pnmi) nmis++;
				if (f && !pf && a == 0 && res_m++) fprintf(log, "%.6f RESTART main\n", now());
				if (g && !pg && B(sa) == 0 && res_s++) fprintf(log, "%.6f RESTART sound\n", now());
				bool vb = opt["mame"] ? t->nmi_in : t->vblank;
				if (vb && !pvbl) {
					blanks++;
					if (!B(nmi_on)) { off++; if (blanks > 1740) fprintf(log, "%.6f BLANK with the interrupt off\n", now()); }
					else if (opt["mame"] ? nm && pnmi : nm && clk - last_nmi > 1000) { lost++; fprintf(log, "%.6f INTERRUPT lost\n", now()); }
				}
				if (nm && !pnmi) last_nmi = clk;
				if (B(wr) && a == 0xb800 && d) { cmds++; if (waiting) { cmd_lost++; fprintf(log, "%.6f COMMAND before %02X not read\n", now(), d); } waiting = true; }
				if (waiting && B(sio_rd) && (B(sa) & 0xff) == 0 && B(command)) { waiting = false; cmd_read++; }
				pnmi = nm; pf = f; pg = g; pvbl = vb;
			}
		}
		if (!ce) continue;
		if (t->hsync && !phs) { hs_period = clk - last_hs; if (last_hs) hs_per[hs_period / 4]++; last_hs = clk; }
		if (t->vsync && !pvs) { vs_period = clk - last_vs; if (last_vs) vs_per[vs_period / 4]++; last_vs = clk; }
		if (!t->hsync && phs) hs_len[(clk - last_hs) / 4]++;
		if (!t->vsync && pvs) vs_len[(clk - last_vs) / 4]++;
		if (!t->hblank && !t->vblank && vid) {
			img.push_back(t->rgb >> 16); img.push_back(t->rgb >> 8); img.push_back(t->rgb); w++;
		}
		if (t->hblank && !phb && !t->vblank && vid) { width = w; w = 0; lines++; }
		if (t->vblank && !pvb) {
			// with mame=N the blanking starts just before the interrupt number mk
			long pk = opt["mame"] ? mk : fr;
			if (pk >= first && (pk - first) % every == 0 && width * lines * 3 == (long)img.size()) {
				char name[600]; snprintf(name, sizeof name, "%s_%05ld.ppm", prefix.c_str(), pk);
				FILE *o = fopen(name, "wb"); fprintf(o, "P6 %ld %ld 255\n", width, lines);
				fwrite(img.data(), 1, img.size(), o); fclose(o);
			}
			vid = pk + 1 >= first && (pk + 1 - first) % every == 0;      // the picture that starts now
			img.clear(); lines = 0; w = 0; bool held_now = !B(run); if (!held_now) fr++;
			if (!opt["mame"] && !held_now) { if (opt["ram"] && fr % opt["ram"] == 0) dump(fr); inputs(fr); }
		}
		phs = t->hsync; pvs = t->vsync; pvb = t->vblank; phb = t->hblank;
	}
	if (au) fclose(au);
	if (log && opt["watch"]) fprintf(log, "# %.3f s, %ld pictures: %ld blankings, %ld interrupts, %ld lost, %ld with the interrupt off; starts of main %ld, sound %ld; sound commands %ld, read %ld, lost %ld\n",
		now(), fr, blanks, nmis, lost, off, res_m, res_s, cmds, cmd_read, cmd_lost);
	if (log) fclose(log);
	if (opt["pauses"] || opt["moves"]) {
		auto show = [](const char *n, std::map<long, long> &m) { printf("%s:", n); for (auto &i : m) printf(" %ld (%ld times)", i.first, i.second); printf("\n"); };
		printf("%s: %ld pauses, %.3f s; %ld moves; outputs changed between dots %d times\n", prefix.c_str(), pauses, held / hz, moves, edge);
		show("hsync length in dots", hs_len); show("vsync length in dots", vs_len); show("lines in dots", hs_per); show("pictures in dots", vs_per);
	}
	printf("hsync %.3f kHz, vsync %.3f Hz, width %ld\n", hz / 1000 / hs_period, hz / vs_period, width);
	fflush(nullptr); _exit(0);      // a forked copy has no threads that Verilator could wait for
}
