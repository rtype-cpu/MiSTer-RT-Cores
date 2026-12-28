// Runs the board with a ROM image and writes frames (PPM), sound (s16le at
// 48 kHz) and a log of the writes to the latch and the sound circuit.
//
//   tb rom.bin game frames out_prefix [key=value ...]
//   keys: p0 ... p7 (input ports) flip pause hadj vadj first every
//         script=<file> log=<file> ram=<frame> state=<file>
//
// script is a text file with lines "frame name value" that change an input.
// ram writes the memories at the end of that frame's picture.
// snd120=1 gives the sound CPU 120 interrupts a second instead of two a picture,
// phase=<microseconds> moves them, hold=1 keeps an interrupt that waits when the program switches them off.
// trace=1 puts every memory write of both processors in the log.
// ramlog=<file> writes the work memory at the end of every picture.
// save=<frame> file=<file> keeps the whole board at the end of that frame, load=<file> goes on from there.
// vram=<file> writes the picture memories at the end of every picture, each block can be shown with state=.
// rpause=<n> pauses n times at random clocks, for 8 to 20 pictures, 15 to 35 pictures apart, from picture pfrom on.
// sums=<file> has a line per picture: number, checksum, paused all the time or not, writes of both processors.
// state shows one picture from a memory dump, with the CPUs stopped.
#include "Vwiping_board.h"
#include "Vwiping_board___024root.h"
#include "verilated.h"
#include "verilated_save.h"
#include <cstdio>
#include <cstdlib>
#include <map>
#include <string>
#include <vector>
#include <fstream>
#include <sstream>

int main(int argc, char **argv)
{
	if (argc < 5) { fprintf(stderr, "usage: tb rom game frames prefix [key=value]\n"); return 2; }
	std::map<std::string, long> opt = {{"flip",0},{"first",0},{"every",1},{"hadj",0},{"vadj",0},{"pause",0},{"ram",-1},{"save",-1}};
	std::multimap<long, std::pair<std::string,long>> script;
	std::string state, file, from; FILE *log = nullptr, *ramlog = nullptr, *vram = nullptr, *sums = nullptr;
	for (int i = 5; i < argc; i++) {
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
		else if (k == "ramlog") ramlog = fopen(v.c_str(), "wb");
		else if (k == "vram") vram = fopen(v.c_str(), "wb");
		else if (k == "sums") sums = fopen(v.c_str(), "w");
		else if (k == "state") state = v;
		else if (k == "file") file = v;
		else if (k == "load") from = v;
		else opt[k] = strtol(v.c_str(), 0, 0);
	}
	std::vector<unsigned char> rom(0x20c00, 0);
	FILE *f = fopen(argv[1], "rb");
	if (!f) { perror(argv[1]); return 2; }
	size_t n = fread(rom.data(), 1, rom.size(), f); fclose(f);
	if (n != rom.size()) fprintf(stderr, "warning: rom image is %zu bytes\n", n);

	long frames = atol(argv[3]);
	std::string prefix = argv[4];
	auto *t = new Vwiping_board;
	auto *r = t->rootp;
	auto apply = [&]() {
		unsigned long long p = 0;
		for (int i = 0; i < 8; i++) p |= (unsigned long long)(opt["p" + std::to_string(i)] & 255) << (8 * i);
		t->ports = p; t->osd_flip = opt["flip"]; t->pause = opt["pause"];
		t->h_adj = opt["hadj"] & 15; t->v_adj = opt["vadj"] & 15;
	};
	auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };

	for (auto &e : script) if (e.first <= 0) opt[e.second.first] = e.second.second;
	apply(); t->game = atoi(argv[2]); t->reset = 1;
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); }
	t->rom_wr = 0;
	for (int i = 0; i < 200; i++) tick();
#define MEM(m) r->wiping_board__DOT__##m##__DOT__mem
	std::vector<unsigned char> st;
	if (state.size()) {                 // 400 characters, 400 colours, 400 sprites, 800 background, latch, scroll x2, bank
		f = fopen(state.c_str(), "rb"); st.resize(0x1404); if (!f || fread(st.data(), 1, st.size(), f) != st.size()) { perror("state"); return 2; }
		for (int i = 0; i < 0x400; i++) { MEM(char_ram)[i] = st[i]; MEM(attr_ram)[i] = st[0x400 + i]; MEM(spr_ram)[i] = st[0x800 + i]; }
		for (int i = 0; i < 0x800; i++) MEM(back_ram)[i] = st[0xc00 + i];
	}
	else t->reset = 0;

	FILE *au = fopen((prefix + ".s16").c_str(), "wb");
	std::vector<unsigned char> img; long fr = 0; bool pvb = true, phs = false, pvs = false, phb = true, prst = false;
	long clk = 0, last_hs = 0, last_vs = 0, hs_period = 0, vs_period = 0, w = 0, width = 0, lines = 0;
	long first = opt["first"], every = opt["every"];
	if (from.size()) {
		VerilatedRestore o; o.open(from.c_str()); vluint64_t a, b; o >> *t; o >> a >> b; o.close(); fr = a; clk = b;
		for (auto &e : script) if (e.first <= fr) opt[e.second.first] = e.second.second;
		apply(); pvb = t->vblank; phb = t->hblank; phs = t->hsync; pvs = t->vsync;
	}
	const double opt_phase = opt["phase"];
	long frame_clk = clk, snd_n = (long)((fr * 16500.0 - opt_phase) * 120e-6 + 1); r->wiping_board__DOT__snd_free = opt["snd120"]; r->wiping_board__DOT__int_hold = opt["hold"];
	const bool snd120 = opt["snd120"], trace = log && opt["trace"];
	long left = opt["rpause"], pnext = left ? opt["pfrom"] * 811008L + rand() % 811008 : -1, mw = 0, sw = 0; bool all_paused = false; srand(opt["pseed"]);
	while (fr < frames) {
		if (clk >= pnext && pnext >= 0) {
			opt["pause"] = !opt["pause"]; t->pause = opt["pause"]; if (!opt["pause"]) left--;
			pnext = left ? clk + (opt["pause"] ? 8 + rand() % 12 : 15 + rand() % 20) * 811008L + rand() % 811008 : -1;
		}
		all_paused &= t->pause; mw += r->wiping_board__DOT__mwr_new; sw += r->wiping_board__DOT__swr_new;
		if (st.size()) {
			r->wiping_board__DOT__latch = st[0x1400]; r->wiping_board__DOT__scroll = st[0x1401] | (st[0x1402] & 1) << 8; r->wiping_board__DOT__bank = st[0x1403] & 15;
		}
		// 120 Hz without a link to the picture, as MAME does it
		r->wiping_board__DOT__snd_tick = 0;
		if (snd120) {
			double us = fr * 16500.0 + (clk - frame_clk) / 49.152; long n = (long)((us - opt_phase) * 120e-6 + 1);
			if (n != snd_n) r->wiping_board__DOT__snd_tick = 1;
			snd_n = n;
		}
		bool ce = t->ce_pix;
		tick(); clk++;
		if (clk % 1024 == 0) { short s = (short)t->audio; fwrite(&s, 2, 1, au); }
		if (trace && r->wiping_board__DOT__mwr_new) fprintf(log, "%ld %ld W %04x %02x\n", fr, clk, r->wiping_board__DOT__ma, r->wiping_board__DOT__mdo);
		if (trace && r->wiping_board__DOT__swr_new) fprintf(log, "%ld %ld X %04x %02x\n", fr, clk, r->wiping_board__DOT__sa, r->wiping_board__DOT__sdo);
		if (log) {
			if (r->wiping_board__DOT__mwr_new && (r->wiping_board__DOT__ma >> 12) == 10)
				fprintf(log, "%ld %ld M %04x %02x\n", fr, clk, r->wiping_board__DOT__ma, r->wiping_board__DOT__mdo);
			if (r->wiping_board__DOT__swr_new && r->wiping_board__DOT__sa >= 0x4000 && (r->wiping_board__DOT__sa < 0x8000 || (r->wiping_board__DOT__sa >> 12) == 10))
				fprintf(log, "%ld %ld S %04x %02x\n", fr, clk, r->wiping_board__DOT__sa, r->wiping_board__DOT__sdo);
		}
		bool rst = r->wiping_board__DOT__rst_n;
		if (prst && !rst) printf("reset in frame %ld\n", fr);
		prst = rst;
		if (!ce) continue;
		if (t->hsync && !phs) { hs_period = clk - last_hs; last_hs = clk; }
		if (t->vsync && !pvs) { vs_period = clk - last_vs; last_vs = clk; }
		if (!t->hblank && !t->vblank) {
			img.push_back(t->rgb >> 16); img.push_back(t->rgb >> 8); img.push_back(t->rgb); w++;
		}
		if (t->hblank && !phb && !t->vblank) { width = w; w = 0; lines++; }
		if (t->vblank && !pvb) {
			if (fr >= first && (fr - first) % every == 0 && width * lines * 3 == (long)img.size()) {
				char name[600]; snprintf(name, sizeof name, "%s_%05ld.ppm", prefix.c_str(), fr);
				FILE *o = fopen(name, "wb"); fprintf(o, "P6 %ld %ld 255\n", width, lines);
				fwrite(img.data(), 1, img.size(), o); fclose(o);
			}
			if (fr == opt["ram"]) {
				FILE *o = fopen((prefix + ".ram").c_str(), "wb");
				for (int i = 0; i < 0x2000; i++) fputc(MEM(work)[i], o);
				for (int i = 0; i < 0x400; i++) fputc(MEM(char_ram)[i], o);
				for (int i = 0; i < 0x400; i++) fputc(MEM(attr_ram)[i], o);
				for (int i = 0; i < 0x800; i++) fputc(MEM(back_ram)[i], o);
				fclose(o);
			}
			if (ramlog) fwrite(&MEM(work)[0], 1, 0x2000, ramlog);
			if (vram) {
				fwrite(&MEM(char_ram)[0], 1, 0x400, vram); fwrite(&MEM(attr_ram)[0], 1, 0x400, vram); fwrite(&MEM(spr_ram)[0], 1, 0x400, vram); fwrite(&MEM(back_ram)[0], 1, 0x800, vram);
				int sc = r->wiping_board__DOT__scroll; fputc(r->wiping_board__DOT__latch, vram); fputc(sc, vram); fputc(sc >> 8, vram); fputc(r->wiping_board__DOT__bank, vram);
			}
			if (sums) { unsigned h = 2166136261u; for (unsigned char c : img) h = (h ^ c) * 16777619u; fprintf(sums, "%ld %08x %d %ld %ld\n", fr, h, all_paused, mw, sw); }
			all_paused = t->pause; mw = sw = 0;
			img.clear(); lines = 0; w = 0; fr++; frame_clk = clk;
			auto q = script.equal_range(fr);
			for (auto i = q.first; i != q.second; ++i) opt[i->second.first] = i->second.second;
			if (fr == opt["save"]) { VerilatedSave o; o.open(file.c_str()); vluint64_t a = fr, b = clk; o << *t; o << a << b; o.close(); }
			apply();
		}
		phs = t->hsync; pvs = t->vsync; pvb = t->vblank; phb = t->hblank;
	}
	fclose(au); if (log) fclose(log); if (ramlog) fclose(ramlog); if (vram) fclose(vram); if (sums) fclose(sums);
	printf("hsync %.3f kHz, vsync %.3f Hz, width %ld\n", 49152.0 / hs_period, 49152000.0 / vs_period, width);
	return 0;
}
