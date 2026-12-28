// Runs the board and writes pictures (PPM), sound (s16le, 48 kHz) and a log of the program's writes.
//   tb rom.bin frames out_prefix [key=value ...]
//   keys: in0 in1 in2 dsw1-dsw4 pc hitirq see plain wait ram bump hadj vadj pause first every refresh pauses moves turn script=<file> log=<file> dump=<file> list=<file>
// refresh=N: the memory chip is refreshed at random moments, N times in 1024 clocks on average, 1024: whenever it is free
// pauses=N: N pauses of up to a second on average per 1000 pictures, at random clocks. moves=1: H and V Position change at random clocks
// turn=N: every N pictures the game stands still and the same memory is shown both ways round
// resets=N: one reset, N clocks after the start, held for hold=N clocks more than the MiSTer's own 131071; then the switches rest,
//   and the run ends "frames" pictures after it. "list" counts its pictures from the end of the reset
// script (its pictures don't count while paused): lines "frame name value" that change an input, or "frame @address value" for a byte of the work memory (f000-ffff)
#include "Vsim_top.h"
#include "Vsim_top___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <fstream>
#include <map>
#include <sstream>
#include <string>
#include <vector>
int main(int argc, char **argv)
{
	if (argc < 4) return 2;
	std::map<std::string, long> o = {{"in0", 0x3c}, {"in1", 0xff}, {"in2", 0xff}, {"dsw1", 0xfe}, {"dsw2", 0xff}, {"dsw3", 0xff}, {"dsw4", 0xff},
		{"pc", 0xb114}, {"hitirq", 1}, {"see", 1}, {"plain", 0}, {"hadj", 0}, {"vadj", 0}, {"pause", 0}, {"reset", 0}, {"first", 0}, {"every", 60}, {"wait", 70000}, {"ram", 0}, {"bump", 0}, {"refresh", 0}, {"pauses", 0}, {"moves", 0}, {"turn", 0}, {"resets", 0}, {"hold", 0}};
	std::multimap<long, std::pair<std::string, long>> script; FILE *log = nullptr, *ram = nullptr, *list = nullptr;
	for (int i = 4; i < argc; i++) {
		std::string a = argv[i]; size_t e = a.find('='); std::string k = a.substr(0, e), v = a.substr(e + 1);
		if (k == "script") { std::ifstream f(v); std::string l; while (std::getline(f, l)) { std::istringstream s(l); long fr; std::string n, x; if (s >> fr >> n >> x) script.insert({fr, {n, strtol(x.c_str(), 0, 0)}}); } }
		else if (k == "dump") ram = fopen(v.c_str(), "wb");
		else if (k == "list") list = fopen(v.c_str(), "w");   // every picture: number, paused, dots, sum
		else if (k == "log") log = fopen(v.c_str(), "w");
		else o[k] = strtol(v.c_str(), 0, 0);
	}
	std::vector<unsigned char> rom(0x34000); FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) { fprintf(stderr, "rom?\n"); return 2; } fclose(f);
	long frames = atol(argv[2]); std::string prefix = argv[3];
	auto *t = new Vsim_top; auto *r = t->rootp;
	auto apply = [&]() { t->in0 = o["in0"]; t->in1 = o["in1"]; t->in2 = o["in2"]; t->dsw1 = o["dsw1"]; t->dsw2 = o["dsw2"]; t->dsw3 = o["dsw3"]; t->dsw4 = o["dsw4"];
		t->hit_pc = o["pc"]; t->hit_irq = o["hitirq"]; t->see_through = o["see"]; t->plain_colour = o["plain"]; t->h_adj = o["hadj"] & 15; t->v_adj = o["vadj"] & 15; t->pause = o["pause"]; t->reset = o["reset"]; };
	unsigned rnd = 1;
	auto tick = [&]() { if (o["refresh"]) { rnd = rnd * 1664525 + 1013904223; r->sim_top__DOT__sdram__DOT__age = 0; if ((long)(rnd >> 22) < o["refresh"]) r->sim_top__DOT__sdram__DOT__due = 1; }
		t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	for (int i = 0; i < 4096; i++) r->sim_top__DOT__board__DOT__ram__DOT__mem[i] = o["ram"];   // MAME starts with ff
	apply(); t->reset = 1;
	for (int i = 0; i < 17000; i++) tick();
	for (size_t i = 0; i < rom.size(); i++) { t->dl_wr = 1; t->dl_a = i; t->dl_d = rom[i]; while (t->dl_wait) { t->dl_wr = 0; tick(); t->dl_wr = 1; } tick(); t->dl_wr = 0; }
	t->dl_wr = 0; for (int i = 0; i < o["wait"]; i++) tick();
	apply();
	FILE *au = fopen((prefix + ".s16").c_str(), "wb");
	std::vector<unsigned char> img, one; long fr = 0, clk = 0, gclk = 0, hold = 0, np = 0, gfr = 0, turned = 0, turn_bad = 0, turn_p2 = 0, still = 0, last_h = 0, last_v = 0, ph = 0, pv = 0, w = 0, n = 0, late = 0; bool hs = 0, vs = 0, vb = 1, hb = 1;
	while (fr < frames || (o["resets"] && clk < o["resets"] + 131071 + o["hold"])) {
		bool ce = t->ce_pix;
		if (log && r->sim_top__DOT__board__DOT__wr) fprintf(log, "%ld %04x %02x %04x\n", gclk, r->sim_top__DOT__board__DOT__a, r->sim_top__DOT__board__DOT__d, r->sim_top__DOT__board__DOT__last_rom + 1);
		// the MiSTer takes a dot at the clock edge where ce_pix is high, with what is there before it
		t->clk = 0; t->eval(); bool hb_ = t->hblank, vb_ = t->vblank, hs_ = t->hsync, vs_ = t->vsync; unsigned rgb_ = t->rgb;
		tick();
		clk++;
		if (o["resets"] && clk == o["resets"]) { t->reset = 1; script.clear(); t->in0 = 0x3c; t->in1 = t->in2 = 0xff; printf("reset in picture %ld, program at %04x\n", fr, r->sim_top__DOT__board__DOT__last_rom + 1); }
		if (o["resets"] && clk == o["resets"] + 131071 + o["hold"]) { t->reset = 0; fr = 0; img.clear(); w = n = 0; if (list) fprintf(list, "reset\n"); }
		if (o["pauses"]) { if (hold) { if (!--hold) t->pause = 0; } else if (rand() % 670720 == 0 && rand() % 1000 < o["pauses"]) { t->pause = 1; hold = 1 + rand() % 40000000; np++; } }
		if (o["moves"] && rand() % 1000000 == 0) { t->h_adj = rand() & 15; t->v_adj = rand() & 15; }
		if (!r->sim_top__DOT__board__DOT__paused && ++gclk % 832 == 0) { short s = t->audio; fwrite(&s, 2, 1, au); }
		if (!ce) continue;
		if (hs_ && !hs) { ph = clk - last_h; last_h = clk; }
		if (vs_ && !vs) { pv = clk - last_v; last_v = clk; }
		if (!hb_ && !vb_) { img.push_back(rgb_ >> 16); img.push_back(rgb_ >> 8); img.push_back(rgb_); w++; }
		if (hb_ && !hb && w) { n++; w = 0; }
		if (vb_ && !vb) {
			if (list) { unsigned c = 2166136261u; for (unsigned char b : img) c = (c ^ b) * 16777619u; fprintf(list, "%ld %d %ld %08x\n", fr, r->sim_top__DOT__board__DOT__paused, (long)img.size() / 3, c); }
			if (fr >= o["first"] && (fr - o["first"]) % o["every"] == 0) { char name[500]; snprintf(name, 500, "%s_%05ld.ppm", prefix.c_str(), fr); FILE *p = fopen(name, "wb");
				fprintf(p, "P6 %ld %ld 255\n", (long)img.size() / 3 / (n ? n : 1), n); fwrite(img.data(), 1, img.size(), p); fclose(p); }
			if (ram) { unsigned char b[4096]; for (int i = 0; i < 4096; i++) b[i] = r->sim_top__DOT__board__DOT__ram__DOT__mem[i]; fwrite(b, 1, 4096, ram); }
			if (o["bump"] && fr == o["bump"]) for (int i : {0xf0a, 0xf38}) r->sim_top__DOT__board__DOT__ram__DOT__mem[i]++;   // the program's picture counters: MAME counts one more while starting
			if (o["turn"]) {     // 1: pause asked for, 2: this way round, 3: the other way, 4: back
				if (still == 1 && r->sim_top__DOT__board__DOT__paused) still = 2;
				else if (still == 2) { one = img; r->sim_top__DOT__board__DOT__flipped ^= 1; still = 3; }
				else if (still == 3) { long bad = img.size() != one.size(), dots = one.size() / 3; for (long i = 0; !bad && i < dots; i++) for (int k = 0; k < 3; k++) if (img[i * 3 + k] != one[(dots - 1 - i) * 3 + k]) { bad = 1; break; }
					turned++; turn_bad += bad; r->sim_top__DOT__board__DOT__flipped ^= 1; turn_p2 += r->sim_top__DOT__board__DOT__flipped; still = 0; t->pause = 0; }
				else if (!still && gfr && gfr % o["turn"] == 0) { t->pause = 1; still = 1; }
			}
			img.clear(); n = 0; fr++; bool live = !r->sim_top__DOT__board__DOT__paused; if (live) gfr++;
			auto q = script.equal_range(live ? gfr : -1); for (auto i = q.first; i != q.second; ++i) {
				if (i->second.first[0] == '@') r->sim_top__DOT__board__DOT__ram__DOT__mem[strtol(i->second.first.c_str() + 1, 0, 16) & 4095] = i->second.second;
				else o[i->second.first] = i->second.second;
			}
			if (live && !o["resets"] && !o["turn"] && !o["pauses"] && !o["moves"]) apply(); else if (live) { t->in0 = o["in0"]; t->in1 = o["in1"]; t->in2 = o["in2"]; t->dsw1 = o["dsw1"]; t->dsw2 = o["dsw2"]; t->dsw3 = o["dsw3"]; t->dsw4 = o["dsw4"]; }
		}
		hs = hs_; vs = vs_; vb = vb_; hb = hb_;
	}
	if (turned) printf("%ld pictures shown both ways round (%ld of them while the program had the picture turned), %ld not exactly turned\n", turned, turn_p2, turn_bad);
	if (np) printf("%ld pauses, %ld pictures of play in %ld\n", np, gfr, fr);
	printf("line %.4f kHz, frame %.3f Hz\n", 39936.0 / ph, 39936000.0 / pv);
	t->final();
	if (ram) fclose(ram);
	if (list) fclose(list);
	if (log) fclose(log); fclose(au); return 0;
}
