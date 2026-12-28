// Runs the board and writes pictures (PPM), sound (s16le at 48 kHz), memory and
// a log of the program's writes to the sound chip.
//
//   tb rom.bin frames out_prefix [key=value ...]
//   keys: dsw sys p1 p2 (input ports) pause reset turn hadj vadj
//         first start every (pictures and memory)   pictures=0 (memory only)
//         states=<file> pictures from memory dumps with the processor stopped: each is a
//                .ram file as written below
//         script=<file> lines "frame name value"   log=<file>
#include "Vboard.h"
#include "Vboard___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <fstream>
#include <map>
#include <sstream>
#include <string>
#include <vector>
#define B(x) r->board__DOT__##x
#define PSG r->board__DOT__ym__DOT__u_jt12__DOT__gen_ssg__DOT__u_psg__DOT__regarray
int main(int argc, char **argv)
{
	if (argc < 4) return 2;
	std::map<std::string, long> o = {{"dsw",0x7f},{"sys",0x7f},{"p1",255},{"p2",255},{"pause",0},{"reset",0},{"turn",0},{"hadj",0},{"vadj",0},{"first",0},{"start",0},{"pauses",0},{"for",30},{"every",60},{"pictures",1}};
	std::multimap<long, std::pair<std::string,long>> script; FILE *log = nullptr; std::string states;
	for (int i = 4; i < argc; i++) {
		std::string a = argv[i]; size_t e = a.find('='); std::string k = a.substr(0, e), v = a.substr(e + 1);
		if (k == "script") { std::ifstream f(v); std::string l; while (std::getline(f, l)) { std::istringstream s(l); long fr; std::string n, x; if (s >> fr >> n >> x) script.insert({fr, {n, strtol(x.c_str(), 0, 0)}}); } }
		else if (k == "log") log = fopen(v.c_str(), "w");
		else if (k == "states") states = v;
		else o[k] = strtol(v.c_str(), 0, 0);
	}
	std::vector<unsigned char> rom(0x3c300); FILE *f = fopen(argv[1], "rb");
	if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) { fprintf(stderr, "rom?\n"); return 2; } fclose(f);
	long frames = atol(argv[2]); std::string prefix = argv[3];
	auto *t = new Vboard; auto *r = t->rootp;
	auto apply = [&]() { t->dsw = o["dsw"]; t->in_sys = o["sys"]; t->in_p1 = o["p1"]; t->in_p2 = o["p2"]; t->pause = o["pause"]; t->reset = o["reset"]; t->turn = o["turn"]; t->h_adj = o["hadj"] & 15; t->v_adj = o["vadj"] & 15; };
	bool idle = false;
	auto tick = [&]() {
		t->clk = 0; t->cpu_clk = 0; t->fm_clk = 0; t->eval();
		bool c = t->cpu_go && !idle, y = t->fm_go && !idle;
		t->clk = 1; t->cpu_clk = c; t->fm_clk = y; t->eval();
	};
	apply(); t->reset = 1;
	for (int i = 0; i < 100; i++) tick();
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); }
	t->rom_wr = 0;
	for (long i = 0; i < o["start"] * 32; i++) tick();      // the beam's place when the program starts
	{ auto q = script.equal_range(0); for (auto i = q.first; i != q.second; ++i) o[i->second.first] = i->second.second; }
	apply();
	const size_t SIZE = 0x1502; std::vector<unsigned char> st; size_t state = 0;
	if (states.size()) { std::ifstream s(states, std::ios::binary); st.assign(std::istreambuf_iterator<char>(s), {}); frames = st.size() / SIZE + 1; o["every"] = 1; for (int i = 0; i < 40000; i++) tick(); idle = true; }
	auto put = [&]() {
		if ((state + 1) * SIZE > st.size()) return;
		unsigned char *p = &st[state++ * SIZE] + 0x800;
		for (int i = 0; i < 0x400; i++) { B(txt_ram__DOT__mem)[i] = p[i]; B(txtc_ram__DOT__mem)[i] = p[0x400 + i]; }
		for (int i = 0; i < 0x100; i++) B(obj_ram__DOT__mem)[i] = p[0x800 + i];
		for (int i = 0; i < 0x200; i++) { B(bg_ram__DOT__mem)[i] = p[0x900 + i]; B(bgc_ram__DOT__mem)[i] = p[0xb00 + i]; }
		PSG[14] = p[0xd00]; PSG[15] = p[0xd01];
	};
	FILE *au = fopen((prefix + ".s16").c_str(), "wb");
	std::vector<unsigned char> img; long fr = 0, clk = 0, late = 0, lh = 0, lv = 0, ph = 0, pv = 0, n = 0; double due = 0; bool hs = 0, vs = 0, vb = 1, hb = 1;
	int reg = 0;
	long next = 8 * 48000000L, stops = 0, odd = 0; bool stop = false; srandom(1);      // pauses=<about how many> for=<seconds>, from second 8 on
	while (fr < frames) {
		bool ce = t->ce_pix;
		// read as MiSTer's arcade_video does: what stands there before the clock edge
		unsigned rgb = t->rgb; bool hsync = t->hsync, vsync = t->vsync, hblank = t->hblank, vblank = t->vblank;
		if (o["pauses"] && clk == next) {
			stop = !stop; if (stop) stops++; t->pause = stop;
			next = clk + 1 + (stop ? random() % 24000000 : random() % (2 * 48000000L * o["for"] / o["pauses"]));
		}
		tick(); clk++;
		if (clk >= due) { short s = t->audio; fwrite(&s, 2, 1, au); due += 1000; }
		if (log && B(we) && (B(ma) >> 11) == 7) { if (B(ma) & 1) fprintf(log, "%.6f ym0 %02x %02x\n", clk / 48e6, reg, B(md)); else { reg = B(md); if (reg >= 0x2d && reg <= 0x2f) fprintf(log, "%.6f sel %02x\n", clk / 48e6, reg); } }
		if (!ce) continue;
		if (hsync && !hs) { ph = clk - lh; if (lh && ph != 3072) odd++; lh = clk; if (B(video__DOT__state) == 0) ; else late++; }
		if (vsync && !vs) { pv = clk - lv; lv = clk; }
		if (!hblank && !vblank) { img.push_back(rgb >> 16); img.push_back(rgb >> 8); img.push_back(rgb); }
		if (hblank && !hb && !vblank) n++;
		if (vblank && !vb) {
			if (fr >= o["first"] && (fr - o["first"]) % o["every"] == 0) {
				char name[600]; FILE *p;
				if (o["pictures"]) {
					snprintf(name, 600, "%s_%05ld.ppm", prefix.c_str(), fr); p = fopen(name, "wb");
					fprintf(p, "P6 %ld %ld 255\n", (long)img.size() / 3 / (n ? n : 1), n); fwrite(img.data(), 1, img.size(), p); fclose(p);
				}
				snprintf(name, 600, "%s_%05ld.ram", prefix.c_str(), fr); p = fopen(name, "wb");
				fwrite(&B(work_ram__DOT__mem)[0], 1, 0x800, p); fwrite(&B(txt_ram__DOT__mem)[0], 1, 0x400, p); fwrite(&B(txtc_ram__DOT__mem)[0], 1, 0x400, p);
				fwrite(&B(obj_ram__DOT__mem)[0], 1, 0x100, p); fwrite(&B(bg_ram__DOT__mem)[0], 1, 0x200, p); fwrite(&B(bgc_ram__DOT__mem)[0], 1, 0x200, p);
				fputc(B(port_a), p); fputc(B(port_b), p); fclose(p);
			}
			img.clear(); n = 0; fr++;
			auto q = script.equal_range(fr);
			for (auto i = q.first; i != q.second; ++i) {
				const std::string &k = i->second.first;           // m18 is byte 0018 of the work memory
				if (k[0] == 'm') B(work_ram__DOT__mem)[strtol(k.c_str() + 1, 0, 16)] = i->second.second;
				else o[k] = i->second.second;
			}
			if (st.size()) put(); else { apply(); if (o["pauses"]) t->pause = stop; }
		}
		hs = hsync; vs = vsync; vb = vblank; hb = hblank;
	}
	printf("line %.4f kHz, frame %.3f Hz, lines with sprites not finished %ld\n", 48000. / ph, 48e6 / pv, late);
	printf("lines of another length %ld, pauses %ld\n", odd, stops);
	fclose(au); if (log) fclose(log); return 0;
}
