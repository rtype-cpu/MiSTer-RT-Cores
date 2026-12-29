// Runs the board and writes pictures, sound (s16le, 48 kHz) and register writes
// in the same form as mame_frames.lua.
//   tb rom.bin frames out_prefix [key=value ...]
//   keys: mame dsw0 dsw1 sys in0 joy joy1 (joy switches to the MiSTer controls)
//         reset hadj vadj pause pics=0/1 script=<file>
//         pics=n (n > 1: only every n-th picture) cmp=<file> (crc32 of each MAME picture from crc.py: the
//         pictures equal to the one MAME hands over a frame later are only counted, the others are saved)
//         early=1 (read the picture just before the clock edge of ce_pix, not after it)
//         pauses=n (n pauses at random clocks; the paused time is left out of all files, which must then
//         be the same as without) coins=n (n presses of 20 ms to 2 s, printed with the credits) seed from=<frame>
// script lines: "frame name value"; name "score" writes a decimal score for player 1 into the work RAM
// and lets the program add 10 points, because it looks for an extra submarine only then
// name "lives" writes the number of submarines
// the log has a line "ships" when the number of submarines (b029) changes, with the score
#include "Vtop.h"
#include "Vtop___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <map>
#include <string>
#include <vector>
#include <fstream>
#include <sstream>
#include <random>
static unsigned crc(const std::vector<unsigned char> &d)
{
	static unsigned t[256]; if (!t[1]) for (unsigned i = 0; i < 256; i++) { unsigned c = i; for (int k = 0; k < 8; k++) c = c & 1 ? 0xEDB88320u ^ (c >> 1) : c >> 1; t[i] = c; }
	unsigned c = ~0u; for (unsigned char b : d) c = t[(c ^ b) & 255] ^ (c >> 8); return ~c;
}
#define B(x) r->top__DOT__board__DOT__##x
int main(int argc, char **argv)
{
	if (argc < 4) return 2;
	std::map<std::string, long> o = {{"mame",0},{"dsw0",0x1f},{"dsw1",0xfc},{"sys",0xc0},{"in0",0},{"joy",0},{"joy1",0},
		{"usejoy",0},{"hadj",0},{"vadj",0},{"pause",0},{"reset",0},{"delay",0},{"early",0},{"pauses",0},{"coins",0},{"seed",1},{"from",80},{"pics",1}};
	std::multimap<long, std::pair<std::string,long>> script; std::vector<unsigned> ref; long same = 0, other = 0;
	for (int i = 4; i < argc; i++) {
		std::string a = argv[i]; size_t e = a.find('='); std::string k = a.substr(0, e), v = a.substr(e + 1);
		if (k == "script") {
			std::ifstream f(v); std::string line;
			while (std::getline(f, line)) { std::istringstream s(line); long fr; std::string n, val;
				if (s >> fr >> n >> val) script.insert({fr, {n, strtol(val.c_str(), 0, 0)}}); }
		} else if (k == "cmp") { std::ifstream f(v); unsigned x; while (f >> std::hex >> x) ref.push_back(x);
		} else o[k] = strtol(v.c_str(), 0, 0);
	}
	std::vector<unsigned char> rom(0x24B00, 0);
	FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) { fprintf(stderr, "rom\n"); return 2; } fclose(f);
	long frames = atol(argv[2]); std::string p = argv[3];
	auto *t = new Vtop; auto *r = t->rootp;
	auto apply = [&]() { t->mame = o["mame"]; t->dsw0 = o["dsw0"]; t->dsw1 = o["dsw1"]; t->sys = o["sys"]; t->in0 = o["in0"];
		t->joy_0 = o["joy"]; t->joy_1 = o["joy1"]; t->use_joy = o["usejoy"]; t->h_adj = o["hadj"] & 15; t->v_adj = o["vadj"] & 15; t->pause = o["pause"]; t->reset = o["reset"]; };
	auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	apply(); t->reset = 1;
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); }
	t->rom_wr = 0;
	do { tick(); } while (!B(vbl_tick));       // MAME starts at the vertical blanking
	// delay: hold the reset for this many 18.432 MHz ticks after the start of the blanking
	const long hold = o["delay"] * 8 / 3; t->reset = hold > 0;
	FILE *au = fopen((p + ".s16").c_str(), "wb"), *lg = fopen((p + ".log").c_str(), "w"), *ix = fopen((p + ".idx").c_str(), "w"),
		*rw = fopen((p + ".raw").c_str(), "wb"), *rm = fopen((p + ".ram").c_str(), "wb");
	std::vector<unsigned char> img, last; long fr = 0, clk = 0, pics = 0, lhs = 0, lvs = 0, hp = 0, vp = 0, rsts = 0; bool phs = 0, pvs = 0, pw = 0, pio = 0, sw = 0, sio = 0, prst = 0;
	std::mt19937 rnd(o["seed"]); long real = 0, pnext = -1, pend = 0, pn = 0, ptaken = 0, pfr = 0, pbad = 0; bool phold = 0; std::vector<unsigned char> pimg;
	long cnext = -1, cend = -1, clook = -1, cn = 0, cbad = 0, clen = 0; int cbit = 0, cred = 0; const double MS = 49152;
	while (fr < frames) {
		bool ce = t->ce_pix;
		unsigned rgb = t->rgb; bool hbl = t->hblank, vbl = t->vblank;
		if (o["pauses"] && fr >= o["from"]) {   // 1 clock to 0.3 seconds, every fourth one shorter than a picture
			if (pnext < 0) pnext = real + rnd() % long(300 * MS);
			if (real == pnext && pn < o["pauses"]) { t->pause = 1; pn++; pend = real + 1 + rnd() % long((pn % 4 ? 300 : 16) * MS); }
			if (t->pause && real >= pend) { t->pause = 0; pnext = real + 1 + rnd() % long(300 * MS); }
		}
		tick(); real++;
		if (B(hold)) {
			if (!phold) { phold = 1; ptaken++; pimg.clear(); img.clear(); }
			if (ce && !t->hblank && !t->vblank) img.push_back(t->rgb), img.push_back(t->rgb >> 8), img.push_back(t->rgb >> 16);
			if (B(vbl_tick)) { pfr++; if (img.size() != 256 * 224 * 3 || (!pimg.empty() && img != pimg)) pbad++; pimg = img; img.clear(); }
			continue;
		}
		if (phold) { phold = 0; img.clear(); }
		clk++;
		if (o["coins"] && fr >= o["from"]) {
			auto &cr = B(ram__DOT__mem)[0x010];
			if (cnext < 0) cnext = clk + rnd() % long(100 * MS);
			if (clk == cnext && cn < o["coins"]) { static const int L[] = {20, 20, 25, 33, 20, 50, 100, 20, 250, 20, 500, 20, 1000, 20, 2000, 20};
				clen = L[cn % 16]; cbit = rnd() & 1; cred = cr; if (cred > 90) cr = cred = 0; cend = clk + long(clen * MS); (cn & 2 ? t->joy_1 : t->joy_0) = 0x100 << cbit; cn++; }
			if (clk == cend) { t->joy_0 = t->joy_1 = 0; clook = clk + long(50 * MS); }
			if (clk == clook) { bool ok = cr == cred + 1; cbad += !ok; printf("%s coin %d, %ld ms, frame %ld: %d -> %d\n", ok ? "ok " : "BAD", cbit + 1, clen, fr, cred, cr); fflush(stdout); cnext = clk + 1 + rnd() % long(200 * MS); }
		}
		if (clk == hold) t->reset = 0;
		long T = clk * 3 / 8;
		unsigned a = B(a), s = B(sound__DOT__a);
		if (B(rst) && !prst) rsts++; prst = B(rst);
		if (B(mem_wr) && !pw && (a & 0xf000) == 0xe000) fprintf(lg, "%ld reg %04x %02x\n", T, a, B(dout));
		if (B(io_wr) && !pio) fprintf(lg, "%ld cmd %04x %02x\n", T, a & 255, B(dout));
		if (B(sound__DOT__io_wr) && !sio) fprintf(lg, "%ld %s %04x %02x\n", T, (s & 0xc0) == 0 ? "rsp" : (s & 0xc0) == 0x40 ? "ay1" : "ay2", s & 255, B(sound__DOT__dout));
		if (B(sound__DOT__mem_wr) && !sw && s == 0x6000) fprintf(lg, "%ld nmi %04x %02x\n", T, s, B(sound__DOT__dout));
		pw = B(mem_wr); pio = B(io_wr); sio = B(sound__DOT__io_wr); sw = B(sound__DOT__mem_wr);
		if (clk % 1024 == 0) { short x = (short)((int)t->audio / 2); fwrite(&x, 2, 1, au); }
		if (ce) {
			if (t->hsync && !phs) { hp = clk - lhs; lhs = clk; }
			if (t->vsync && !pvs) { vp = clk - lvs; lvs = clk; }
			phs = t->hsync; pvs = t->vsync;
			if (!o["early"]) { rgb = t->rgb; hbl = t->hblank; vbl = t->vblank; }
			if (!hbl && !vbl) { img.push_back(rgb); img.push_back(rgb >> 8); img.push_back(rgb >> 16); img.push_back(0); }
		}
		if (B(vbl_tick)) {
			if (o["pics"] && img.size() != 256 * 224 * 4) fprintf(stderr, "frame %ld: %zu pixels\n", fr, img.size() / 4);
			bool keep = o["pics"] && (o["pics"] == 1 || fr % o["pics"] == 0);
			if (fr + 1 < (long)ref.size()) { keep = crc(img) != ref[fr + 1]; if (keep) { other++; printf("other %ld\n", fr); fflush(stdout); } else same++; }
			if (keep && img != last) { fwrite(img.data(), 1, img.size(), rw); last = img; pics++; }
			img.clear();
			fprintf(ix, "%ld\n", pics - 1); fflush(ix); fflush(rw); fflush(rm); fprintf(lg, "%ld frame %04lx 00\n", T, fr);
			fwrite(&B(video__DOT__aram__DOT__mem)[0], 1, 1024, rm); fwrite(&B(video__DOT__vram__DOT__mem)[0], 1, 1024, rm);
			fwrite(&B(video__DOT__spr0_ram__DOT__mem)[0], 1, 64, rm); fwrite(&B(video__DOT__spr1_ram__DOT__mem)[0], 1, 96, rm);
			fr++;
			auto &wm = B(ram__DOT__mem); static int ships = -1;
			if (wm[0x029] != ships) { ships = wm[0x029]; fprintf(lg, "%ld ships %d ", T, ships); for (int i = 0; i < 6; i++) fputc('0' + (wm[0x720 + i] & 15), lg); fputc('\n', lg); }
			auto e = script.equal_range(fr); for (auto i = e.first; i != e.second; ++i) {
				if (i->second.first == "score") { long v = i->second.second; for (int k = 5; k >= 0; k--, v /= 10) wm[0x720 + k] = v % 10; int q = 0x393; while (wm[q]) q += 3; wm[q] = 1; wm[q + 1] = 1; wm[q + 2] = 0; wm[0x376]++; }
				else if (i->second.first == "lives") wm[0x029] = i->second.second;
				else o[i->second.first] = i->second.second;
			}
			{ int p = t->pause, j0 = t->joy_0, j1 = t->joy_1; bool h = clk < hold; apply(); if (h) t->reset = 1; if (o["pauses"]) t->pause = p; if (o["coins"] && fr >= o["from"]) { t->joy_0 = j0; t->joy_1 = j1; } }
		}
	}
	printf("line %.4f kHz, picture %.4f Hz, %ld lines, resets %ld\n", 49152.0 / hp, 49152000.0 / vp, vp / hp, rsts);
	if (!ref.empty()) printf("%ld pictures equal, %ld not\n", same, other);
	if (o["pauses"]) printf("%ld pauses, %ld of them taken, %ld paused pictures, %ld not whole or not still\n", pn, ptaken, pfr, pbad);
	if (o["coins"]) printf("%ld presses, %ld without exactly one credit\n", cn, cbad);
	fclose(au); fclose(lg); fclose(ix); fclose(rw); fclose(rm);
}
