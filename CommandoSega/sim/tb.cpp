// Runs the board and writes pictures, sound (s16le, 48 kHz) and register writes
// in the same form as mame_frames.lua.
//   tb rom.bin frames out_prefix [key=value ...]
//   keys: as (1: as MAME), p1 p2 d1 d2, joy joy1 usejoy (MiSTer controls), turn hadj vadj pause reset,
//         lead, sync=1 (every sync pulse checked), nopic=1, nomodel=1, script=<file>
//         pauses=<n> seed=<n> (random pauses), coins=<n> (random coin presses of 0.02, 0.1, 0.5 and 2 s, real time)
// script lines: "frame name value"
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
#include <random>
#include <sstream>
#include "model.h"
#define B(x) r->top__DOT__board__DOT__##x
int main(int argc, char **argv)
{
	if (argc < 4) return 2;
	const long LINE = 384 * DOT, FRAME = 264 * LINE;
	std::map<std::string, long> o = {{"p1",255},{"p2",255},{"d1",255},{"d2",0x7f},{"lead",8}};
	std::multimap<long, std::pair<std::string,long>> script;
	for (int i = 4; i < argc; i++) {
		std::string a = argv[i]; size_t e = a.find('='); std::string k = a.substr(0, e), v = a.substr(e + 1);
		if (k == "script") {
			std::ifstream f(v); if (!f) { fprintf(stderr, "script\n"); return 2; } std::string line;
			while (std::getline(f, line)) { std::istringstream s(line); long fr; std::string n, val;
				if (s >> fr >> n >> val) script.insert({fr, {n, strtol(val.c_str(), 0, 0)}}); }
		} else o[k] = strtol(v.c_str(), 0, 0);
	}
	std::vector<unsigned char> rom(0x8220, 0);
	FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) { fprintf(stderr, "rom\n"); return 2; } fclose(f);
	long frames = atol(argv[2]); std::string p = argv[3];
	auto *t = new Vtop; auto *r = t->rootp;
	auto apply = [&]() { t->p1 = o["p1"]; t->p2 = o["p2"]; t->d1 = o["d1"]; t->d2 = o["d2"]; t->as_mame = o["as"]; t->turn = o["turn"];
		t->joy = o["joy"]; t->joy1 = o["joy1"]; t->use_joy = o["usejoy"]; t->h_adj = o["hadj"] & 15; t->v_adj = o["vadj"] & 15; t->pause = o["pause"]; t->reset = o["reset"]; };
	auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	const long sw1 = o["d1"];                    // the script moves only the controls on DSW1
	apply(); t->reset = 1;
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); }
	t->rom_wr = 0;
	do tick(); while (!B(vbl_start));            // MAME starts at the vertical blanking
	for (long i = 0; i < FRAME - o["lead"]; i++) tick();
	t->reset = 0;
	for (long i = 0; i < o["lead"]; i++) tick();
	FILE *au = fopen((p + ".s16").c_str(), "wb"), *lg = fopen((p + ".log").c_str(), "w"), *ix = fopen((p + ".idx").c_str(), "w"),
		*rw = fopen((p + ".raw").c_str(), "wb"), *rm = fopen((p + ".ram").c_str(), "wb");
	unsigned rgb[256]; for (int i = 0; i < 256; i++) rgb[i] = i;
	std::vector<unsigned char> img, last; long fr = 0, clk = 0, pics = 0, bites = 0, hot = 0; double acc = 0;
	long lhs = -1, lvs = -1, badh = 0, badv = 0, hw = 0, vw = 0, inpic = 0, hp = 0, vp = 0; bool phs = 0, pvs = 0; std::map<long,long> hps, vps, hws, vws;
	// every line against the model, with the memory as it is when the board reads it (old and new value when it changes just then)
	Model M(rom.data()); const unsigned char *pal = &rom[0x8200], *vc = (const unsigned char *)&B(coderam__DOT__mem)[0], *va = (const unsigned char *)&B(attrram__DOT__mem)[0], *vs_ = (const unsigned char *)&B(shape)[0];
	Obj ob[2][8]; Bul bu[2][16]; unsigned char tl[2][256], ol[2][256], bl[2][256]; std::vector<unsigned char> ln; long lines = 0, badlines = 0, badpix = 0; std::string firstbad; bool oflip = 0;
	uint32_t hash = 0; long nwr = 0;
	auto model = [&]() {
		int h = B(h), y = B(v) & 255, w = (h & 7) ? 1 : 0; bool flip = B(latch) >> 3 & 1;
		if (h < 256 && (h & 7) == 0 || h < 256 && (h & 7) == 7) { int c = h >> 3, q = Model::tile_addr(c, y, flip); M.tile(vc[q], va[q], c, y, flip, tl[w] + 8 * c); }
		if (h >= 256 && ((h & 15) == 0 || (h & 15) == 15)) { int k = (h - 256) >> 4, n = Model::slot(k, flip); w = h & 1; oflip = flip;
			ob[w][k] = {vc[2 * n], vc[2 * n + 1], va[2 * n], va[2 * n + 1]};
			for (int j = 0; j < 2; j++) { int q = 2 * n + j; bu[w][2 * k + j] = {vc[32 + q], va[32 + q], vs_[q & 15]}; } }
		if (h == 383) for (int i = 0; i < 2; i++) M.objects(ob[i], bu[i], y, oflip, !o["as"], ol[i], bl[i]);
	};
	auto check = [&](int y) {
		if (ln.size() != 256) return; int bad = 0, fx = -1; lines++;
		for (int x = 0; x < 256; x++) { bool ok = false; for (int i = 0; i < 2; i++) for (int j = 0; j < 2; j++) ok |= pal[Model::mix(tl[i][x], ol[j][x], bl[j][x])] == ln[x]; if (!ok) { if (!bad) fx = x; bad++; } }
		if (bad) { badlines++; badpix += bad; if (badlines <= 6) { char b[99]; snprintf(b, 99, " (frame %ld line %d x %d: %d)", fr, y, fx, bad); firstbad += b; } }
	};
	// random pauses and coin presses, both at any clock
	std::mt19937 rnd(o["seed"] * 7919 + 1); auto R = [&](double a, double b) { return a + (b - a) * (rnd() / 4294967296.0); };
	std::vector<std::pair<long,int>> pev, cev; size_t ip = 0, ic = 0; long gfr = 0, vis = 0, prediff = 0; std::vector<unsigned char> pre; bool ppb = 1;
	if (o["pauses"]) { double q = 20.0 * FRAME, gap = double(frames - 30) * FRAME / o["pauses"]; for (long i = 0; i < o["pauses"]; i++) { q += R(0.3, 1.7) * gap; double d = (i % 5 == 0 ? R(0.01, 1.2) : R(1, 30)) * FRAME; pev.push_back({long(q), 1}); q += d; pev.push_back({long(q), 0}); } }
	if (o["coins"]) { double q = 25.0 * FRAME, sec = 6144000.0 * DOT; const double du[4] = {0.02, 0.1, 0.5, 2}; for (long i = 0; i < o["coins"]; i++) { int s = 256 << (i / 4 & 1); q += R(0.12, 0.4) * sec; cev.push_back({long(q), s}); q += du[i & 3] * sec; cev.push_back({long(q), 0}); } }
	long press = 0;
	while (gfr < frames) {
		if (ip < pev.size() && clk >= pev[ip].first) { t->pause = pev[ip++].second; vis++; }
		if (ic < cev.size() && clk >= cev[ic].first) { t->joy = cev[ic++].second; if (t->joy) press++; }
#ifdef OLD
		bool held = t->pause;
#else
		bool held = B(hold);
#endif
		bool ce = t->ce_pix, vs = B(vbl_start);
		if (ce && DOT > 2 && !o["turn"] && !o["nomodel"]) model();   // at the last clock of the dot, the memory may change at any clock of it
		if (ce && !t->hblank && !t->vblank) pre.push_back(t->prom_q);
		tick(); clk++;
		long T = clk * 3 / DOT;
		unsigned a = B(a), sa = B(sa);
		if (B(wr) && (a & 0xe000) == 0xa000) {
			if (!(a & 0x180)) fprintf(lg, "%ld attr %04x %02x\n", T, a, B(dout));
			else fprintf(lg, "%ld %s %04x %02x\n", T, (a & 0x100) ? "reg" : "attr", a, B(dout));
		}
		if (B(wr) && a >= 0x8000 && a < 0xa100 && (a < 0x9f80 || a > 0x9fff)) { hash = (hash + ((((a & 0xffffull) << 8 | B(dout)) * 2654435761ull) >> 8 & 0xffffff)) & 0xffffff; nwr++; }
		if (B(wr) && a == 0xa181 && !(B(dout) & 1)) fprintf(lg, "%ld hash %06x %ld\n", T, hash, nwr);
		if (B(swr) && sa >= 0x3000 && sa < 0x8000) fprintf(lg, "%ld snd %04x %02x\n", T, sa, B(sdo));
		if (B(dog) == 15) bites++;
		acc += 48000; if (acc >= 6144000 * DOT) { acc -= 6144000 * DOT; short x = (short)t->audio; if (x == 32767) hot++; fwrite(&x, 2, 1, au); }
		if (ce) {
			bool hs = t->hsync, vsn = t->vsync;
			if (hs && !phs) { if (lhs >= 0) hps[clk - lhs]++; lhs = clk; }
			if (!hs && phs) hws[clk - lhs]++;
			if (vsn && !pvs) { if (lvs >= 0) vps[clk - lvs]++; lvs = clk; }
			if (!vsn && pvs) vws[clk - lvs]++;
			if ((hs && !t->hblank) || (vsn && !t->vblank)) inpic++;
			phs = hs; pvs = vsn;
			if (!t->hblank && !t->vblank) { img.push_back(t->prom_q); ln.push_back(t->prom_q); }
			if (!o["turn"] && !o["nomodel"]) { if (DOT == 2) model(); if (B(h) == 270) { check(B(v) & 255); ln.clear(); } }
		}
		if (vs) {
			if (fr && img.size() != 256 * 224) fprintf(stderr, "frame %ld: %zu pixels\n", fr, img.size());
			if (fr && pre != img) prediff++; pre.clear();
			img.resize(256 * 224);
			if (img != last) { if (!o["nopic"]) fwrite(img.data(), 1, img.size(), rw); last = img; pics++; }
			img.clear();
			fprintf(ix, "%ld\n", pics - 1); fprintf(lg, "%ld frame %04lx 00\n", T, fr);
			fwrite(&B(coderam__DOT__mem)[0], 1, 2048, rm); fwrite(&B(attrram__DOT__mem)[0], 1, 2048, rm); fwrite(&B(ram__DOT__mem)[0], 1, 2048, rm);
			fwrite(&B(shape)[0], 1, 16, rm); unsigned char l[16] = {0}; for (int i = 0; i < 8; i++) l[i] = B(latch) >> i & 1; fwrite(l, 1, 16, rm);
			fr++; if (held) continue; gfr++;
			auto e = script.equal_range(gfr - 1); /* frame 0 is logged at the start here, in MAME one picture later */ for (auto i = e.first; i != e.second; ++i) o[i->second.first] = i->second.first == "d1" ? (i->second.second & 0xc0) | (sw1 & 0x3f) : i->second.second;
			long pz = t->pause, jy = t->joy; apply(); if (o["pauses"]) t->pause = pz; if (o["coins"]) t->joy = jy;
		}
	}
	printf("pictures read before the dot clock and after it: %ld of %ld differ; pauses %ld; coins pressed %ld, credits %02x\n", prediff, fr - 1, vis / 2, press, (unsigned)B(ram__DOT__mem)[0x3f6]);
	auto show = [&](const char *n, std::map<long,long> &m, double u) { printf("%s", n); for (auto &k : m) printf(" %.4g x%ld", k.first / u, k.second); printf("; "); };
	show("line (dots)", hps, DOT); show("picture (lines)", vps, LINE); show("hsync", hws, DOT); show("vsync", vws, LINE);
	printf("%ld sync dots in the picture; %.4f kHz %.4f Hz; watchdog %ld; samples at the limit %ld\n", inpic, 6144.0 * DOT / (hps.empty() ? 1 : hps.begin()->first), 6144000.0 * DOT / (vps.empty() ? 1 : vps.begin()->first), bites, hot);
	if (!o["turn"]) printf("lines equal to the model at that moment (%s): %ld of %ld, wrong dots %ld%s\n", o["as"] ? "MAME's rules" : "board's rules", lines - badlines, lines, badpix, firstbad.c_str());
	fclose(au); fclose(lg); fclose(ix); fclose(rw); fclose(rm);
}
