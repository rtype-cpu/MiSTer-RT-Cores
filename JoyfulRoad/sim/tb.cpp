// Runs the board with a ROM image and writes frames (PPM), sound (s16le at
// 48 kHz; .ay12 has the two chips apart, not centred) and a log of the writes to the ports and the sound chips.
//
//   tb rom.bin frames out_prefix [key=value ...]
//   keys: dsw1 dsw2 sys p1 p2 (input ports) flip pause hadj vadj first every near
//         fast=1: also .s240, the sound at 240 kHz (48 kHz without a filter folds the chips' high tones down)
//         pauses=<number>: pauses at random, 1 to 60 frames long
//         coins=<seed> 60 presses of random length, 0.02 to 2 s, at random moments, of button=8 (coin) or 9
//         (service); inpause=1 presses only while the game stands still; stop=<frame> one pause of 12 s
//         still=<n> a pause of two pictures in every nth frame from first on; the picture that stands then is
//         written as .still and has to be the .ppm of that frame from a run without pauses
//         script=<file> log=<file> state=<file> vtrace=<file> tfirst tlast
//
// script is a text file with lines "frame name value" that change an input, or
// "frame ram address value" that change the main memory.
// vtrace lists the writes to the picture memory in frames tfirst to tlast, with
// the line and dot the picture is at.
// Frames and times count only while the game runs, so a run with pauses has
// to give the same files as one without.
// state shows one picture from a memory dump, with the processors stopped.
#include "Vtop.h"
#include "Vtop___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cmath>
#include <algorithm>
#include <map>
#include <string>
#include <vector>
#include <fstream>
#include <sstream>

const int STATE = 0x1D05;

int main(int argc, char **argv)
{
	if (argc < 4) { fprintf(stderr, "usage: tb rom frames prefix [key=value]\n"); return 2; }
	std::map<std::string, long> opt = {{"flip",0},{"first",0},{"every",1},{"hadj",0},{"vadj",0},{"pause",0},{"pauses",0},{"fast",0},{"near",0},{"tfirst",0},{"tlast",-1},{"dsw1",0},{"dsw2",8},{"sys",0xff},{"p1",0xff},{"p2",0xff}};
	std::multimap<long, std::pair<std::string,long>> script;
	std::multimap<long, std::pair<int,int>> pokes;
	std::string state; FILE *log = nullptr, *vt = nullptr;
	for (int i = 4; i < argc; i++) {
		std::string a = argv[i]; size_t e = a.find('=');
		std::string k = a.substr(0, e), v = a.substr(e + 1);
		if (k == "script") {
			std::ifstream f(v); std::string line;
			while (std::getline(f, line)) {
				std::istringstream s(line); long fr; std::string n, val, v2;
				if (!(s >> fr >> n >> val)) continue;
				if (n == "ram") { if (s >> v2) pokes.insert({fr, {(int)strtol(val.c_str(), 0, 0), (int)strtol(v2.c_str(), 0, 0)}}); }
				else script.insert({fr, {n, strtol(val.c_str(), 0, 0)}});
			}
		}
		else if (k == "log") log = fopen(v.c_str(), "w");
		else if (k == "vtrace") vt = fopen(v.c_str(), "w");
		else if (k == "state") state = v;
		else opt[k] = strtol(v.c_str(), 0, 0);
	}
	std::vector<unsigned char> rom(0x12100, 0);
	FILE *f = fopen(argv[1], "rb");
	if (!f) { perror(argv[1]); return 2; }
	size_t n = fread(rom.data(), 1, rom.size(), f); fclose(f);
	if (n != rom.size()) fprintf(stderr, "warning: rom image is %zu bytes\n", n);

	long frames = atol(argv[2]);
	std::string prefix = argv[3];
	auto *t = new Vtop;
	auto *r = t->rootp;
	auto apply = [&]() {
		t->dsw1 = opt["dsw1"]; t->dsw2 = opt["dsw2"]; t->in_system = opt["sys"]; t->in_p1 = opt["p1"]; t->in_p2 = opt["p2"];
		t->osd_flip = opt["flip"]; t->pause = opt["pause"];
		t->h_adj = opt["hadj"] & 15; t->v_adj = opt["vadj"] & 15;
	};
#define B(x) r->top__DOT__board__DOT__##x
#define MEM(m) r->top__DOT__board__DOT__##m##__DOT__mem
	bool pic = true;                    // the picture circuit stands still in frames nobody will see
	auto tick = [&]() {
		int c = t->count_o; bool rst = !B(rst_n);
		t->clk = 0; t->cpu_clk = 0; t->scpu_clk = 0; t->bus_clk = 0; t->snd_clk = 0; t->pic_clk = 0; t->eval();
		t->clk = 1; t->cpu_clk = rst || (c & 7) == 7; t->scpu_clk = rst || (c & 15) == 15; t->bus_clk = rst || (c & 7) == 4 || (c & 7) == 5;
		t->snd_clk = rst || (c & 7) == 0; t->pic_clk = pic; t->eval();
	};

	auto step = [&](long n) { auto q = script.equal_range(n); for (auto i = q.first; i != q.second; ++i) opt[i->second.first] = i->second.second;
		auto p = pokes.equal_range(n); for (auto i = p.first; i != p.second; ++i) MEM(main_ram)[i->second.first & 0x3ff] = i->second.second; apply(); };
	step(0); t->reset = 1;
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); }
	t->rom_wr = 0;
	for (int i = 0; i < 200; i++) tick();
	std::vector<unsigned char> st;
	if (state.size()) {                 // 3 x 800 sprites, 400 background, 100 text, 4 registers, latch
		f = fopen(state.c_str(), "rb"); st.resize(STATE); if (!f || fread(st.data(), 1, st.size(), f) != st.size()) { perror("state"); return 2; }
		for (int i = 0; i < 0x800; i++) { MEM(objx_ram)[i] = st[i]; MEM(objt_ram)[i] = st[0x800 + i]; MEM(obja_ram)[i] = st[0x1000 + i]; }
		for (int i = 0; i < 0x400; i++) MEM(back_ram)[i] = st[0x1800 + i];
		for (int i = 0; i < 0x100; i++) MEM(text_ram)[i] = st[0x1C00 + i];
	}
	else {                              // MAME starts at the beginning of the blanking, so do we
		while (!B(vbl_start)) tick();
		t->reset = 0;
	}

	FILE *au = fopen((prefix + ".s16").c_str(), "wb"), *a2 = fopen((prefix + ".ay12").c_str(), "wb"), *a3 = opt["fast"] ? fopen((prefix + ".s240").c_str(), "wb") : nullptr;
	std::vector<unsigned char> img; long fr = 0; bool pvb = t->vblank, phs = false, pvs = false, phb = true, prst = false;
	const double hz = 60e6; int reg[2] = {0, 0}; bool psw = false;
	long clk = 0, game = 0, toggle = 0, pauses = 0; bool cut = false; unsigned rnd = opt["pauses"];
	long still = 0, still_at = -1;
	unsigned held = 0, crnd = opt["coins"]; long moved = 0, stopped = 0, next = 0; bool down = false; int pressed = 0, quiet = 0; double shortest = 9, longest = 0;
	t->use_joy = 0; t->joy = 0;
	long over = 0, vs_first = -1, vs_dots = 0, vs_count = 0, dots = 0;
	long last_hs = 0, last_vs = 0, hs_period = 0, vs_period = 0, w = 0, width = 0, lines = 0;
	long first = opt["first"], every = opt["every"];
	auto shown = [&](long k) { return k >= first && (k - first) % every == 0; };
	pic = shown(0);
	while (fr < frames) {
		if (st.size()) { for (int i = 0; i < 4; i++) B(vreg)[i] = st[0x1D00 + i]; B(latch) = st[0x1D04]; }
		bool ce = t->ce_pix; unsigned before = t->rgb | t->hblank << 24 | t->vblank << 25 | t->hsync << 26 | t->vsync << 27;
		if (ce) { if (before != held && clk > 8) moved++; } // what a receiver takes at this edge: must be what came out after the last one
		tick(); clk++;
		if (ce) held = t->rgb | t->hblank << 24 | t->vblank << 25 | t->hsync << 26 | t->vsync << 27;
		bool run = B(run); game += run; cut |= !run;
		if (opt["pauses"]) {
			auto dice = [&](long n) { rnd = rnd * 1103515245u + 12345u; return (long)((rnd >> 8) % n); };
			if (!toggle) toggle = clk + 20 * 993504L + dice(60 * 993504L);
			if (clk == toggle) { opt["pause"] = !opt["pause"]; pauses += opt["pause"]; apply(); toggle = clk + 1 + dice((opt["pause"] ? 60 : 90) * 993504L); }
		}
		if (opt["still"] && fr >= first && fr % opt["still"] == 0 && fr != still_at) { still_at = fr; still = 0; opt["pause"] = 1; apply(); }
		if (opt["stop"] && fr == opt["stop"] && !stopped) { stopped = clk; opt["pause"] = 1; apply(); }
		if (stopped > 0 && clk == stopped + 12 * 60000000L) { opt["pause"] = 0; apply(); }
		if (opt["coins"]) {
			auto dice = [&](double a, double b) { crnd = crnd * 1103515245u + 12345u; return a + (b - a) * ((crnd >> 8 & 0xffff) / 65536.0); };
			if (!next && fr >= 600) { next = clk + (long)(dice(.05, .5) * 60e6); t->use_joy = 1; }
			if (next && clk >= next && (down || pressed < 60) && (down || !opt["inpause"] || !run)) {
				if (down) { t->joy = 0; down = false; next = clk + (long)(dice(.05, .5) * 60e6); }
				else { double len = .02 * pow(100, dice(0, 1)); t->joy = 1 << opt["button"]; down = true; pressed++; shortest = std::min(shortest, len); longest = std::max(longest, len); if (!run) quiet++; next = clk + (long)(len * 60e6); }
			}
		}
		if (a3 && run && game % 250 == 0) { short s = (short)t->audio; fwrite(&s, 2, 1, a3); }
		if (run && game % 1250 == 0) { short s = (short)t->audio; fwrite(&s, 2, 1, au); short q[2] = {(short)(B(ay1_sound) * 16), (short)(B(ay2_sound) * 16)}; fwrite(q, 2, 2, a2); }
		if (log) {
			if (B(wr_sound)) fprintf(log, "%.6f sound %02X\n", game / hz, B(mdo));
			if (B(wr_bf) && B(ma) & 4) fprintf(log, "%.6f reg%d %02X\n", game / hz, B(ma) & 3, B(mdo));
			if (B(wr_latch)) fprintf(log, "%.6f latch%d %d\n", game / hz, B(ma) >> 4 & 7, B(mdo) & 1);
			bool sw = B(swr);
			if (sw && !psw) {
				int a = B(sa) >> 12, d = B(sdo);
				if (a == 5) reg[0] = d & 15; else if (a == 7) reg[1] = d & 15;
				else if (a == 4) fprintf(log, "%.6f ay1%X %02X\n", game / hz, reg[0], d);
				else if (a == 6) fprintf(log, "%.6f ay2%X %02X\n", game / hz, reg[1], d);
			}
			psw = sw;
		}
		if (B(vbl_start) && run) {
			if (opt["near"] && fr > 10 && (fr + 4) % opt["near"] < 9) {      // memory as in the captures of cap.lua
				char name[600]; snprintf(name, sizeof name, "%s_%05ld.ram", prefix.c_str(), fr);
				FILE *o = fopen(name, "wb");
				for (int i = 0; i < 0x800; i++) fputc(MEM(objx_ram)[i], o);
				for (int i = 0; i < 0x800; i++) fputc(MEM(objt_ram)[i], o);
				for (int i = 0; i < 0x800; i++) fputc(MEM(obja_ram)[i], o);
				for (int i = 0; i < 0x400; i++) fputc(MEM(back_ram)[i], o);
				for (int i = 0; i < 0x100; i++) fputc(MEM(text_ram)[i], o);
				for (int i = 0; i < 4; i++) fputc(B(vreg)[i], o);
				fputc(B(latch), o); fclose(o);
				snprintf(name, sizeof name, "%s_%05ld.main", prefix.c_str(), fr);
				o = fopen(name, "wb"); for (int i = 0; i < 0x400; i++) fputc(MEM(main_ram)[i], o); fclose(o);
			}
			step(fr);                   // inputs change where MAME changes them: at the interrupt, not when the picture ends
		}
		if (vt && fr >= opt["tfirst"] && fr <= opt["tlast"] && B(wr) && B(ma) >= 0xa000)
			fprintf(vt, "%ld %d %d %04X %02X\n", fr, B(v), B(h), B(ma), B(mdo));
		bool rst = B(rst_n);
		if (prst && !rst) printf("reset in frame %ld\n", fr);
		prst = rst;
		if (!ce) continue;
		if (fr > 0) {   // where the syncs are, from the second picture on, when the position has been taken over
			if (t->vblank && !pvb) dots = 0; else dots++;
			over += (t->hsync && !t->hblank) + (t->vsync && !t->vblank); vs_dots += t->vsync;
			if (t->vsync && !pvs) { vs_count++; vs_first = dots; }
		}
		if (t->hsync && !phs) { hs_period = clk - last_hs; last_hs = clk; }
		if (t->vsync && !pvs) { vs_period = clk - last_vs; last_vs = clk; }
		if (!t->hblank && !t->vblank) {
			if (pic) { img.push_back(t->rgb >> 16); img.push_back(t->rgb >> 8); img.push_back(t->rgb); } w++;
		}
		if (t->hblank && !phb && !t->vblank) { width = w; w = 0; lines++; }
		if (t->vblank && !pvb) {
			if (shown(fr) && !cut && width * lines * 3 == (long)img.size()) {
				char name[600]; snprintf(name, sizeof name, "%s_%05ld.ppm", prefix.c_str(), fr);
				FILE *o = fopen(name, "wb"); fprintf(o, "P6 %ld %ld 255\n", width, lines);
				fwrite(img.data(), 1, img.size(), o); fclose(o);
			}
			if (opt["still"] && !run && ++still == 2) {   // the second picture of a pause is all from standing memory
				char name[600]; snprintf(name, sizeof name, "%s_%05ld.still", prefix.c_str(), fr);
				FILE *o = fopen(name, "wb"); fprintf(o, "P6 %ld %ld 255\n", width, lines);
				fwrite(img.data(), 1, img.size(), o); fclose(o);
				opt["pause"] = 0; apply();
			}
			img.clear(); lines = 0; w = 0; cut = !run; if (run) fr++;
			pic = shown(fr) || opt["still"];
		}
		phs = t->hsync; pvs = t->vsync; pvb = t->vblank; phb = t->hblank;
	}
	printf("%ld times the output changed between two ce_pix\n", moved);
	if (opt["coins"]) {
		printf("%d presses, %.3f to %.3f s, %d of them begun in a pause; credits (bytes with that number):", pressed, shortest, longest, quiet);
		for (int i = 0; i < 0x400; i++) if (MEM(main_ram)[i] == (pressed / 10 * 16 + pressed % 10)) printf(" %04X", 0x8000 + i);
		printf("\n");
	}
	fclose(au); fclose(a2); if (a3) fclose(a3); if (log) fclose(log); if (vt) fclose(vt);
	if (opt["pauses"]) printf("%ld pauses, %ld frames shown, %ld of the game\n", pauses, clk / 993504, fr);
	printf("syncs: %ld dots inside the picture; vsync begins %.2f lines after the last line, %ld pulses, %ld dots\n", over, vs_first / 474., vs_count, vs_dots);
	printf("hsync %.3f kHz, vsync %.3f Hz, width %ld\n", hz / 1000 / hs_period, hz / vs_period, width);
	return 0;
}
