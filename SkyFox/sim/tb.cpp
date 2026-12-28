// Runs the board and writes pictures (PPM), sound (s16le at 48 kHz), memory and
// a log of the program's writes to the sound chips.
//
//   tb rom.bin frames out_prefix [key=value ...]
//   keys: joy dsw0 dsw1 dsw2 coin (input ports) pause reset hadj vadj
//         first every near (pictures and memory: near=2 every=60 saves 0 1 60 61 ...)  load=1 (sprites through the memory controller)
//         script=<file> lines "frame name value"   log=<file>   poke="frame:address:value ..." as POKE in cap.lua
//         trace=<file>: the first 96 bytes of the program's memory for every picture, as TRACE in cap.lua
//         pauses=<seed>: Pause goes on and off at random moments
//         states=<file> pictures from memory dumps with the CPUs stopped: each is
//                400 sprites, 100 star positions, 1 control byte
#include "Vtop.h"
#include "Vtop___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <fstream>
#include <array>
#include <map>
#include <sstream>
#include <string>
#include <vector>
#define B(x) r->top__DOT__board__DOT__##x
int main(int argc, char **argv)
{
	if (argc < 4) return 2;
	std::map<std::string, long> o = {{"joy",255},{"dsw0",0x4f},{"dsw1",0xf1},{"dsw2",0xfa},{"coin",0},{"pause",0},{"reset",0},{"hadj",0},{"vadj",0},{"first",0},{"every",60},{"load",0},{"near",1}};
	std::vector<std::array<long,3>> poke;   // as in cap.lua: frame:address:value, written every frame from then on
	std::multimap<long, std::pair<std::string,long>> script; FILE *log = nullptr, *trace = nullptr; std::string states;
	for (int i = 4; i < argc; i++) {
		std::string a = argv[i]; size_t e = a.find('='); std::string k = a.substr(0, e), v = a.substr(e + 1);
		if (k == "poke") { std::istringstream q(v); std::string w; while (q >> w) { long f, d, x; if (sscanf(w.c_str(), "%li:%li:%li", &f, &d, &x) == 3) poke.push_back({f, d, x}); } }
		else if (k == "script") { std::ifstream f(v); std::string l; while (std::getline(f, l)) { std::istringstream s(l); long fr; std::string n, x; if (s >> fr >> n >> x) script.insert({fr, {n, strtol(x.c_str(), 0, 0)}}); } }
		else if (k == "log") log = fopen(v.c_str(), "w");
		else if (k == "trace") trace = fopen(v.c_str(), "w");
		else if (k == "states") states = v;
		else o[k] = strtol(v.c_str(), 0, 0);
	}
	std::vector<unsigned char> rom(0x80300); FILE *f = fopen(argv[1], "rb");
	if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) { fprintf(stderr, "rom?\n"); return 2; } fclose(f);
	long frames = atol(argv[2]); std::string prefix = argv[3];
	auto *t = new Vtop; auto *r = t->rootp;
	auto apply = [&]() { t->in_joy = o["joy"]; t->dsw0 = o["dsw0"]; t->dsw1 = o["dsw1"]; t->dsw2 = o["dsw2"]; t->coin = o["coin"]; if (!o["pauses"]) t->pause = o["pause"]; t->reset = o["reset"]; t->h_adj = o["hadj"] & 15; t->v_adj = o["vadj"] & 15; };
	bool idle = false;
	auto tick = [&]() {
		t->clk = 0; t->mcpu_clk = 0; t->scpu_clk = 0; t->fm_clk = 0; t->eval();
		bool m = t->mcpu_go && !idle, s = t->scpu_go && !idle, y = t->fm_go && !idle;
		t->clk = 1; t->mcpu_clk = m; t->scpu_clk = s; t->fm_clk = y; t->eval();
	};
	apply(); t->reset = 1;
	while (!r->top__DOT__sprite_rom__DOT__ready) tick();
	for (size_t i = 0; i < rom.size(); i++) {
		if (!o["load"] && i >= 0x20000 && i < 0x80000) { auto &w = r->top__DOT__chip__DOT__mem[(i - 0x20000) >> 1]; w = (i & 1) ? (w & 0xff) | rom[i] << 8 : (w & 0xff00) | rom[i]; continue; }
		t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); t->rom_wr = 0;
		if (o["load"]) do tick(); while (r->top__DOT__sprite_rom__DOT__busy);
	}
	for (int i = 0; i < 300; i++) tick();
	std::vector<unsigned char> st; size_t state = 0;
	if (states.size()) { std::ifstream s(states, std::ios::binary); st.assign(std::istreambuf_iterator<char>(s), {}); frames = st.size() / 0x501 + 1; o["every"] = 1; }
	auto put = [&]() {
		if (state + 1 >= (size_t)frames) return;
		unsigned char *p = &st[state++ * 0x501];
		for (int i = 0; i < 0x400; i++) { auto &m = i & 1 ? (i & 2 ? r->top__DOT__board__DOT__video__DOT__objram__BRA__3__KET____DOT__ram__DOT__mem : r->top__DOT__board__DOT__video__DOT__objram__BRA__1__KET____DOT__ram__DOT__mem) : (i & 2 ? r->top__DOT__board__DOT__video__DOT__objram__BRA__2__KET____DOT__ram__DOT__mem : r->top__DOT__board__DOT__video__DOT__objram__BRA__0__KET____DOT__ram__DOT__mem); m[i >> 2] = p[i]; }
		for (int i = 0; i < 32; i++) r->top__DOT__board__DOT__video__DOT__pos_ram__DOT__mem[i] = p[0x4e0 + i];
	};
	{ auto q = script.equal_range(0); for (auto i = q.first; i != q.second; ++i) o[i->second.first] = i->second.second; }
	if (st.empty()) apply(); else { idle = true; put(); }
	FILE *au = fopen((prefix + ".s16").c_str(), "wb");
	std::vector<unsigned char> img; long fr = 0, clk = 0, late = 0, lh = 0, lv = 0, ph = 0, pv = 0, n = 0; double due = 0; bool hs = 0, vs = 0, vb = 1, hb = 1, sw = 0;
	int reg[2] = {0, 0}; long held = 0, next = o["pauses"] ? 60000000 : 0; srand(o["pauses"]);
	while (fr - held < frames) {
		if (st.size()) B(ctrl) = st[(state - 1) * 0x501 + 0x500];
		bool ce = t->ce_pix;
		if (next && clk == next) { t->pause = !t->pause; next += 1 + (t->pause ? rand() % 4000000 : rand() % 20000000); }
		tick(); clk++;
		if (clk >= due) { short s = t->audio; fwrite(&s, 2, 1, au); due += 57272727.27 / 48000; }
		late += r->top__DOT__board__DOT__video__DOT__late;
		if (log) {
			if (B(bus_wr) && (B(ma) >> 12) == 14) fprintf(log, "%.6f %ld %d %04x %02x\n", clk / 57272727.27, fr, B(v), B(ma), B(mdo));
			bool w = B(swr) && ((B(sa) >> 12) == 10 || (B(sa) >> 12) == 12);
			if (w && !sw) { int c = (B(sa) >> 12) == 12; if (B(sa) & 1) fprintf(log, "%.6f ym%d %02x %02x\n", clk / 57272727.27, c, reg[c], B(sdo)); else reg[c] = B(sdo); }
			sw = w;
		}
		if (!ce) continue;
		if (t->hsync && !hs) { ph = clk - lh; lh = clk; }
		if (t->vsync && !vs) { pv = clk - lv; lv = clk; }
		if (!t->hblank && !t->vblank) { img.push_back(t->rgb >> 16); img.push_back(t->rgb >> 8); img.push_back(t->rgb); }
		if (t->hblank && !hb && !t->vblank) n++;
		if (t->vblank && !vb) {
			if (long g = fr - held; g >= o["first"] && (g - o["first"]) % o["every"] < o["near"]) {
				char name[600]; snprintf(name, 600, "%s_%05ld.ppm", prefix.c_str(), g); FILE *p = fopen(name, "wb");
				fprintf(p, "P6 %ld %ld 255\n", (long)img.size() / 3 / (n ? n : 1), n); fwrite(img.data(), 1, img.size(), p); fclose(p);
				snprintf(name, 600, "%s_%05ld.ram", prefix.c_str(), g); p = fopen(name, "wb");
				for (int i = 0; i < 0x1000; i++) fputc(B(work_ram__DOT__mem)[i], p);
				for (int i = 0; i < 0x1000; i++) fputc(B(obj_ram__DOT__mem)[i], p);
				fputc(B(ctrl), p); fclose(p);
			}
			if (trace) { fprintf(trace, "%ld ", fr); for (int i = 0; i < 96; i++) fprintf(trace, "%02x", B(work_ram__DOT__mem)[i]); fputc('\n', trace); }
			img.clear(); n = 0; fr++; if (B(halt)) held++;   // script and pictures count the game's own pictures
			auto q = script.equal_range(fr - held); if (B(halt)) q.first = q.second; for (auto i = q.first; i != q.second; ++i) o[i->second.first] = i->second.second;
			if (!B(halt)) for (auto &w : poke) if (fr - held >= w[0]) B(work_ram__DOT__mem)[w[1] & 0xfff] = w[2];
			if (st.size()) put(); else apply();
		}
		hs = t->hsync; vs = t->vsync; vb = t->vblank; hb = t->hblank;
	}
	if (o["pauses"]) printf("%ld pictures held\n", held);
	printf("line %.4f kHz, frame %.3f Hz, lines not finished %ld\n", 57272.7273 / ph, 57272727.27 / pv, late);
	fclose(au); if (log) fclose(log); if (trace) fclose(trace); return 0;
}
