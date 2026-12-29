// Runs the board and records frames, sound and register writes.
//   tb rom frames prefix [key=value ...]
//   keys: p1 p2 dsw flip hadj vadj every first script load freeze
// prefix.pix  raw 288x224 dots, 4 bytes each, turned to MAME's layout
// prefix.ram  the video RAM at the start of each saved frame's blank
// prefix.log  "frame address value" for writes to 6004-6006
// prefix.s16  sound, 48 kHz
// script lines: frame name value
#include "Vthehand_board.h"
#include "Vthehand_board___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <map>
#include <string>
#include <vector>
#include <fstream>
#include <sstream>
int main(int argc, char **argv)
{
	if (argc < 4) return 2;
	std::map<std::string, long> o = {{"p1",0xff},{"p2",0xff},{"dsw",0xad},{"flip",0},{"hadj",0},{"vadj",0},{"shorter",0},{"every",1},{"first",0},{"pause",0},{"frames",atol(argv[2])}};
	std::multimap<long, std::pair<std::string,long>> script;
	std::string dump;
	for (int i = 4; i < argc; i++) {
		std::string a = argv[i]; size_t e = a.find('='); std::string k = a.substr(0, e), v = a.substr(e + 1);
		if (k == "script") { std::ifstream f(v); std::string l; while (std::getline(f, l)) { std::istringstream s(l); long fr; std::string n, x; if (s >> fr >> n >> x) script.insert({fr,{n,strtol(x.c_str(),0,0)}}); } }
		else if (k == "ramset") dump = v;
		else o[k] = strtol(v.c_str(), 0, 0);
	}
	std::vector<unsigned char> rom(0xC000);
	FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) { puts("bad rom"); return 2; } fclose(f);
	std::string pre = argv[3];
	auto *t = new Vthehand_board; auto *r = t->rootp;
	auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	auto apply = [&]() { t->p1 = o["p1"]; t->p2 = o["p2"]; t->dsw = o["dsw"]; t->osd_flip = o["flip"]; t->h_adj = o["hadj"] & 15; t->v_adj = o["vadj"] & 15; t->pause = o["pause"]; t->shorter = o["shorter"]; };
	for (auto q = script.equal_range(0); q.first != q.second; ++q.first) o[q.first->second.first] = q.first->second.second;
	t->reset = 1; apply();
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); }
	t->rom_wr = 0; for (int i = 0; i < 100; i++) tick();
	t->reset = 0;
	FILE *pf = fopen((pre + ".pix").c_str(), "wb"), *rf = fopen((pre + ".ram").c_str(), "wb"), *lf = fopen((pre + ".log").c_str(), "w"), *af = fopen((pre + ".s16").c_str(), "wb");
	// Test pictures: each block of the file is header(8) + C000-D3FF + 5000-57FF as cap.lua writes it.
	FILE *df = dump.empty() ? 0 : fopen(dump.c_str(), "rb");
	std::vector<unsigned char> blk(8 + 0x1400 + 0x800);
	std::vector<unsigned> img(288 * 224);
	long fr = 0, clk = 0, hs = 0, vs = 0, hp = 0, vp = 0; int x = 0, y = 0; bool phb = true, pvb = true, phs = false, pvs = false; unsigned char reg[3] = {0,0,0};
	const long comp = o["comp"];
	auto poke = [&]() {
		for (int i = 0; i < 0x800; i++) { r->thehand_board__DOT__code__DOT__mem[i] = blk[8 + i]; r->thehand_board__DOT__cola__DOT__mem[i] = blk[0x808 + i]; }
		for (int i = 0; i < 0x400; i++) r->thehand_board__DOT__stat__DOT__mem[i] = blk[0x1008 + i];
		// Two things the board does unlike MAME (see video.sv): the first sprite is on top, not the last, and
		// sprites 1 and 2 come one line later. "comp" takes both out, so that the pictures must be equal.
		if (comp) {
			auto &m = r->thehand_board__DOT__stat__DOT__mem;
			for (int i = 1; i < 7; i++) for (int k = 0; k < 2; k++) { m[0x3e0 + 2*i + k] = blk[0x1008 + 0x3e0 + 2*(7-i) + k]; m[0x3f0 + 2*i + k] = blk[0x1008 + 0x3f0 + 2*(7-i) + k]; }
			for (int i = 2; i < 6; i += 2) m[0x3e0 + i] += (blk[4] & 2) ? -1 : 1;
		}
	};
	auto regs = [&]() {
		r->thehand_board__DOT__scroll = blk[6] | (blk[4] & 1) << 8; r->thehand_board__DOT__flip = blk[4] >> 1 & 1;
	};
	bool have = false, go = true, q_hb = true, q_vb = true, q_hs = false, q_vs = false; unsigned q_rgb = 0; const bool post = o["post"];
	const long trace = o["trace"], frames = o["frames"], nopix = o["nopix"], pe = o.count("pixevery") ? o["pixevery"] : 1;
	// rpause=seed: pauses at random moments for a random time. Held frames are not counted or saved.
	unsigned long rs = o["rpause"]; const bool rp = rs; long nextp = 0, acnt = 0, npause = 0, nheld = 0; bool washeld = false; std::vector<unsigned> keep;
	auto rnd = [&]() { rs = rs * 6364136223846793005UL + 1442695040888963407UL; return (long)(rs >> 33); };
	bool pev = true, want = false; const bool hash = o["hash"]; FILE *hf = hash ? fopen((pre + ".hsh").c_str(), "w") : 0;
	if (rp) nextp = 811008 * 5 + rnd() % 811008;
	while (go && fr < frames) {
		// MiSTer's video chain reads the outputs at the clock edge that ends ce_pix, so before they change.
		// post=1 reads them after it.
		auto see = [&]() { q_hb = t->hblank; q_vb = t->vblank; q_hs = t->hsync; q_vs = t->vsync; q_rgb = t->rgb; };
		bool ce = t->ce_pix; if (!post) see(); tick(); clk++; if (post) see();
		const bool held = r->thehand_board__DOT__held; if (!held) acnt++;
		if (rp && clk == nextp) {
			o["pause"] = !o["pause"]; apply(); npause += o["pause"];
			// a third of them shorter than a frame, the others up to 40 frames; 0 to 1 s between
			nextp = clk + 1 + (o["pause"] && npause == 50 ? 480000000L : o["pause"] ? (rnd() % 3 ? rnd() % (811008L * 40) : rnd() % 811008) : rnd() % 48000000);
		}
		if (df) { r->thehand_board__DOT__wdog = 15; regs(); if (have) poke(); have = false; }
		if (!held && acnt % 1000 == 0) { short s = t->audio; fwrite(&s, 2, 1, af); }
		if (t->dbg_we && (t->dbg_a & 0xF007) >= 0x6004 && (t->dbg_a & 0xF007) <= 0x6006) { int k = (t->dbg_a & 7) - 4; if (k != 2 && (k == 1 || reg[k] != t->dbg_do)) fprintf(lf, "%ld %x %d\n", fr, t->dbg_a, t->dbg_do); reg[k] = t->dbg_do; }
		if (trace && t->dbg_we && t->dbg_a >= 0xD3E0 && t->dbg_a < 0xD400 && fr >= trace) printf("%ld line %.1f %04x %02x\n", fr, (clk - vs) / (double)hp, t->dbg_a, t->dbg_do);
		// The game's own picture end: save the memory, then the next inputs. The picture is written
		// when its last line is out, which is one line later with a shorter picture.
		const bool ev = r->thehand_board__DOT__vb_old;
		if (ev && !pev && !df && !held) {
			if (fr >= o["first"] && (fr - o["first"]) % o["every"] == 0) {
				unsigned char h[8] = {(unsigned char)fr, (unsigned char)(fr >> 8), (unsigned char)(fr >> 16), 0, reg[0], reg[1], reg[2], 0};
				if (!hash) { fwrite(h, 1, 8, rf);
				for (int i = 0; i < 0x800; i++) fputc(r->thehand_board__DOT__code__DOT__mem[i], rf);
				for (int i = 0; i < 0x800; i++) fputc(r->thehand_board__DOT__cola__DOT__mem[i], rf);
				for (int i = 0; i < 0x400; i++) fputc(r->thehand_board__DOT__stat__DOT__mem[i], rf);
				for (int i = 0; i < 0x800; i++) fputc(r->thehand_board__DOT__wram__DOT__mem[i], rf); }
				want = !nopix && fr % pe == 0;
			}
			fr++; auto q = script.equal_range(fr); for (auto i = q.first; i != q.second; ++i) o[i->second.first] = i->second.second; apply();
		}
		pev = ev;
		if (!ce) continue;
		if (q_hs && !phs) { hp = clk - hs; hs = clk; } if (q_vs && !pvs) { vp = clk - vs; vs = clk; }
		if (!q_hb && !q_vb) { if (x >= 288) printf("long line, frame %ld\n", fr); else if (y < 224) img[(223 - y) * 288 + 287 - x] = q_rgb; x++; }
		if (q_hb && !phb) { if (!q_vb) { y++; if (x != 288 && fr > 2) printf("frame %ld line %d has %d dots\n", fr, y, x); } x = 0; }
		if (q_vb && !pvb) {
			if (y != 224 && fr > 2) printf("frame %ld has %d lines\n", fr, y);
			if (df) {
				if (fr >= 1) fwrite(img.data(), 4, img.size(), pf);
				if (fread(blk.data(), 1, blk.size(), df) != blk.size()) go = false; else have = true;
				fr++;
			}
			// The picture before a pause is the one that counts; those during it show the memory as it stands.
			else if (held) { if (!washeld) keep = img; washeld = true; nheld++; }
			else {
				if (washeld) img = keep; washeld = false;
				if (want) {
					if (hash) { unsigned long z = 14695981039346656037UL; for (unsigned p : img) z = (z ^ p) * 1099511628211UL; fprintf(hf, "%ld %016lx\n", fr, z); }
					else fwrite(img.data(), 4, img.size(), pf);
				}
				want = false;
			}
			y = 0;
		}
		phb = q_hb; pvb = q_vb; phs = q_hs; pvs = q_vs;
	}
	if (rp) printf("%ld pauses, %ld frames held\n", npause, nheld);
	printf("line %.4f kHz, picture %.4f Hz, %ld frames\n", 48000.0 / hp, 48e6 / vp, fr);
}
