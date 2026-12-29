// Runs the board and writes pictures, sound (s16le, 48 kHz) and register writes
// in the same form as mame_frames.lua.
//   tb rom.bin frames out_prefix [key=value ...]
//   keys: dsw p1 p2 sys, joy joy1 usejoy (MiSTer controls), hadj vadj pause reset, script=<file>,
//         trace=<frame> until=<frame> writes the bus to out_prefix.bus
// script lines: "frame name value"
#include "Vtop.h"
#include "Vtop___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cmath>
#include <cstdlib>
#include <cstring>
#include <map>
#include <string>
#include <vector>
#include <fstream>
#include <sstream>
#define B(x) r->top__DOT__board__DOT__##x
int main(int argc, char **argv)
{
	if (argc < 4) return 2;
	std::map<std::string, long> o = {{"dsw",0x81},{"lead",32}};
	std::multimap<long, std::pair<std::string,long>> script;
	for (int i = 4; i < argc; i++) {
		std::string a = argv[i]; size_t e = a.find('='); std::string k = a.substr(0, e), v = a.substr(e + 1);
		if (k == "script") {
			std::ifstream f(v); if (!f) { fprintf(stderr, "script\n"); return 2; } std::string line;
			while (std::getline(f, line)) { std::istringstream s(line); long fr; std::string n, val;
				if (s >> fr >> n >> val) script.insert({fr, {n, strtol(val.c_str(), 0, 0)}}); }
		} else o[k] = strtol(v.c_str(), 0, 0);
	}
	std::vector<unsigned char> rom(0xA020, 0);
	FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) { fprintf(stderr, "rom\n"); return 2; } fclose(f);
	long frames = atol(argv[2]); std::string p = argv[3];
	auto *t = new Vtop; auto *r = t->rootp;
	auto apply = [&]() { t->dsw = o["dsw"]; t->p1 = o["p1"]; t->p2 = o["p2"]; t->sys = o["sys"];
		t->joy_0 = o["joy"]; t->joy_1 = o["joy1"]; t->use_joy = o["usejoy"]; t->h_adj = o["hadj"] & 15; t->v_adj = o["vadj"] & 15; t->pause = o["pause"]; t->reset = o["reset"]; };
	auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	apply(); t->reset = 1;
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); }
	t->rom_wr = 0;
	// MAME starts at the vertical blanking. T80 needs some clocks to come out of the
	// reset, so it is let go "lead" clocks before, but does not see that first interrupt.
	do { tick(); } while (!B(vbl_tick));
	for (long i = 0; i < 264 * 384 * 8 - o["lead"]; i++) tick();
	t->reset = 0;
	for (long i = 0; i < o["lead"]; i++) tick();
	tick();
	FILE *au = fopen((p + ".s16").c_str(), "wb"), *lg = fopen((p + ".log").c_str(), "w"), *ix = fopen((p + ".idx").c_str(), "w"),
		*rw = fopen((p + ".raw").c_str(), "wb"), *rm = fopen((p + ".ram").c_str(), "wb");
	FILE *ml = o["memlog"] ? fopen((p + ".mem").c_str(), "w") : 0;
	FILE *pcf = o["until"] ? fopen((p + ".bus").c_str(), "w") : 0;
	std::vector<unsigned char> img, last; long fr = 0, clk = 0, pics = 0, lhs = 0, lvs = 0, hp = 0, vp = 0; bool phs = 0, pvs = 0, pw = 0, pio = 0;
	long cwait = 100000, clen = 0, cwas = 0, cbad = 0; bool cdone = 0;
	long pleft = 0, pwait = 1000000, pheld = 0, pcount = 0, ptotal = 0, pstill = 0, psnd = -1; int pbad = 0; std::vector<unsigned> pimg, pfirst;
	unsigned seed = 12345; auto rnd = [&]() { seed = seed * 1103515245u + 12345u; return (long)(seed >> 1); };
	while (fr < frames) {
		bool ce = t->ce_pix;
		// pre=1 reads the picture just before the pixel clock edge, as the video output of the core does
		unsigned b_rgb = t->rgb; bool b_hs = t->hsync, b_vs = t->vsync, b_hb = t->hblank, b_vb = t->vblank;
		// cointest=1: the coin button of one or the other controller at any moment, held 0.02 to 2 s
		if (o["cointest"] && fr >= 60) {
			if (cwait > 0) { if (!--cwait) { double u = rnd() % 100000 / 1e5; clen = cwas < 6 ? (long)(983040 * (1 + u / 4)) : (long)(983040 * pow(100.0, u)); (rnd() >> 8 & 1 ? t->joy_1 = o["joy1"] = 256 : t->joy_0 = o["joy"] = 256); cwas++; } }
			else if (!--clen) { t->joy_0 = t->joy_1 = 0; o["joy"] = o["joy1"] = 0; cwait = 4915200 + rnd() % 9830400; }
			if (cwait == 2000000 || (cwait && fr == frames - 1 && !cdone)) { int c = B(ram__DOT__mem)[0xf4]; if (c != cwas) cbad++; cdone = fr == frames - 1; }
		}
		// pev=n pauses about every n frames, at another point of the picture and for another time
		// each time. The paused clocks are left out of all files, so these must be the same as
		// those of a run without pauses. During the pause the picture and the sound must stand still.
		if (o["pev"]) {
			if (!pleft && !B(halt) && !--pwait) { pleft = 1 + rnd() % (264 * 384 * 8 * 5); pwait = 1 + rnd() % (264L * 384 * 8 * 2 * o["pev"]); t->pause = 1; }
			else if (pleft && !--pleft) t->pause = 0;
			if (B(halt)) {
				if (!pheld) { pcount++; pfirst.clear(); pimg.clear(); psnd = -1; }
				tick(); pheld++;
				if (pheld > 64) { if (psnd < 0) psnd = t->audio; if (psnd != t->audio) pbad |= 1; }
				if (ce) pimg.push_back(t->rgb << 4 | t->hblank << 3 | t->vblank << 2 | t->hsync << 1 | t->vsync);
				if (pimg.size() == 264 * 384) { if (pfirst.empty()) pfirst = pimg; else { pstill++; if (pfirst != pimg) pbad |= 2; } pimg.clear(); }
				continue;
			}
			if (pheld) { if (pheld % (264 * 384 * 8)) pbad |= 4; ptotal += pheld; pheld = 0; }
		}
		tick(); clk++;
		long T = clk * 3 / 8;
		unsigned a = B(a);
		if (B(mem_wr) && !pw && (a & 0xf000) == 0xa000) fprintf(lg, "%ld reg %04x %02x\n", T, a, B(dout));
		if (o["memlog"] && B(mem_wr) && !pw && a >= 0x8800 && a < 0x9860) fprintf(ml, "%ld %04x %02x\n", clk, a, B(dout));
		if (B(io_wr) && !pio) fprintf(lg, "%ld ay %04x %02x\n", T, a & 255, B(dout));
		if (pcf && fr >= o["trace"] && fr < o["until"]) {        // every byte the processor reads or writes
			bool m = !B(mreq_n) && (!B(rd_n) || !B(wr_n)); static bool pm = 0; static unsigned la; static char lk; static int ld;
			if (m) { la = a; lk = !B(wr_n) ? 'w' : !B(m1_n) ? 'x' : 'r'; ld = B(wr_n) ? B(din) : B(dout); }
			if (!m && pm) fprintf(pcf, "%ld %c %04x %02x nmi %d irq %d\n", T, lk, la, ld, B(nmi), B(irq));
			pm = m;
		}
		pw = B(mem_wr); pio = B(io_wr);
		if (clk % 1024 == 0) { short x = (short)t->audio; fwrite(&x, 2, 1, au); }
		if (ce) {
			bool n_hs = o["pre"] ? b_hs : t->hsync, n_vs = o["pre"] ? b_vs : t->vsync, n_hb = o["pre"] ? b_hb : t->hblank, n_vb = o["pre"] ? b_vb : t->vblank; unsigned n_rgb = o["pre"] ? b_rgb : t->rgb;
			if (n_hs && !phs) { hp = clk - lhs; lhs = clk; }
			if (n_vs && !pvs) { vp = clk - lvs; lvs = clk; }
			phs = n_hs; pvs = n_vs;
			if (!n_hb && !n_vb) { img.push_back(n_rgb); img.push_back(n_rgb >> 8); img.push_back(n_rgb >> 16); img.push_back(0); }
		}
		if (B(vbl_tick)) {
			if (fr && img.size() != 256 * 240 * 4) fprintf(stderr, "frame %ld: %zu pixels\n", fr, img.size() / 4);
			img.resize(256 * 240 * 4);
			if (img != last) { fwrite(img.data(), 1, img.size(), rw); last = img; pics++; }
			img.clear();
			fprintf(ix, "%ld\n", pics - 1); fprintf(lg, "%ld frame %04lx 00\n", T, fr);
			fwrite(&B(ram__DOT__mem)[0], 1, 2048, rm); fwrite(&B(video__DOT__vram__DOT__mem)[0], 1, 1024, rm);
			fwrite(&B(video__DOT__cram__DOT__mem)[0], 1, 1024, rm); fwrite(&B(video__DOT__obj_ram__DOT__mem)[0], 1, 96, rm);
			fr++;
			auto e = script.equal_range(fr); for (auto i = e.first; i != e.second; ++i) o[i->second.first] = i->second.second;
			apply();
		}
	}
	printf("line %.4f kHz, picture %.4f Hz, %ld lines\n", 49152.0 / hp, 49152000.0 / vp, vp / hp);
	if (o["pev"]) printf("pauses %ld, %ld pictures long together, %ld pictures compared with the first of their pause, faults %d (1 sound, 2 picture, 4 length)\n", pcount, ptotal / (264 * 384 * 8), pstill, pbad);
	if (o["cointest"]) printf("coin button pressed %ld times, credits %d, checks that did not agree %ld\n", cwas, (int)B(ram__DOT__mem)[0xf4], cbad);
	fclose(au); fclose(lg); fclose(ix); fclose(rw); fclose(rm); if (pcf) fclose(pcf);
}
