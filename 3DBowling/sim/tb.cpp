// The core beside a recording of MAME (sim/mame_log.lua): every write with its time, memory and picture.
//   tb rom.bin <recording> <0|1> [script=<file>] [delay=n] [late=n] [beam=<prefix>]
//   0: MAME 0.276 as it is: SENSE, coin and dot counter come from the recording's times
//   1: MAME changed to the drawing (sim/mame_board.patch): everything comes from the core itself
// The inputs are given as MAME's n-th read of a port to the core's n-th read.
#include "Vbowl3d_board.h"
#include "Vbowl3d_board___024root.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <fstream>
#include <map>
#include <sstream>
#include <string>
#include <vector>
#define B(x) r->bowl3d_board__DOT__##x
typedef unsigned char u8; typedef long long ll;
struct Ev { ll t; int a, d; };
int main(int c, char **a) {
	if (c < 4) return 2; setvbuf(stdout, 0, _IOLBF, 0);
	std::map<std::string, std::string> o; for (int i = 4; i < c; i++) { std::string s = a[i]; size_t e = s.find('='); o[s.substr(0, e)] = s.substr(e + 1); }
	auto num = [&](const char *k, int d) { return o.count(k) ? (int)strtol(o[k].c_str(), 0, 0) : d; };
	std::vector<u8> rom(0x2000); FILE *f = fopen(a[1], "rb"); if (!f || fread(rom.data(), 1, 0x2000, f) != 0x2000) { puts("no rom"); return 2; } fclose(f);
	std::string p = a[2]; bool board = atoi(a[3]); const int LATE = num("late", 0), DELAY = num("delay", 1), SHIFT = num("shift", -5); // the core ends an instruction 5 dots later than MAME
	std::vector<Ev> w; std::vector<ll> fr; std::vector<u8> rd[4]; std::vector<int> idx;
	{ std::ifstream s(p + ".log"); ll t; char k; int ad, d; std::string l; while (std::getline(s, l)) if (sscanf(l.c_str(), "%lld %c %x %x", &t, &k, &ad, &d) == 4) { if (k == 'w') w.push_back({t, ad, d}); else if (k == 'r') rd[ad & 3].push_back(d); else fr.push_back(t); } }
	{ std::ifstream s(p + ".idx"); int i; while (s >> i) idx.push_back(i); }
	if (o.count("max") && fr.size() > (size_t)num("max", 0)) fr.resize(num("max", 0)); while (!w.empty() && w.back().t > fr.back()) w.pop_back();
	FILE *raw = fopen((p + ".raw").c_str(), "rb"), *ram = fopen((p + ".ram").c_str(), "rb"); if (!raw || !ram || fr.empty()) { puts("no recording"); return 2; }
	std::multimap<int, int> coins; if (o.count("script")) { std::ifstream s(o["script"]); std::string l; while (std::getline(s, l)) { std::istringstream q(l); int n; std::string k, v; if (q >> n >> k >> v && k == "coin") coins.insert({n + DELAY, (int)strtol(v.c_str(), 0, 0)}); } }
	auto *t = new Vbowl3d_board; auto *r = t->rootp;
	auto clk = [&] { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	t->reset = 1; t->as_mame = 1; t->x_on = !board; t->in0 = t->in1 = 0xff;
	for (int i = 0; i < 0x2000; i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; clk(); } t->rom_wr = 0; clk();
	while (!(B(v) == 240 && B(h) == 8 && B(sub) == 0)) clk();
	ll n = 0, wi = 0, bad = 0, worst = 0, rn[4] = {0}, change = 0, start = 0, good = -1; size_t fi = 0, ci = 0; int frames = 0, badram = 0, badpic = 0, pics = 0, sense = 0, prints = 0;
	bool lagok = false; int edge = 0; std::vector<u8> early(1280); std::vector<u8> img, lag(256 * 224), last(256 * 224), mpic(256 * 224), mram(1280); bool ovb = true; u8 obj[6] = {0};
	FILE *cw = 0, *px = 0; if (o.count("beam")) { cw = fopen((o["beam"] + ".cw").c_str(), "w"); px = fopen((o["beam"] + ".px").c_str(), "wb"); } ll p0 = 0, lo = 1LL << 60, hi = -lo; // for sim/beam.cpp: writes and pictures with their clock
	auto next = [&](int k) { return rn[k] < (ll)rd[k].size() ? rd[k][rn[k]] : 0xff; };
	t->in0 = next(0); t->in1 = next(1); t->dsw = next(3); t->x_dots = next(2);
	while (fi < fr.size()) {
		if (n >= fr[fi] * DOT) {
			for (int i = 0; i < 1280; i++) if (fread(&mram[i], 1, 1, ram) != 1) mram[i] = 0;
			int b = 0, ba = 0; for (int i = 0; i < 1280; i++) { u8 q = i < 256 ? B(ram__DOT__mem)[i] : B(vid__DOT__mem)[i - 256]; if (q != mram[i]) { b++; ba = i < 256 ? 0xe00 + i : 0x1b00 + i; } }
			// the core does each write 91 dots before the time MAME gives it, so a write of that moment counts with the memory of 91 dots ago
			if (b && early == mram) { edge++; b = 0; }
			if (b) { badram++; if (prints++ < 12) printf("picture %zu: %d bytes of memory differ, last %04x\n", fi, b, ba); }
			// MAME's script gets the picture before the newest one
			std::vector<u8> now = last; bool nowok = good > change; std::swap(now, lag); std::swap(nowok, lagok);
			if (nowok) {
				fseek(raw, (ll)idx[fi] * 256 * 224, SEEK_SET); if (fread(mpic.data(), 1, mpic.size(), raw) != mpic.size()) return 3; pics++;
				int d = 0; for (size_t i = 0; i < mpic.size(); i++) if (mpic[i] != (now[i] != 0)) d++; if (d) { badpic++; if (prints++ < 12) printf("picture %zu: %d dots differ\n", fi, d); if (o.count("dump") && badpic == 1) { FILE *g = fopen((p + ".bad.pgm").c_str(), "wb"); fprintf(g, "P5 512 224 255\n"); for (int y = 0; y < 224; y++) { for (int x = 0; x < 256; x++) fputc(mpic[y * 256 + x] * 255, g); for (int x = 0; x < 256; x++) fputc(now[y * 256 + x] * 80, g); } fclose(g); } }
			}
			frames++;
			fi++;
		}
		if (n == (fr[fi] - 91) * DOT) for (int i = 0; i < 1280; i++) early[i] = i < 256 ? B(ram__DOT__mem)[i] : B(vid__DOT__mem)[i - 256];
		if (ci < fr.size() && n >= (fr[ci] + SHIFT) * DOT) { auto q = coins.equal_range(ci); for (auto i = q.first; i != q.second; ++i) t->coin = i->second & 1; sense ^= 1; t->x_sense = sense; ci++; }
		if (n == LATE) t->reset = 0;
		t->clk = 0; t->eval();
		if (B(ce_cpu)) {
			int ad = B(ca) & 0x1fff;
			if (cw && B(wr) && (B(cs_vid) || B(cs_obj))) fprintf(cw, "%lld %04x %02x\n", n, ad, B(cdo));
			if (B(cs_io) && !B(wr)) { int k = ad & 3; if (rn[k] >= (ll)rd[k].size() && prints++ < 12) printf("%lld: more reads of 0c0%d than MAME\n", n / DOT, k);
				if (board && k == 2 && rn[2] < (ll)rd[2].size() && B(cdi) != rd[2][rn[2]] && prints++ < 12) printf("%lld: dot counter read %02x, MAME %02x\n", n / DOT, B(cdi), rd[2][rn[2]]); rn[k]++; }
			if (B(wr) && B(cs_vid) && B(vid__DOT__mem)[ad & 1023] != B(cdo)) change = n;
			if (B(wr) && B(cs_obj) && !(ad & 2) && (ad & 15) < 10) { int k = (ad >> 2 & 3) * 2 + (ad & 1); if (obj[k] != B(cdo)) { obj[k] = B(cdo); change = n; } }
			if (B(wr) && (B(cs_io) || B(cs_obj))) {
				if (wi >= (ll)w.size()) { if (frames < (int)fr.size() - 1 && prints++ < 12) printf("%lld: write too many %04x %02x\n", n / DOT, ad, B(cdo)); }
				else { ll d = n / DOT - w[wi].t; lo = std::min(lo, d); hi = std::max(hi, d); if (w[wi].a != ad || w[wi].d != B(cdo)) { bad++; if (prints++ < 12) printf("write %lld at %lld: %04x %02x, MAME at %lld %04x %02x\n", wi, n / DOT, ad, B(cdo), w[wi].t, w[wi].a, w[wi].d); } if (llabs(d) > llabs(worst)) { worst = d; if (o.count("times")) printf("write %lld: %lld dots from MAME (%lld)\n", wi, d, w[wi].t); } }
				wi++;
			}
		}
		bool ce = t->ce_pix; t->clk = 1; t->eval(); n++;
		t->in0 = next(0); t->in1 = next(1); t->dsw = next(3); t->x_dots = next(2);
		if (ce) {
			if (!t->hblank && !t->vblank) { if (img.empty()) { start = n; p0 = n - 1; } img.push_back(t->level); }
			if (t->vblank && !ovb) { if (px && img.size() == 256 * 224) { fwrite(&p0, 8, 1, px); fwrite(img.data(), 1, img.size(), px); } if (img.size() == 256 * 224 && start > change) { last = img; good = start; } img.clear(); }
			ovb = t->vblank;
		}
		if (bad > 50) { puts("given up"); break; }
	}
	printf("RESULT %s pictures %d writes %lld of %zu wrong %lld time difference %lld to %lld dots, memory wrong %d (%d judged 91 dots earlier), pictures compared %d wrong %d\n", (bad || badram || badpic || (ll)w.size() - wi > 3) ? "BAD" : "GOOD", frames, wi, w.size(), bad, lo, hi, badram, edge, pics, badpic);
	if (cw) { fclose(cw); fclose(px); }
	return 0;
}
