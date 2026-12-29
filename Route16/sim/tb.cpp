// Runs the board and saves the same files as cap.lua: run.ram, run.pix, writes.log, sound.s16
// tb rom frames folder [key=value]
//   mame=1  start, interrupt and wait states as in MAME     game=0-4
//   every= pixevery=  which frames to save      script=file  lines "frame name value", name m4023 writes to RAM
//   patch=addr:byte,addr:byte   changes of MAME in the program of CPU A
//   trace=n what the processors read and write from frame n on, tracelen=3 frames
//   bdelay=n  CPU B starts n clocks later, for when both use the same byte in the same clock
//   frozen=1  stops both processors at the end of a frame while its picture is drawn, as MAME draws it
//   pauses=n  n pauses at random moments, up to 2.5 pictures long. Stopped time is not counted, all files must stay the same (not with mame=1)
//   pre=1  the picture is read just before the edge of ce_pix, as the scaler does, instead of after it
//   shorter=1 or 2  the menu item, only with 8 clocks for a dot
//   coins=1  coin and service button for 20 to 2000 ms at random moments, prints the credits
//   late=n  a frame ends n dots later. 4 for mame_order.py: an access is 2 clocks later here than in that MAME
//   irq0=1  an interrupt waits at the start    audio=1  sound file    irqlog=1  interrupts and returns
#include "Vtop.h"
#include "Vtop___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <fstream>
#include <map>
#include <random>
#include <sstream>
#include <string>
#include <vector>
#define B(x) r->top__DOT__board__DOT__##x
#define MEM(m) B(m##__DOT__mem)
typedef std::vector<unsigned char> bytes;
int main(int argc, char **argv)
{
	if (argc < 4) return 2;
	std::map<std::string, long> opt = {{"every",60},{"pixevery",0},{"pause",0},{"mame",0},{"game",0},{"dsw",0xA0},{"p1",0},{"p2",0},{"joy",0},{"joy1",0},{"joy2",0},{"hadj",0},{"vadj",0},{"irq0",0},{"bdelay",0},{"frozen",0},{"late",0},{"audio",0},{"irqlog",0},{"trace",0},{"tracelen",3},{"pauses",0},{"pre",0},{"coins",0},{"shorter",0}};
	std::multimap<long, std::pair<std::string,long>> script; std::string patch;
	for (int i = 4; i < argc; i++) {
		std::string a = argv[i]; size_t e = a.find('='); std::string k = a.substr(0, e), v = a.substr(e + 1);
		if (k == "script") { std::ifstream f(v); std::string l; if (!f) { perror(v.c_str()); return 2; } while (std::getline(f, l)) { std::istringstream s(l); long fr; std::string n, x; if (s >> fr >> n >> x) script.insert({fr, {n, strtol(x.c_str(), 0, 0)}}); } }
		else if (k == "patch") patch = v;
		else opt[k] = strtol(v.c_str(), 0, 0);
	}
	bytes rom(0x6200);
	FILE *f = fopen(argv[1], "rb"); if (!f) { perror(argv[1]); return 2; }
	size_t n = fread(rom.data(), 1, rom.size(), f); fclose(f); if (n != rom.size()) { fprintf(stderr, "rom image is %zu bytes\n", n); return 2; }
	{ std::istringstream s(patch); std::string p; while (std::getline(s, p, ',')) { unsigned a, b; if (sscanf(p.c_str(), "%x:%x", &a, &b) == 2) rom[a] = b; } }
	long frames = atol(argv[2]); std::string dir = argv[3];
	auto open = [&](const char *n) { FILE *o = fopen((dir + "/" + n).c_str(), "wb"); if (!o) { perror(dir.c_str()); exit(2); } return o; };
	auto *t = new Vtop; auto *r = t->rootp;
	auto apply = [&]() {
		t->dsw = opt["dsw"]; t->p1 = opt["p1"]; t->p2 = opt["p2"]; t->use_joy = opt["joy"]; t->joy1 = opt["joy1"]; t->joy2 = opt["joy2"];
		t->as_mame = opt["mame"]; t->game = opt["game"]; t->pause = opt["pause"]; t->h_adj = opt["hadj"] & 15; t->v_adj = opt["vadj"] & 15; t->shorter = opt["shorter"] & 3;
	};
	auto tick = [&]() { bool c = t->cpu_step; t->clk = 0; t->cpu_clk = 0; t->eval(); t->clk = 1; t->cpu_clk = c; t->eval(); };
	auto run_script = [&](long fr) { auto q = script.equal_range(fr); for (auto i = q.first; i != q.second; ++i) { auto &k = i->second.first; if (k[0] == 'm' && k.size() == 5) MEM(ram)[strtol(k.c_str() + 1, 0, 16) & 0x3FF] = i->second.second; else opt[k] = i->second.second; } apply(); };
	run_script(0); t->reset = 1; t->eval();
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); }
	t->rom_wr = 0;
	while (!(B(v) == 248 && B(h) == 0)) tick();
	t->reset = 0; tick(); if (opt["irq0"]) B(a_int) = 1;
	FILE *ram = open("run.ram"), *pix = open("run.pix"), *log = open("writes.log"), *au = opt["audio"] ? open("sound.s16") : nullptr, *tr = opt["trace"] ? open("trace.log") : nullptr, *il = opt["irqlog"] ? open("irq.log") : nullptr;
	const double hz = 5e6 * DIV; double next_au = 0; long hw = 0, vw = 0, overlap = 0, clk = 0, fr = 0, px = 0, py = 0, w = 0, hts = 0, vts = 0, hp = 0, vp = 0, width = 0, height = 0, wp = 0;
	bool fz = false; std::vector<unsigned> img(256 * 240, 0); int po0 = -1, po1 = -1; bool oldack = false, phs = false, pvs = false, phb = true; long pc = 0;
	auto w32 = [](FILE *o, unsigned x) { fwrite(&x, 4, 1, o); };
	const int EH = opt["late"] ? opt["late"] - 1 : 319, EV = opt["late"] ? 248 : 247;
	std::mt19937 rnd(5); long pn = 0, left = opt["pauses"], total = 0; const long FR = 320 * 260 * DIV; long nextp = left ? FR + rnd() % (frames * FR / left) : -1, endp = -1, stopped = 0;
	struct press { long from, to; int bit; double ms; }; std::vector<press> coin; size_t ci = 0; const int credit = opt["game"] < 2 ? 0x20 : 0x0F;
	if (opt["coins"]) { long at = 5 * (long)hz; for (int b : {7, 8, 17, 18}) for (double ms : {20., 40., 100., 300., 1000., 2000.}) { if (b > 8 && ms > 100) continue; long f = at + rnd() % FR; coin.push_back({f, f + (long)(ms * hz / 1000), b, ms}); at = coin.back().to + (long)(hz / 4); } }
	auto bcd = [](int x) { return (x >> 4) * 10 + (x & 15); }; int had = 0;
	std::vector<unsigned> simg(256 * 240, 0); int sw = 0, sh = 0; long s0 = 0, s1 = 0, sbad = 0, want = -1, sfirst = 0, slast = 0; bool svb = true;
	while (fr < frames || fz || want >= 0) {
		total++;
		if (left > 0 && total >= nextp) { if (endp < 0) { opt["pause"] = t->pause = 1; pn++; endp = total + 1 + rnd() % (FR * 5 / 2); } else if (total >= endp) { opt["pause"] = t->pause = 0; endp = -1; left--; nextp = total + rnd() % (2 * (frames * FR / opt["pauses"])); } }
		if (ci < coin.size()) { auto &c = coin[ci]; if (clk == c.from) { had = bcd(MEM(ram)[credit]); opt[c.bit > 9 ? "joy2" : "joy1"] = 1 << (c.bit % 10); opt["joy"] = 1; apply(); } if (clk == c.to) { opt["joy1"] = opt["joy2"] = 0; apply(); }
			if (clk == c.to + (long)(hz / 5)) { int n = bcd(MEM(ram)[credit]); printf("%s player %d %4.0f ms: %d credits, %+d%s\n", c.bit % 10 == 7 ? "coin   " : "service", c.bit > 9 ? 2 : 1, c.ms, n, n - had, n - had == 1 ? "" : "  WRONG"); ci++; } }
		const bool halt = !B(run) && !fz && opt["pauses"]; stopped += halt; const unsigned prgb = t->rgb; const bool phbl = t->hblank, pvbl = t->vblank;
		bool ce = B(ce_dot), cp = t->ce_pix; int h = B(h), v = B(v);
		if (!fz && B(a_wr)) { int a = B(aa), d = B(ado); double s = clk / hz;
			if ((a >> 11) == 9) fprintf(log, "%.7f 0 %02X\n", s, d);
			if ((a >> 11) == 10) fprintf(log, "%.7f 1 %02X\n", s, d);
			if ((a >> 11) == 11) fprintf(log, "%.7f p %02X\n", s, d);
			if ((a >> 11) == 13) fprintf(log, "%.7f %s %02X %04X\n", s, a & 0x100 ? "a" : "d", d, a);
		}
		if (!fz && B(b_wr) && (B(ba) >> 11) == 5) fprintf(log, "%.7f v %02X\n", clk / hz, B(bdo));
		if (tr && fr >= opt["trace"] && fr < opt["trace"] + opt["tracelen"]) {
			if (B(a_wr)) fprintf(tr, "A w%04X %02X %.7f\n", B(aa), B(ado), clk / hz);
			if (B(a_rd_end) && (B(aa) >> 14) == 1) fprintf(tr, "A r%04X %02X %.7f\n", B(aa), B(adi), clk / hz);
			if (B(b_wr)) fprintf(tr, "B w%04X %02X %.7f\n", B(ba), B(bdo), clk / hz);
			if (B(b_rd_end) && (B(ba) >> 14) == 1) fprintf(tr, "B r%04X %02X %.7f\n", B(ba), B(bdi), clk / hz);
		}
		if (il) { bool ack = !B(a_m1_n) && !B(a_iorq_n); if (ack && !oldack) fprintf(il, "%.7f ack v=%d\n", clk / hz, v); oldack = ack; }
		t->b_hold = clk < opt["bdelay"] * 2 * DIV; tick(); if (!fz && !halt) clk++;
		if (au && clk / hz >= next_au) { short s = (short)t->audio; fwrite(&s, 2, 1, au); next_au += 1 / 48000.0; }
		if (opt["shorter"] && cp && !halt) {      // this picture is read just before the edge of ce_pix, and it ends a line later
			if (!phbl && !pvbl) { if (!sw) s0 = clk; if (sw < 256 && sh < 240) simg[sh * 256 + sw] = 0xFF000000u | (prgb & 1 ? 255u : 0) << 16 | (prgb & 2 ? 255u : 0) << 8 | (prgb & 4 ? 255u : 0); sw++; s1 = clk; }
			if (phbl && sw) { if (fr > 2) { sbad += sw != 256; if (sh == 100) { sfirst = s0 - hts; slast = s1 - hts; } } sw = 0; sh++; }
			if (pvbl && !svb) { if (fr > 2) sbad += sh != 240; if (want >= 0) { w32(pix, want); fwrite(simg.data(), 4, simg.size(), pix); want = -1; } sh = 0; }
			svb = pvbl;
		}
		if (!ce || halt) continue;
		// the picture is one dot behind the counters
		if (t->hsync && !phs) { hp = clk - hts; hts = clk; }
		if (!t->hsync && phs) hw = clk - hts;
		if (!t->vsync && pvs) vw = clk - vts;
		if ((t->hsync && !t->hblank) || (t->vsync && !t->vblank && !t->hblank)) overlap++;
		if (t->vsync && !pvs) { vp = clk - vts; vts = clk; }
		const unsigned c3 = opt["pre"] ? prgb : t->rgb; const bool hbl = opt["pre"] ? phbl : t->hblank, vbl = opt["pre"] ? pvbl : t->vblank;
		if (!hbl && !vbl) {
			static const unsigned pal[2] = {0, 255};
			if (w < 256 && height < 240) img[height * 256 + w] = 0xFF000000u | pal[c3 & 1] << 16 | pal[c3 >> 1 & 1] << 8 | pal[c3 >> 2];
			w++;
		}
		if (hbl && !phb && w) { width = w; w = 0; height++; }
		phb = hbl; phs = t->hsync; pvs = t->vsync;
		if (h == EH && v == EV && fz) { w32(pix, fr); fwrite(img.data(), 4, img.size(), pix); fz = false; run_script(fr); height = 0; w = 0; }
		else if (h == EH && v == EV && clk > 1000 * DIV) {
			fr++;
			if (fr % opt["every"] == 0) {
				w32(ram, fr); for (int i = 0; i < 0x400; i++) fputc(MEM(ram)[i], ram);
				for (int i = 0; i < 0x4000; i++) fputc(MEM(vram0)[i], ram);
				for (int i = 0; i < 0x4000; i++) fputc(MEM(vram1)[i], ram);
				fputc(B(out0), ram); fputc(B(out1), ram);
			}
			if (opt["frozen"] && opt["pixevery"] && fr % opt["pixevery"] == 0) { fz = true; t->pause = 1; height = 0; w = 0; continue; }
			if (opt["pixevery"] && fr % opt["pixevery"] == 0 && opt["shorter"]) want = fr;
			else if (opt["pixevery"] && fr % opt["pixevery"] == 0) { w32(pix, fr); fwrite(img.data(), 4, img.size(), pix); }
			run_script(fr); wp = height; height = 0; w = 0;
		}
	}
	if (opt["shorter"]) printf("shorter picture: %ld lines or pictures of wrong size, first dot %.3f us, last dot %.3f us after the start of the line sync\n", sbad, sfirst / hz * 1e6, slast / hz * 1e6);
	if (opt["pauses"]) printf("%ld pauses, %.1f pictures stopped\n", pn, stopped / (double)FR);
	fclose(ram); fclose(pix); fclose(log); if (au) fclose(au); if (il) fclose(il);
	printf("hsync %.3f kHz, vsync %.3f Hz, %ld x %ld, sync %ld dots and %.2f lines, %ld dots of sync in the picture\n", hz / 1000 / hp, hz / vp, width, wp, hw / DIV, vw / DIV / 320.0, overlap);
	return 0;
}
