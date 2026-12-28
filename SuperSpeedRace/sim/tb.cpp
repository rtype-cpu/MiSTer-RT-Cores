// Runs the board and saves the same things as cap.lua.
// tb rom frames prefix [key=value]
//   mame=1  draw as MAME does      first= every=  frames to save     script=file  lines "frame name value"
//   pix=1   save the board's pixels (colour numbers) and memory      rgb=1  save the monitor picture
//   log=f   writes to the ports    wav=1  save the sound (48 kHz, s16)
#include "Vtop.h"
#include "Vtop___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <fstream>
#include <map>
#include <sstream>
#include <string>
#include <vector>
#define B(x) r->top__DOT__board__DOT__##x
typedef std::vector<unsigned char> bytes;

int main(int argc, char **argv)
{
	if (argc < 4) return 2;
	std::map<std::string, long> opt = {{"first",1},{"every",1},{"mame",0},{"pix",0},{"rgb",0},{"wav",0},{"raw",1},{"dsw",0x28},{"panel",1}};
	std::multimap<long, std::pair<std::string,long>> script; FILE *log = nullptr;
	for (int i = 4; i < argc; i++) {
		std::string a = argv[i]; size_t e = a.find('='); std::string k = a.substr(0, e), v = a.substr(e + 1);
		if (k == "script") { std::ifstream f(v); if (!f) { perror(v.c_str()); return 2; } std::string l; while (std::getline(f, l)) { std::istringstream s(l); long fr; std::string n, x; if (s >> fr >> n >> x) script.insert({fr, {n, strtol(x.c_str(), 0, 0)}}); } }
		else if (k == "log") log = fopen(v.c_str(), "w");
		else opt[k] = strtol(v.c_str(), 0, 0);
	}
	bytes rom(0x2800, 0); FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) { perror(argv[1]); return 2; } fclose(f);
	long frames = atol(argv[2]); std::string prefix = argv[3];
	auto *t = new Vtop; auto *r = t->rootp;
	auto apply = [&]() {
		t->dsw = opt["dsw"]; t->as_mame = opt["mame"]; t->raw = opt["raw"]; t->steer = opt["steer"] & 63; t->pedal = opt["pedal"]; t->gear_in = !opt["gear"];
		t->coin = opt["coin"]; t->tilt = opt["tilt"]; t->pause = opt["pause"]; t->joy = opt["joy"]; t->stick_l = opt["stick"]; t->stick_r = opt["stickr"]; t->paddle = opt["paddle"];
		t->spinner = opt["spinner"]; t->mouse = opt["mouse"]; t->direct = opt["direct"]; t->panel_on = opt["panel"]; t->flip = opt["flip"]; t->pastel = opt["pastel"]; t->h_adj = opt["hadj"] & 15; t->v_adj = opt["vadj"] & 15; t->shorter = opt["shorter"];
	};
	bool want_f = opt["rgb"] || opt["timing"], want_s = opt["wav"];
	auto tick = [&]() { bool c = t->c_step; t->clk = t->c_clk = t->f_clk = t->s_clk = 0; t->eval(); t->clk = 1; t->c_clk = c; t->f_clk = want_f; t->s_clk = want_s; t->eval(); };
	auto run_script = [&](long fr) { auto q = script.equal_range(fr); for (auto i = q.first; i != q.second; ++i) { if (!i->second.first.compare(0, 4, "poke")) B(main_ram__DOT__mem)[strtol(i->second.first.c_str() + 4, 0, 16) & 511] = i->second.second; else opt[i->second.first] = i->second.second; } apply(); };
	run_script(0); t->reset = 1;
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); }
	t->rom_wr = 0;
	while (!B(vb_start)) tick();
	tick(); t->reset = 0;                 // the machine starts where a picture ends, as in MAME
	auto save = [&](long fr, const char *e, const unsigned char *d, size_t n) { char nm[600]; snprintf(nm, sizeof nm, "%s_%05ld.%s", prefix.c_str(), fr, e); FILE *o = fopen(nm, "wb"); fwrite(d, 1, n, o); fclose(o); };
	FILE *au = opt["wav"] ? fopen((prefix + ".s16").c_str(), "wb") : nullptr;
	const double hz = 315e6 / 5.5; double next_au = 0;
	bytes img(375 * 248, 0), scr; long fr = 0, clk = 0, lhs = 0, lvs = 0, hp = 0, vp = 0, w = 0, width = 0, lines = 0, height = 0;
	bool pvb = true, phs = false, pvs = false, phb = true, prst = false;
	long first = opt["first"], every = opt["every"]; long resets = 0, hsl = 0, vsl = 0, hsw = 0, vsw = 0, hfp = 0, lastact = 0;
	while (fr < frames) {
		if (B(pix_ce) && B(pix_on)) img[B(pix_y) * 375 + B(pix_x)] = B(pix);
		if (B(vb_start)) {
			fr++;
			if (opt["pix"] && fr >= first && (fr - first) % every == 0) { save(fr, "idx", img.data(), img.size()); save(fr, "ram", &B(main_ram__DOT__mem)[0], 512); }
			if (log) fprintf(log, "%ld %.6f F\n", fr, clk / hz);
			run_script(fr);
		}
		if (log && B(iow)) fprintf(log, "%ld %.6f %02X %02X\n", fr, clk / hz, B(a) & 255, B(do_cpu));
		if (log && B(mwr) && (B(a) >> 8) == 0x7F) fprintf(log, "%ld %.6f %04X %02X\n", fr, clk / hz, B(a), B(do_cpu));
		if (prst && !B(rst_n)) resets++; prst = B(rst_n);
		tick(); clk++;
		if (au && clk / hz >= next_au) { short s = (short)t->audio; fwrite(&s, 2, 1, au); next_au += 1 / 48000.0; }
		if (!want_f || !t->ce_pix) continue;
		if (t->hsync && !phs) { hp = clk - lhs; lhs = clk; hfp = clk - lastact; } if (!t->hsync && phs) hsw = clk - lhs;
		if (t->vsync && !pvs) { vp = clk - lvs; lvs = clk; } if (!t->vsync && pvs) vsw = clk - lvs;
		if (!t->hblank && !t->vblank) { if (opt["rgb"]) { scr.push_back(t->rgb >> 16); scr.push_back(t->rgb >> 8); scr.push_back(t->rgb); } w++; }
		if (!t->hblank) lastact = clk;
		if (t->hblank && !phb && !t->vblank) { width = w; w = 0; lines++; }
		if (t->vblank && !pvb) {
			height = lines;
			if (opt["rgb"] && fr > first && (fr - 1 - first) % every == 0) save(fr - 1, "rgb", scr.data(), scr.size());
			scr.clear(); w = 0; lines = 0;
		}
		phs = t->hsync; pvs = t->vsync; pvb = t->vblank; phb = t->hblank;
	}
	if (au) fclose(au); if (log) fclose(log);
	if (!want_f) return 0;
	printf("hsync %.3f kHz %.2f us (front %.2f us), vsync %.3f Hz %.1f lines, %ld x %ld, resets %ld\n", hz / 1000 / hp, hsw / hz * 1e6, hfp / hz * 1e6, hz / vp, (double)vsw / hp, width, height, resets);
	return 0;
}
