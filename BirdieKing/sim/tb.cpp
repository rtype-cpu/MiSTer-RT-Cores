// Runs the board with a ROM image and records it in the format of mame_capture.lua.
//
//   tb rom.bin frames out_prefix [key=value ...]
//   keys: game3 dswa dswb dswc raw hadj vadj phase late reset hang ram script audio first solo
//   solo: 0-5 = only channel A, B, C of sound chip 1 or 2, no DAC
//   late: 1 = the script acts as late as in MAME
//   reset: reset button after this picture. hang: after this picture the interrupt routine is an endless loop, until the watchdog acts
//   ram: from this picture on also log the writes to the work RAM
//   phase: H and V position (V * 1000 + H) at which the CPUs leave their reset
//
// prefix.rgb.gz    pictures, 256 x 224, 24 bit, from frame "first" on
// prefix.state.gz  for each picture, at its first line: tile RAM, last byte written to ports 00-0F,
//                  then 1 if any of that was changed while the picture was drawn, and the flip state
// prefix.log .snd  port writes, collision reads and sound chip writes with the CPU clock
// prefix.s16       sound, 48 kHz (audio=1)
#include "Vbirdieking_board.h"
#include "Vbirdieking_board___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <fstream>
#include <map>
#include <sstream>
#include <string>
#include <vector>
#define B(x) r->birdieking_board__DOT__##x
#define S(x) r->birdieking_board__DOT__sound__DOT__##x

int main(int argc, char **argv)
{
	if (argc < 4) { fprintf(stderr, "usage: tb rom frames prefix [key=value]\n"); return 2; }
	std::map<std::string, long> opt = {{"game3",0},{"dswa",0x7e},{"dswb",0},{"dswc",0x7b},{"raw",0},{"hadj",0},{"vadj",0},
		{"phase",-1},{"late",0},{"reset",-1},{"hang",-1},{"ram",-1},{"audio",0},{"first",0},{"solo",-1},{"in0",0},{"in1",0},{"x0",0},{"y0",0},{"x1",0},{"y1",0}};
	std::multimap<long, std::pair<std::string, long>> script;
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
		else opt[k] = strtol(v.c_str(), 0, 0);
	}
	std::vector<unsigned char> rom(0x14220, 0);
	FILE *f = fopen(argv[1], "rb");
	if (!f) { perror(argv[1]); return 2; }
	if (fread(rom.data(), 1, rom.size(), f) != rom.size()) fprintf(stderr, "warning: rom image is short\n");
	fclose(f);

	long frames = atol(argv[2]);
	std::string p = argv[3];
	auto *t = new Vbirdieking_board;
	auto *r = t->rootp;
	auto apply = [&]() {
		t->in0 = opt["in0"]; t->in1 = 0xff ^ opt["in1"];
		t->dsw_a = opt["dswa"]; t->dsw_b = opt["dswb"]; t->dsw_c = opt["dswc"];
		t->track_x0 = opt["x0"]; t->track_y0 = opt["y0"]; t->track_x1 = opt["x1"]; t->track_y1 = opt["y1"];
		t->sound_raw = opt["raw"]; t->h_adj = opt["hadj"] & 15; t->v_adj = opt["vadj"] & 15;
	};
	auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	auto patch = [&](int a, int d) { t->rom_wr = 1; t->rom_addr = a; t->rom_data = d; tick(); t->rom_wr = 0; };
	t->game3 = opt["game3"]; t->reset = 1; apply();
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); }
	t->rom_wr = 0;
	for (int i = 0; i < 2000; i++) tick();
	if (opt["phase"] >= 0) while (B(h) != opt["phase"] % 1000 || B(v) != opt["phase"] / 1000) tick();
	while ((B(div) & 63) != 63) tick();
	tick();
	t->reset = 0;

	FILE *pic = popen(("gzip -1 > " + p + ".rgb.gz").c_str(), "w");
	FILE *st = popen(("gzip -1 > " + p + ".state.gz").c_str(), "w");
	FILE *lg = fopen((p + ".log").c_str(), "w"), *sn = fopen((p + ".snd").c_str(), "w");
	FILE *au = opt["audio"] ? fopen((p + ".s16").c_str(), "wb") : nullptr;
	std::vector<unsigned char> img, vram(2048, 0), state;
	unsigned char reg[16] = {0};
	bool pvb = true, phs = false, pvs = false, pay = false, pram = false, dirty = false, turned = false;
	const long opt_solo = opt["solo"];
	long clk = 0, fr = 0, dogs = 0, hs = 0, vs = 0, hsp = 0, vsp = 0; int pdog = 0;
	while (fr < frames) {
		bool ce = t->ce_pix;
		tick(); clk += STEP;
		if (opt_solo >= 0) {
			for (int i = 0; i < 3; i++) {
				if (opt_solo != i) S(ay1__DOT__u_jt49__DOT__regarray)[8 + i] = 0;
				if (opt_solo != i + 3) S(ay2__DOT__u_jt49__DOT__regarray)[8 + i] = 0;
			}
			S(ay2__DOT__u_jt49__DOT__regarray)[14] = 0;
		}
		long c = clk / 16;
		if (B(vram_cs) && !B(wr_n)) {
			int a = B(a) & 0x7ff, d = B(dout);
			if (vram[a] != d) { vram[a] = d; dirty = true; }
		}
		if (opt["ram"] >= 0 && fr >= opt["ram"]) {
			bool w = B(ram_cs) && !B(wr_n);
			if (w && !pram) fprintf(lg, "%ld M %04x %02x\n", c, B(a), B(dout));
			pram = w;
		}
		if (B(out)) {
			int a = B(a) & 0xff, d = B(dout);
			if (a < 16) { if (a < 6 || (a >= 8 && a <= 10)) dirty = true; reg[a] = d; }
			if (a != 7) fprintf(lg, "%ld W %02x %02x\n", c, a, d);
		}
		static int din; if (B(io_rd)) din = B(din);
		if (B(in_end) && ((B(a_out) >= 7 && B(a_out) < 32) || B(a_out) == 0x2f)) fprintf(lg, "%ld R %02x %02x\n", c, B(a_out), din);
		if (S(ay_wr) && !pay) fprintf(sn, "%ld %04x %02x\n", c, S(a), S(dout));
		pay = S(ay_wr);
		if (B(wd_reset) && !pdog) {
			dogs++; fprintf(lg, "# watchdog %ld\n", c);
			if (opt["hang"] >= 0) for (int i = 0x38; i < 0x3b; i++) patch(i, rom[i]);
		}
		pdog = B(wd_reset);
		if (au && clk % 1000 == 0) { short s = (short)t->audio; fwrite(&s, 2, 1, au); }
		if (!ce) continue;
		if (B(v) == 272 && B(h) == 1) {
			state = vram; state.insert(state.end(), reg, reg + 16); dirty = false;
		}
		if (t->hsync && !phs) { hsp = clk - hs; hs = clk; }
		if (t->vsync && !pvs) { vsp = clk - vs; vs = clk; }
		if (!t->hblank && !t->vblank) { if (img.empty()) turned = B(flip); img.push_back(t->rgb >> 16); img.push_back(t->rgb >> 8); img.push_back(t->rgb); }
		if (t->vblank && !pvb) {
			if (img.size() == 256 * 224 * 3 && !state.empty()) {
				if (fr >= opt["first"]) {
					fwrite(img.data(), 1, img.size(), pic);
					state.push_back(dirty); state.push_back(turned);
					fwrite(state.data(), 1, state.size(), st);
				}
				fr++;
				// in MAME a button acts one picture later than a trackball
				for (long analog = 0; analog < 2; analog++) {
					auto e = script.equal_range(fr - opt["late"] * (1 - analog));
					for (auto i = e.first; i != e.second; ++i) if ((i->second.first[0] != 'i') == analog) opt[i->second.first] = i->second.second;
				}
				apply();
				if (fr == opt["reset"]) { t->reset = 1; for (int i = 0; i < 640; i++) { tick(); clk += STEP; } t->reset = 0; fprintf(lg, "# reset %ld\n", clk / 16); }
				if (fr == opt["hang"]) { patch(0x38, 0xf3); patch(0x39, 0x18); patch(0x3a, 0xfe); fprintf(lg, "# hang %ld\n", clk / 16); }
			}
			img.clear();
		}
		phs = t->hsync; pvs = t->vsync; pvb = t->vblank;
	}
	pclose(pic); pclose(st); fclose(lg); fclose(sn); if (au) fclose(au);
	printf("hsync %.3f kHz, vsync %.3f Hz, watchdog resets %ld\n", 48000.0 / hsp, 48000000.0 / vsp, dogs);
	return 0;
}
