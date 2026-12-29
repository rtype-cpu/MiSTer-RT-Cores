// Runs the board and writes the same log as cap.lua.
// tb rom frames outdir [key=value]
//   mame=1     times as in MAME, inputs straight to the ports    raw=1  only the inputs
//   script=f   lines "frame name value": in0 in1 (ports, active low) coin, or joy1 joy2 (pads), pause reset service dsw hadj vadj
//   rlog=f     log of MAME: the refresh register gets its values from there where the program starts its random numbers
//   ask=n     that question comes, whatever was drawn (counted from 0)
//   watch=n   two pictures from there on: P opcode fetches, W memory writes
//   pix=n      every n-th picture    skip=n  no pictures before that one
#include "Vtop.h"
#include "Vtop___024root.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <fstream>
#include <map>
#include <set>
#include <sstream>
#include <string>
#include <vector>
#define B(x) r->top__DOT__board__DOT__##x
typedef unsigned char u8; typedef long long ll;
int main(int argc, char **argv)
{
	std::map<std::string, ll> o{{"in0", 0xFF}, {"in1", 0xFF}, {"pix", 1}, {"dsw", 0x44}};
	std::multimap<long, std::pair<std::string, ll>> sc;
	std::vector<unsigned> rv; size_t ri = 0;
	for (int i = 4; i < argc; i++) {
		std::string s = argv[i]; size_t e = s.find('='); std::string k = s.substr(0, e), v = s.substr(e + 1);
		if (k == "script") { std::ifstream f(v); std::string l; if (!f) return 3; while (std::getline(f, l)) { std::istringstream q(l); long fr; std::string n, x; if (q >> fr >> n >> x) sc.insert({fr, {n, strtoll(x.c_str(), 0, 0)}}); } }
		else if (k == "rlog") { std::ifstream f(v); std::string l; while (std::getline(f, l)) { ll c; unsigned x; if (sscanf(l.c_str(), "R %lld %x", &c, &x) == 2) rv.push_back(x); } }
		else o[k] = strtoll(v.c_str(), 0, 0);
	}
	std::vector<u8> rom(0x28200); FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) return 2; fclose(f);
	long frames = atol(argv[2]); std::string dir = argv[3];
	FILE *log = fopen((dir + "/log.txt").c_str(), "w"), *ram = popen(("gzip -1 > " + dir + "/ram.gz").c_str(), "w"), *pix = popen(("gzip -1 > " + dir + "/pix.gz").c_str(), "w"), *au = fopen((dir + "/audio.s16").c_str(), "wb");
	auto *t = new Vtop; auto *r = t->rootp;
	auto apply = [&]() { t->as_mame = o["mame"]; t->raw = o["mame"] || o["raw"]; t->raw0 = o["in0"]; t->raw1 = o["in1"]; t->raw_coin = o["coin"]; t->joy1 = o["joy1"]; t->joy2 = o["joy2"]; t->dsw = o["dsw"]; t->h_adj = o["hadj"] & 15; t->v_adj = o["vadj"] & 15; t->pause = o["pause"]; t->reset = o["reset"]; t->service_on = o["service"]; };
	bool snd = o["sound"];             // sound=1: only when it is wanted, it takes much time
	auto tick = [&]() { bool c = t->cpu_step; t->clk = t->cpu_clk = t->snd_clk = 0; t->eval(); t->clk = 1; t->cpu_clk = c; t->snd_clk = snd; t->eval(); };
	apply(); t->reset = 1;
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); } t->rom_wr = 0;
	for (int i = 0; i < 64; i++) tick();
	B(video__DOT__h) = 0; B(video__DOT__v) = 224; B(video__DOT__mame) = o["mame"] ? 15000 : 0;      // MAME starts here
	for (int i = 0; i < o["hold"]; i++) tick();
	apply();
	auto &wram = B(ram__DOT__mem); auto &fg = B(video__DOT__fg__DOT__mem), &bg = B(video__DOT__bg__DOT__mem);
	ll clk = 0, acc = 0; long fr = 0, every = o["pix"]; std::vector<u8> img, d; bool pvb = true, phb = 1, phs = 0, pvs = 0, want = false, pn = false, rn = false; ll waits = 0, inpic = 0, writes = 0, high = 0, highr = 0; int pv = 224;
	ll mhp[2] = {1 << 30, 0}, mhw[2] = {1 << 30, 0}, mvp[2] = {1 << 30, 0}, mvw[2] = {1 << 30, 0}, nohs = 0, touch = 0;
	ll hs0 = 0, hsp = 0, hsw = 0, vs0 = 0, vsp = 0, vsw = 0; long moved = 0; u8 ctl = 0; long w = 0, wd = 0, lines = 0, lost = 0; std::set<std::string> geo;
	while (fr < frames) {
		tick(); clk++;
		if (B(mwr)) { unsigned a = B(a); u8 q = B(cpu_do); if (a >= 0x8000 && a < 0x9000) { auto &m = a < 0x8800 ? fg : bg; if (m[a & 2047] != q) moved++; if (fr > 60) { bool z = B(vc); inpic += z; writes++; } }
			if ((a & 0xF800) == 0x9000) { if ((ctl ^ q) & 7) moved++; ctl = q; } if (a >= 0x9000 && a < 0xB000) fprintf(log, "m %lld %04x %02x\n", clk / 4, a & 0xF800, q); if (a >= 0xC000 && a < 0xC003) fprintf(log, "m %lld %04x %02x\n", clk / 4, a, q); if (a >= 0x4400 && a < 0x8000 && fr > 60) { if (high++ < 200) fprintf(log, "H %lld %04x %02x\n", clk / 4, a, q); } }
		if (o.count("ask") && !B(m1_n) && !B(mreq_n) && B(a) == 0x1F43) { wram[0x6F] = o["ask"] & 255; wram[0x70] = o["ask"] >> 8; }
		if (o["watch"] && fr >= o["watch"] && fr < o["watch"] + 2) { static unsigned pc = 0; static bool pm = 1; bool mm = B(m1_n) || B(mreq_n); if (!mm && pm) { pc = B(a); fprintf(log, "P %lld %04x\n", clk / 4, pc); } pm = mm; if (B(mwr)) fprintf(log, "W %lld %04x %02x %04x\n", clk / 4, (unsigned)B(a), (unsigned)B(cpu_do), pc); }
		if (!B(rd_n) && !B(mreq_n) && B(a) >= 0x4400 && B(a) < 0x8000) highr++;
		if (!B(wait_n)) waits++;
		bool n = !B(m1_n) && !B(mreq_n) && B(a) == 0x66; if (n && !pn) fprintf(log, "N %lld\n", clk / 4); pn = n;
		n = strstr(argv[1], "trvmstr.") == nullptr && !B(m1_n) && !B(mreq_n) && B(a) == 0x1E3;
		if (n && !rn) { auto &q = B(cpu__DOT__u0__DOT__r); fprintf(log, "R %lld %02x\n", clk / 4, q & 0x7F); if (ri < rv.size()) q = (q & 0x80) | ((rv[ri++] + o["roff"]) & 0x7F); } rn = n;
		if ((acc += 48000) >= 12000000) { acc -= 12000000; short s = t->audio; if (snd) fwrite(&s, 2, 1, au); }
		int v = B(video__DOT__v);
		if (v == 224 && pv != 224) {
			fprintf(log, "F %lld %ld %ld\n", clk / 4, fr, moved); moved = 0;
			d.clear(); for (int i = 0; i < 1024; i++) d.push_back(wram[i]); for (auto *m : {&fg, &bg}) for (int i = 0; i < 2048; i++) d.push_back((*m)[i]);
			fwrite(d.data(), 1, d.size(), ram);
			want = every && fr % every == 0 && fr >= o["skip"]; fr++;
			auto q = sc.equal_range(fr - (o["mame"] != 0));      // MAME takes them over a picture later
			 for (auto i = q.first; i != q.second; ++i) { o[i->second.first] = i->second.second; } apply();
			}
		pv = v;
		if (!t->ce_pix) continue;
		if (t->hsync && !phs) { hsp = clk - hs0; hs0 = clk; } if (!t->hsync && phs) hsw = clk - hs0;
		if (t->vsync && !pvs) { vsp = clk - vs0; vs0 = clk; } if (!t->vsync && pvs) vsw = clk - vs0; if ((t->hsync && !t->hblank) || (t->vsync && !t->vblank)) touch++;
		if (fr > 3) { auto mm = [](ll *m, ll x) { if (x && x < m[0]) m[0] = x; if (x > m[1]) m[1] = x; }; mm(mhp, hsp); mm(mhw, hsw); mm(mvp, vsp); mm(mvw, vsw); if (clk - hs0 > mhp[1] + 200) nohs++; }
		phs = t->hsync; pvs = t->vsync;
		if (!t->hblank && !t->vblank) { unsigned c = t->rgb; auto l = [](unsigned x) { return x > 200 ? 3 : x > 120 ? 2 : x > 40 ? 1 : 0; }; img.push_back(l(c >> 16) << 4 | l(c >> 8 & 255) << 2 | l(c & 255)); w++; }
		if (t->hblank && !phb && w) { wd = w; w = 0; lines++; } phb = t->hblank;
		if (t->vblank && !pvb) {
			char g[200]; snprintf(g, 200, "%.3f kHz %.3f Hz, hsync %.2f us, vsync %.1f lines, %ld x %ld", 12000.0 / hsp, 12e6 / vsp, hsw / 12.0, (double)vsw / hsp, wd, lines); if (fr > 3) geo.insert(g); lines = 0;
			if (want) { if (img.size() != 288 * 224) lost++; img.resize(288 * 224); fwrite(img.data(), 1, img.size(), pix); } want = false; img.clear(); w = 0;
		}
		pvb = t->vblank;
	}
	fclose(log); pclose(ram); pclose(pix); fclose(au);
	printf("shortest and longest: line %.2f %.2f us, hsync %.2f %.2f us, picture %.3f %.3f ms, vsync %.1f %.1f us, %lld dots without a sync in time, %lld dots of sync inside the picture\n", mhp[0] / 12.0, mhp[1] / 12.0, mhw[0] / 12.0, mhw[1] / 12.0, mvp[0] / 12e3, mvp[1] / 12e3, mvw[0] / 12.0, mvw[1] / 12.0, nohs, touch);
	for (auto &g : geo) printf("%s\n", g.c_str()); printf("%ld frames, %ld pictures of wrong size; %.2f %% of the time waiting for character RAM, %lld of %lld writes to it while the picture is drawn, %lld writes %lld reads 4400-7FFF\n", fr, lost, 100.0 * waits / clk, inpic, writes, high, highr);
}
