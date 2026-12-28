// Runs the board with a ROM image from make_rom.py.
//   tb rom.bin frames out_prefix [key=value ...]
//   in0 b4 b3 px py turn_v turn_h pause   start values (in0: 0 = pressed)
//   controls=1      buttons and stick go through rtl/controls.sv: joy (bits as there) and test instead of in0 px py
//   inputs=<file>   what the board gets as in0, px and py, as a script for mame_log.lua (then without controls=1)
//   credits=1       prints the credits (RAM 00B1) whenever they change, and the number of pictures at the end
//   script=<file>   lines "frame name value", the names above; set when the picture ends
//   every=<n>       save every n-th picture only; from=<frame> first one to save
//   rgb=1           save the picture after video_out (24 bits), else the colour RAM byte
//   log=<file>      writes of the program: frame row line_position address value
//   cpu=<file>      as log, with the number of processor cycles instead of the position
//   random=1        the random number register gives a fixed sequence, as mame_log.lua does
//   mXXXX <value> in the script writes RAM at that address (hexadecimal), mame_log.lua too
//   still=1         stops the noise of shell 1, to compare pictures
//   all=1           log RAM writes too; without it only 1000-4FFF
//   ram=1           <prefix>.ram: RAM 0000-03FF at the end of each picture
//   hold=1          the program stands still in every second picture; with every=2 from=1 the saved
//                   pictures can't change while they are drawn
//   "fork" in the script (not with rgb=1 or wav=1): a copy of the run goes into Pause there for 62 pictures, saved as
//                   <prefix>.<picture>.<value>.vid; the run itself goes on without Pause. value: 1 turn_v, 2 turn_h, +4 Pause starts in row 100
//                   instead of at the end of the picture. See sim/test_pause.sh
//   nowait=1        start at once; the board waits for the watchdog counter
//   wav=1           sound, 48 kHz, <prefix>.s16
// Writes <prefix>.vid: 512 x 239 half pixels for each saved picture.
#include "Vtop.h"
#include "Vtop___024root.h"
#include <cstdio>
#include <cstdlib>
#include <map>
#include <string>
#include <vector>
#include <fstream>
#include <sstream>
#include <unistd.h>
#include <sys/wait.h>
#define B(x) r->top__DOT__board__DOT__##x
int main(int argc, char **argv)
{
	if (argc < 4) return 2;
	std::map<std::string, long> o = {{"in0",0x7f},{"b4",0x02},{"b3",0x11},{"px",81},{"py",81},{"every",1}};
	std::multimap<long, std::pair<std::string,long>> script; FILE *log = nullptr, *seen = nullptr; int s0 = -1, s1 = -1, s2 = -1; bool cyc = false;
	for (int i = 4; i < argc; i++) {
		std::string a = argv[i]; size_t e = a.find('='); std::string k = a.substr(0, e), v = a.substr(e + 1);
		if (k == "script") { std::ifstream f(v); std::string l; while (std::getline(f, l)) { std::istringstream s(l); long fr; std::string n, x; if (s >> fr >> n >> x) script.insert({fr, {n, strtol(x.c_str(), 0, 0)}}); } }
		else if (k == "inputs") seen = fopen(v.c_str(), "w");
		else if (k == "log" || k == "cpu") { log = fopen(v.c_str(), "w"); cyc = k == "cpu"; } else o[k] = strtol(v.c_str(), 0, 0);
	}
	std::vector<unsigned char> rom(0x3d40); FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) { puts("rom?"); return 2; }
	long frames = atol(argv[2]); std::string p = argv[3]; auto *t = new Vtop; auto *r = t->rootp;
	bool hold = false, copy = false; long prow = 0;
	auto apply = [&]() { t->in0 = o["in0"]; t->dsw_b4 = o["b4"]; t->dsw_b3 = o["b3"]; t->pot_x = o["px"]; t->pot_y = o["py"]; t->controls_on = o["controls"]; t->joy = o["joy"]; t->test = o["test"]; t->turn_v = o["turn_v"]; t->turn_h = o["turn_h"]; t->pause = o["pause"] | (o["hold"] && (hold = !hold)); };
	std::vector<long> forks;
	auto set = [&](const std::string &n, long v) { if (n.size() == 5 && n[0] == 'm') B(ram__DOT__mem)[strtol(n.c_str() + 1, 0, 16) & 1023] = v; else if (n == "fork") forks.push_back(v); else o[n] = v; };
	auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	{ auto q = script.equal_range(0); for (auto i = q.first; i != q.second; ++i) set(i->second.first, i->second.second); }
	apply(); t->reset = 1; for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); }
	t->rom_wr = 0; while (!t->vblank) tick(); while (t->vblank) tick();
	t->reset = 0; if (o["nowait"]) { tick(); B(wdog) = 0; }
	FILE *vid = fopen((p + ".vid").c_str(), "wb"), *au = o["wav"] ? fopen((p + ".s16").c_str(), "wb") : nullptr;
	FILE *ram = o["ram"] ? fopen((p + ".ram").c_str(), "wb") : nullptr; bool rnd = o["random"], all = o["all"], still = o["still"]; unsigned lfsr = 0xACE1;
	bool rgb = o["rgb"]; long every = o["every"], from = o["from"], fr = 0, clk = 0, lh = 0, lv = 0, hp = 0, vp = 0, w = 0, width = 0, lines = 0, nl = 0, cpu = 0, at = 0, resets = 0;
	bool ph = 0, pv = 0, pvb = rgb ? t->o_vb : t->vblank, phb = 1, prs = 1, lat_vb = 1; std::vector<unsigned char> img;
	bool bhb = 1, bvb = t->vblank, credits = o["credits"]; int cr = -1; long bfr = 0;
	auto split = [&]() {
		for (long v : forks) {
			fflush(nullptr); while (waitpid(-1, nullptr, WNOHANG) > 0) ;
			if (fork()) continue;
			copy = true;
			char n[64]; snprintf(n, sizeof n, ".%ld.%ld.vid", bfr, v); vid = fopen((p + n).c_str(), "wb"); log = seen = ram = nullptr; credits = false; every = 1; from = 0; frames = fr + 63; script.clear();
			o["turn_v"] = v & 1; o["turn_h"] = v >> 1 & 1; t->turn_v = v & 1; t->turn_h = v >> 1 & 1; o["pause"] = 1; if (v & 4) prow = 100; else t->pause = 1;
			break;
		}
		forks.clear();
	};
	while (fr < frames) {
		t->clk = 0; t->eval();
		if (rnd && B(cpu_ce) && !B(cpu__DOT__we) && (B(a) & 0x7fff) == 0x400a) {
			lfsr = (lfsr >> 1) ^ ((lfsr & 1) * 0xB400); B(pokey1__DOT__p17) = (lfsr & 0xff) << 8 | 1; B(pokey1__DOT__p9) = (lfsr & 0xff) | 0x100; t->eval();
		}
		if (log && B(wr) && (all || (B(a) & 0x7000))) { if (cyc) fprintf(log, "%ld %d %ld %04x %02x\n", fr, t->vpos, cpu, B(a) & 0x7fff, B(cpu_do)); else fprintf(log, "%ld %d %d %04x %02x\n", fr, t->vpos, t->h, B(a) & 0x7fff, B(cpu_do)); }
		if (B(cpu_ce)) cpu++;
		bool ce = t->ce_half; 
		if (ce) {
			bool hb = rgb ? t->o_hb : t->hblank, vbn = rgb ? t->o_vb : t->vblank, hs = rgb ? t->o_hs : t->hsync, vs = rgb ? t->o_vs : t->vsync;
			if (hs && !ph) { hp = clk - lh; lh = clk; } if (vs && !pv) { vp = clk - lv; lv = clk; }
			if (hb && !phb) { if (!lat_vb) { width = w; lines++; } w = 0; lat_vb = vbn; if (vbn && !pvb) { 
				if (fr >= from && fr % every == 0) { img.resize(512 * 239 * (rgb ? 3 : 1)); fwrite(img.data(), 1, img.size(), vid); }
				if (credits && B(ram__DOT__mem)[0xb1] != cr) printf("picture %ld credits %d\n", fr, cr = B(ram__DOT__mem)[0xb1]);
				if (ram) fwrite(&B(ram__DOT__mem)[0], 1, 1024, ram);
				img.clear(); fr++; nl = lines; lines = 0;
				}
				pvb = vbn; }
			if (!hb && !lat_vb) { if (rgb) { img.push_back(t->rgb >> 16); img.push_back(t->rgb >> 8); img.push_back(t->rgb); } else img.push_back(B(color_q)); w++; }
			ph = hs; pv = vs; phb = hb;
			// inputs change with the blanking of the board: the output can be a row later (turn_h)
			if (t->hblank && !bhb) { if (t->vblank && !bvb) { bfr++; auto q = script.equal_range(bfr); for (auto i = q.first; i != q.second; ++i) set(i->second.first, i->second.second); apply(); split(); } bvb = t->vblank; }
			bhb = t->hblank; if (prow && t->vpos == prow) { t->pause = 1; prow = 0; }
		}
		if (seen) {
			if (t->seen_in0 != s0) fprintf(seen, "%ld in0 %d\n", bfr, (s0 = t->seen_in0) & 0x7f);
			if (t->seen_x != s1) fprintf(seen, "%ld px %d\n", bfr, s1 = t->seen_x);
			if (t->seen_y != s2) fprintf(seen, "%ld py %d\n", bfr, s2 = t->seen_y);
		}
		if (still) B(spark) = 0;
		t->clk = 1; t->eval(); clk++;
		if (B(cpu_reset) && !prs) { resets++; printf("watchdog reset in frame %ld\n", fr); } prs = B(cpu_reset);
		if (au && (at += 48000) >= 48384000) { at -= 48384000; short s = t->audio; fwrite(&s, 2, 1, au); }
	}
	if (credits) printf("%ld pictures, %ld watchdog resets\n", fr, resets);
	printf("lines %ld width %ld hsync %.4f kHz vsync %.4f Hz\n", nl, width, 48384.0 / hp, 48384000.0 / vp);
	fclose(vid); if (ram) fclose(ram); if (au) fclose(au); if (log) fclose(log); if (seen) fclose(seen); while (wait(nullptr) > 0) ;
	if (copy) { fflush(nullptr); _exit(0); }      // a copy has none of Verilator's threads, whose end return would wait for
	return 0;
}
