// Runs the board and writes pictures, memory, sound (s16le, 48 kHz) and writes of
// the program in the same form as mame_frames.lua.
//   tb rom.bin frames out_prefix [key=value ...]
//   keys: dsw sys btn dial1 dial2 (as the program reads them), joy joy1 usejoy opt (MiSTer controls), hadj vadj pause, script=<file>
//   shift: MAME is this many frames later, the script has the frames of MAME
//   script lines "frame key value"; keys spin0 spin1 mouse send one movement
//   lead: clocks between the end of the reset and the first frame start; late: clocks that inputs come after a frame start
//   nopic: no pictures
//   pauses=n seed=s: n pauses at random moments, of 1 clock to 4 pictures; rclk: the times in the log are clocks in which the board runs
//   save=n file=x: writes the state at the start of frame n and ends. load=<file>: goes on from there.
#include "Vtop.h"
#include "Vtop___024root.h"
#include "verilated.h"
#include "verilated_save.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <map>
#include <string>
#include <vector>
#include <fstream>
#include <sstream>
#define B(x) r->top__DOT__board__DOT__##x
#define DIV (SHORT ? 2 : 8)
const long FRAME = 264 * 384 * DIV;
typedef std::vector<unsigned char> bytes;
int main(int argc, char **argv)
{
	if (argc < 4) return 2;
	std::string load, file; std::map<std::string, long> o = {{"dsw",0xfe},{"sys",0x0f},{"btn",0x0f},{"lead",2*DIV},{"late",1}};
	std::multimap<long, std::pair<std::string,long>> script;
	for (int i = 4; i < argc; i++) {
		std::string a = argv[i]; size_t e = a.find('='); std::string k = a.substr(0, e), v = a.substr(e + 1);
		if (k == "script") {
			std::ifstream f(v); if (!f) { fprintf(stderr, "script\n"); return 2; } std::string line;
			while (std::getline(f, line)) { std::istringstream s(line); long fr; std::string n, val;
				if (s >> fr >> n >> val) script.insert({fr, {n, strtol(val.c_str(), 0, 0)}}); }
		} else if (k == "load") load = v; else if (k == "file") file = v; else o[k] = strtol(v.c_str(), 0, 0);
	}
	bytes rom(0x28e00, 0);
	FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) { fprintf(stderr, "rom\n"); return 2; } fclose(f);
	long frames = atol(argv[2]); std::string p = argv[3];
	auto *t = new Vtop; auto *r = t->rootp;
	auto apply = [&]() { t->dsw = o["dsw"]; t->sys = o["sys"]; t->btn = o["btn"]; t->dial1 = o["dial1"]; t->dial2 = o["dial2"];
		t->joy_0 = o["joy"]; t->joy_1 = o["joy1"]; t->stick0 = o["stick0"]; t->stick1 = o["stick1"]; t->pdl0 = o["pdl0"]; t->pdl1 = o["pdl1"]; t->opt = o["opt"];
		t->use_joy = o["usejoy"]; t->h_adj = o["hadj"] & 15; t->v_adj = o["vadj"] & 15; t->pause = o["pause"]; t->reset = o["reset"]; };
	auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	apply(); t->reset = 1;
	if (load.empty()) {
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); }
	t->rom_wr = 0;
	do { tick(); } while (!t->s_frame);     // MAME starts at the vertical blanking
	for (long i = 0; i < FRAME - o["lead"]; i++) tick();
	t->reset = 0;
	for (long i = 0; i <= o["lead"]; i++) tick();
	B(irq) = 0;
	}
	bytes img, last; long pics = 0; FILE *ix = fopen((p + ".idx").c_str(), "w"), *rw = fopen((p + ".raw").c_str(), "wb");
	FILE *au = fopen((p + ".s16").c_str(), "wb"), *lg = fopen((p + ".log").c_str(), "w"), *rm = fopen((p + ".ram").c_str(), "wb");
	long first = 0, fr = 0, clk = 0, start = 0, lhs = 0, lvs = 0, hmin = 1e9, hmax = 0, vmin = 1e9, vmax = 0, hw0 = 1e9, hw1 = 0, vw0 = 1e9, vw1 = 0, wds = 0; bool phs = 0, pvs = 0, pw = 0, pr = 0, pd = 0; double at = 0, ft = 0, fy = 0, f0 = 0, f1 = 0, f2 = 0; auto flt = [&](double u) { double x = u * 4258969 / 1099511627776.0, y = x + f0; f0 = 3 * x / 16 + 6216759 / 2097152.0 * y + f1; f1 = 3 * x / 16 - 6143386 / 2097152.0 * y + f2; f2 = x / 16 + 2023767 / 2097152.0 * y; return y; }; int peak = 0; bytes ram(0x1880);
	bool pic = !o["nopic"];
	if (!load.empty()) { VerilatedRestore is; is.open(load); is >> *t; uint64_t q0, q1; is >> q0 >> q1; fr = q0; clk = q1; is.close(); start = clk; at = ft = clk; first = fr; apply(); fprintf(stderr, "first %ld\n", fr); }
	long np = o["pauses"], rc = 0, pn = 0, held = 0; srand(o["seed"] + 1); auto rnd = [](long m) { return ((long)rand() << 20 ^ rand()) % m; };
	long gap = np ? frames * FRAME / np : 0, at_p = np ? rnd(2 * gap) : -1; int inp = 0;
	while (fr < frames) {
		if (at_p >= 0 && clk == at_p) {
			inp ^= 1; t->pause = inp; if (inp) { pn++; long k = rnd(4); at_p = clk + 1 + rnd(k == 0 ? 20 : k == 1 ? 384 * DIV : FRAME * (k == 2 ? 1 : 4)); } else at_p = pn < np ? clk + 1 + rnd(2 * gap) : -1;
		}
		if (t->s_run) rc++; else if (inp) held++;
		bool ce = t->ce_pix;
		tick(); clk++;
		bool w = t->s_mem_wr, rd = t->s_mem_rd;
		if (w && !pw) { unsigned a = t->s_a, k = a & 0xf018; const char *n = k == 0xd000 ? "ym" : k == 0xd008 ? "ctl" : k == 0xd018 ? "mcu" : 0; if (n) fprintf(lg, "%ld %s %04x %02x\n", (o["rclk"] ? rc : clk / DIV), n, a, t->s_dout); }
		if (rd && !pr && t->s_a >= 0xf000) fprintf(lg, "%ld open %04x 00\n", (o["rclk"] ? rc : clk / DIV), t->s_a);
		pw = w; pr = rd;
		if (t->s_wd && !pd) { wds++; fprintf(stderr, "watchdog at frame %ld\n", fr); } pd = t->s_wd;
		for (; clk >= ft; ft += 6e6 * DIV / 7056000) fy = flt((short)t->audio);   // MiSTer's own sound filter (sys, standard setting)
		if (clk >= at) { at += 6000.0 / 48 * DIV; short x = o["noflt"] ? (short)t->audio : (short)fy; if (abs(x) > peak) peak = abs(x); fwrite(&x, 2, 1, au); }
		if (ce) {
			if (t->hsync && !phs) { if (lhs && fr > first + 1) { long d = clk - lhs; if (d < hmin) hmin = d; if (d > hmax) hmax = d; } lhs = clk; }
			if (!t->hsync && phs && fr > first + 1) { long d = clk - lhs; if (d < hw0) hw0 = d; if (d > hw1) hw1 = d; }
			if (t->vsync && !pvs) { if (lvs && fr > first + 1) { long d = clk - lvs; if (d < vmin) vmin = d; if (d > vmax) vmax = d; } lvs = clk; }
			if (!t->vsync && pvs && fr > first + 1) { long d = clk - lvs; if (d < vw0) vw0 = d; if (d > vw1) vw1 = d; }
			phs = t->hsync; pvs = t->vsync;
			if (pic) {
				if (!t->hblank && !t->vblank) { img.push_back(t->rgb); img.push_back(t->rgb >> 8); img.push_back(t->rgb >> 16); img.push_back(0); }
			}
		}
		if (fr && clk == start + o["late"]) {
			auto e = script.equal_range(fr + o["shift"]);
			for (auto i = e.first; i != e.second; ++i) {
				const std::string &n = i->second.first; long v = i->second.second;
				if (n.size() == 4 && n[0] == 'c') B(ram__DOT__mem)[strtol(n.c_str(), 0, 16) & 0x7ff] = v;
				else if (n == "spin0") t->spin0 = ((t->spin0 ^ 256) & 256) | (v & 255);
				else if (n == "spin1") t->spin1 = ((t->spin1 ^ 256) & 256) | (v & 255);
				else if (n == "mouse") t->mouse = ((t->mouse ^ (1 << 24)) & (1 << 24)) | (v < 0 ? 16 : 0) | (v & 255) << 8;
				else if (n == "mbtn") t->mouse = (t->mouse & ~7) | v;
				else o[n] = v;
			}
			apply();
		}
		if (t->s_frame) start = clk;
		if (clk == start + 24 * DIV) {      // the last pixels of the picture come 10 after the frame start
			if (pic) { if (fr > first + 1 && img.size() != 256 * 224 * 4) fprintf(stderr, "frame %ld: %zu pixels\n", fr, img.size() / 4); img.resize(256 * 224 * 4); if (img != last) { fwrite(img.data(), 1, img.size(), rw); last = img; pics++; } img.clear(); fprintf(ix, "%ld\n", pics - 1); }
		}
		if (t->s_frame) {
			for (int i = 0; i < 0x800; i++) { ram[i] = B(ram__DOT__mem)[i]; ram[0x800 + 2 * i] = B(vram0__DOT__mem)[i]; ram[0x801 + 2 * i] = B(vram1__DOT__mem)[i]; }
			for (int i = 16; i < 128; i++) ram[0x1800 + i] = B(mcu__DOT__ram)[i];
			fprintf(lg, "%ld frame %04lx 00\n", (o["rclk"] ? rc : clk / DIV), fr); fwrite(ram.data(), 1, ram.size(), rm);
			fr++;
			if (o["save"] == fr) { VerilatedSave os; os.open(file); os << *t; uint64_t q0 = fr, q1 = clk; os << q0 << q1; os.close(); return 0; }
		}
	}
	if (hmax) printf("line %.4f kHz (%ld-%ld clocks), picture %.4f Hz (%ld-%ld), %.2f lines, sync %ld-%ld, %ld-%ld, highest sample %d, watchdog %ld\n", 6000.0 * DIV / hmax, hmin, hmax, 6e6 * DIV / vmax, vmin, vmax, double(vmax) / hmax, hw0, hw1, vw0, vw1, peak, wds);
	if (np) printf("pauses %ld\n", pn);
	fclose(au); fclose(lg); fclose(ix); fclose(rw); fclose(rm);
}
