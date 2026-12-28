// Runs the board and writes pictures, sound (s16le, 48 kHz) and register writes
// in the same form as mame_frames.lua.
//   tb rom.bin frames out_prefix [key=value ...]
//   keys: dsw0 dsw1 p1 p2 sys coin, joy joy1 usejoy (MiSTer controls), flip orig hadj vadj pause reset, script=<file>
//   lead: clocks between the end of the reset and the first frame start; early: clocks that inputs come before it
//   replay=<prefix>: no program. The memory of every frame of a MAME run is put in and drawn.
//   every=n: only every n-th frame of it, the others are marked -1
//   shift=n: inputs come n frames earlier (a core whose frames are longer than MAME's is ready with
//            the start in an earlier frame)
//   nopic=1: no pictures
//   shorter=1|2: the shorter pictures. pre=1: pixels are read just before the clock edge, as the MiSTer framework does
//   pauses=n seed=n: n pauses at random clocks from pfrom= on, each exactly 2 pictures long. They are left out of
//            all files, so these must be the same as without. Picture and sound must stand still in each.
//   pauses=n free=1 bylatch=1: pauses of random length (up to 3 pictures); script steps follow the writes to the
//            sound latch, one per round of the program, so the inputs come at the same place of the game
//   still=1: at every frame start the processors stand still for one more picture, and that picture is saved.
//            It shows the memory of one moment, as MAME draws it. Without it a picture is what the monitor gets.
// script lines: "frame name value", a name of four hex digits is an address of the work memory
#include "Vtop.h"
#include "Vtop___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <map>
#include <string>
#include <vector>
#include <algorithm>
#include <fstream>
#include <sstream>
#define B(x) r->top__DOT__board__DOT__##x
#ifndef HT
#define HT 425
#define EX 14
#endif
#ifndef DIV          // clocks per pixel, 2 in the short build without pictures
#define DIV 8
#endif
int main(int argc, char **argv)
{
	if (argc < 4) return 2;
	std::string replay;
	std::map<std::string, long> o = {{"dsw0",0x02},{"dsw1",0xf0},{"p1",0x3f},{"p2",0x3f},{"sys",0xc0},{"lead",4*DIV},{"every",1}};
	std::multimap<long, std::pair<std::string,long>> script;
	for (int i = 4; i < argc; i++) {
		std::string a = argv[i]; size_t e = a.find('='); std::string k = a.substr(0, e), v = a.substr(e + 1);
		if (k == "script") {
			std::ifstream f(v); if (!f) { fprintf(stderr, "script\n"); return 2; } std::string line;
			while (std::getline(f, line)) { std::istringstream s(line); long fr; std::string n, val;
				if (s >> fr >> n >> val) script.insert({fr, {n, strtol(val.c_str(), 0, 0)}}); }
		} else if (k == "replay") replay = v; else o[k] = strtol(v.c_str(), 0, 0);
	}
	std::vector<unsigned char> rom(0x26320, 0);
	FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) { fprintf(stderr, "rom\n"); return 2; } fclose(f);
	long frames = atol(argv[2]); std::string p = argv[3];
	auto *t = new Vtop; auto *r = t->rootp;
	const long FRAME = (o["orig"] ? 448 * 256 : HT * (256 + EX)) * DIV;
	auto apply = [&]() { t->dsw0 = o["dsw0"]; t->dsw1 = o["dsw1"]; t->p1 = o["p1"]; t->p2 = o["p2"]; t->sys = o["sys"]; t->coin = o["coin"]; t->flip = o["flip"]; t->orig = o["orig"];
		t->joy_0 = o["joy"]; t->joy_1 = o["joy1"]; t->use_joy = o["usejoy"]; t->h_adj = o["hadj"] & 15; t->v_adj = o["vadj"] & 15; t->shorter = o["shorter"]; t->pause = o["pause"]; t->reset = o["reset"]; };
	auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	apply(); t->reset = 1;
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); }
	t->rom_wr = 0;
	// MAME starts at the vertical blanking. T80 needs some clocks to come out of the reset.
	do { tick(); } while (!B(vbl_tick));
	for (long i = 0; i < FRAME - o["lead"]; i++) tick();
	t->reset = 0;
	for (long i = 0; i <= o["lead"]; i++) tick();
	FILE *au = fopen((p + ".s16").c_str(), "wb"), *lg = fopen((p + ".log").c_str(), "w"), *ix = fopen((p + ".idx").c_str(), "w"),
		*rw = fopen((p + ".raw").c_str(), "wb"), *rm = fopen((p + ".ram").c_str(), "wb");
	std::vector<unsigned char> img, last; long fr = 0, clk = 0, pics = 0, lhs = 0, lvs = 0, hp = 0, vp = 0; bool phs = 0, pvs = 0, pw = 0, ps = 0;
	if (!replay.empty()) {
		std::ifstream l(replay + ".log"), m(replay + ".ram", std::ios::binary); std::string line; std::vector<unsigned char> st(6404), old(6404, 1), img, last; long pics = 0, n = 0;
		t->pause = 1; for (int i = 0; i < 64; i++) tick();
		while (std::getline(l, line)) {
			long T; char kind[16]; unsigned a, d; if (sscanf(line.c_str(), "%ld %15s %x %x", &T, kind, &a, &d) != 4) continue;
			if (!strcmp(kind, "reg") && a >= 0xe800 && a < 0xec00) st[6400 + (a >> 8 & 3)] = d;
			if (strcmp(kind, "frame")) continue;
			m.read((char *)st.data(), 6400);
			if (++n % o["every"] == 0 && (memcmp(&st[0x800], &old[0x800], 0x900) || memcmp(&st[6400], &old[6400], 4))) {
				old = st; memcpy(&B(video__DOT__vram__DOT__mem)[0], &st[0x800], 2048); memcpy(&B(video__DOT__obj_ram__DOT__mem)[0], &st[0x1000], 256);
				B(video_reg) = st[6400]; B(scroll_y) = st[6401]; B(scroll_x) = st[6402] | st[6403] << 8; img.clear();
				for (long i = 0; i < FRAME; i++) { bool ce = t->ce_pix; tick(); if (ce && !t->hblank && !t->vblank) { img.push_back(t->rgb); img.push_back(t->rgb >> 8); img.push_back(t->rgb >> 16); img.push_back(0); } }
				if (img != last) { fwrite(img.data(), 1, img.size(), rw); last = img; pics++; }
			}
			fprintf(ix, "%ld\n", n % o["every"] ? -1 : pics - 1);
		}
		fclose(rw); fclose(ix); return 0;
	}
	long next = FRAME, early = o["early"]; double at = 0; bool nopic = o["nopic"], still = o["still"];
	auto pix = [&]() { img.push_back(t->rgb); img.push_back(t->rgb >> 8); img.push_back(t->rgb >> 16); img.push_back(0); };
	// the clocks of the pauses (sorted), without the time spent in them
	std::vector<long> when; long np = o["pauses"], pfrom = (o.count("pfrom") ? o["pfrom"] : 60) * FRAME, moved = 0, loud = 0, steps = 0, applied = 0, nmis = 0, longest = 0, inside = 0; bool pc = 0;
	srand(o["seed"] + 1); auto rnd = [&](long n) { return (long)(((unsigned long)rand() << 31 | rand()) % n); };
	for (long i = 0; i < np; i++) when.push_back(pfrom + rnd(frames * FRAME - pfrom - 2 * FRAME));
	std::sort(when.begin(), when.end()); size_t wi = 0;
	auto step = [&](long k) {
		auto e = script.equal_range(k);
		for (auto i = e.first; i != e.second; ++i) {
			const std::string &n = i->second.first;
			if (n.size() == 4 && n[0] == 'c' && n != "coin") B(ram__DOT__mem)[strtol(n.c_str(), 0, 16) & 0x7ff] = i->second.second;
			else o[n] = i->second.second;
		}
		apply();
	};
	std::vector<unsigned char> hold; bool pre = o["pre"], sh = o["shorter"];
	while (fr < frames) {
		while (wi < when.size() && clk == when[wi]) {
			wi++; t->pause = 1; std::vector<unsigned> one, two; long len = o["free"] ? 1 + rnd(3 * FRAME) : 2 * FRAME; short a0 = 0; longest = std::max(longest, len); inside += len;
			for (long i = 0; i < len; i++) {
				bool ce = t->ce_pix; bool on = !t->hblank && !t->vblank; if (ce && !o["free"]) (i < FRAME ? one : two).push_back(on ? t->rgb : 0);
				tick(); if (i == 200) a0 = t->audio; if (i > 200 && (short)t->audio != a0) { loud++; a0 = t->audio; }
				if (t->ce_pix) { phs = t->hsync; pvs = t->vsync; }
			}
			// the first line shows what was still in the line buffers and the pixels in the pipeline
			if (!o["free"]) for (size_t i = 900; i < one.size(); i++) if (one[i] != two[i]) { moved++; break; }
			t->pause = 0;
		}
		bool ce = t->ce_pix;
		if (pre && ce && !t->hblank && !t->vblank) pix();
		tick(); clk++;
		long T = clk * 3 / DIV;
		if (B(mem_wr) && !pw) { unsigned a = B(a);
			if (a >= 0xe800 && a <= 0xed00) fprintf(lg, "%ld reg %04x %02x\n", T, a, B(dout));
			if (a == 0xef00 && o["bylatch"]) step(++steps + 1);
			if (a == 0xef00) fprintf(lg, "%ld latch %04x %02x\n", T, a, B(dout)); }
		if (B(smem_wr) && !ps && B(sa) >= 0x8000) fprintf(lg, "%ld ay %04x %02x\n", T, B(sa), B(sdout));
		pw = B(mem_wr); ps = B(smem_wr);
		if (clk >= at) { at += 53248.0 / 48 * DIV / 8; short x = (short)t->audio; fwrite(&x, 2, 1, au); }
		if (ce) {
			if (t->hsync && !phs) { hp = clk - lhs; lhs = clk; }
			if (t->vsync && !pvs) { vp = clk - lvs; lvs = clk; }
			phs = t->hsync; pvs = t->vsync;
			if (!nopic && !still && !pre && !t->hblank && !t->vblank) pix();
		}
		{ bool at66 = B(a) == 0x66 && !B(mreq_n) && !B(rd_n); if (at66 && !pc) nmis++; pc = at66; }   // not the refresh addresses
		if (clk == next - early && !o["bylatch"]) step(fr + 1 + o["shift"]);
		if (B(vbl_tick)) {
			next = clk + FRAME;
			if (clk > (frames + 400) * FRAME) break;
			if (still) {
				tick(); clk++; t->pause = 1;
				for (long i = 1; i < FRAME + 64; i++) { ce = t->ce_pix; tick(); if (i >= 64 && ce && !t->hblank && !t->vblank) pix(); }
				for (long i = 64; i < FRAME; i++) tick();
				t->pause = 0; clk--;
			}
			if (fr && !nopic && img.size() != 320 * 224 * 4) fprintf(stderr, "frame %ld: %zu pixels\n", fr, img.size() / 4);
			img.resize(320 * 224 * 4);
			if (sh) {      // the last line comes after the end of the picture: this is the picture before, one frame late in idx
				hold.resize(320 * 224 * 4); std::vector<unsigned char> whole(hold.begin() + 320 * 4, hold.end()); whole.insert(whole.end(), img.begin(), img.begin() + 320 * 4); hold = img; img = whole;
			}
			if (img != last) { fwrite(img.data(), 1, img.size(), rw); last = img; pics++; }
			img.clear();
			fprintf(ix, "%ld\n", pics - 1); fprintf(lg, "%ld frame %04lx 00\n", T, fr);
			fwrite(&B(ram__DOT__mem)[0], 1, 2048, rm); fwrite(&B(video__DOT__vram__DOT__mem)[0], 1, 2048, rm);
			fwrite(&B(video__DOT__obj_ram__DOT__mem)[0], 1, 256, rm); fwrite(&B(sram__DOT__mem)[0], 1, 2048, rm);
			fr++;
		}
	}
	if (np) printf("%zu pauses, %.1f pictures long together (longest %.2f), picture moved in %ld, sound changed in them %ld times\n", wi, (double)inside / FRAME, (double)longest / FRAME, moved, loud);
	printf("NMI routine entered %ld times\n", nmis);
	printf("line %.4f kHz, picture %.4f Hz, %.0f lines\n", 53248.0 / hp, 53248000.0 / vp, (double)vp / hp);
	fclose(au); fclose(lg); fclose(ix); fclose(rw); fclose(rm);
}
