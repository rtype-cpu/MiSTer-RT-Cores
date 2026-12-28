// Runs the board and writes the same log as cap.lua.
// tb rom frames outdir [key=value]
//   mame=1     length of a picture and place of a coin as in MAME, inputs straight to the ports
//   script=f   lines "frame name value": in0 in1 (ports, active low) coin, or joy1 joy2 (pads), flip pause reset service
//   pix=n      every n-th picture    skip=n  no pictures before that one    nv=file battery RAM    late=n  coin n pictures later (MAME 1)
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
	std::map<std::string, ll> o{{"in0", 0xFF}, {"in1", 0xFF}, {"pix", 1}, {"late", 1}};
	std::multimap<long, std::pair<std::string, ll>> sc; std::string nv;
	for (int i = 4; i < argc; i++) {
		std::string s = argv[i]; size_t e = s.find('='); std::string k = s.substr(0, e), v = s.substr(e + 1);
		if (k == "script") { std::ifstream f(v); std::string l; if (!f) return 3; while (std::getline(f, l)) { std::istringstream q(l); long fr; std::string n, x; if (q >> fr >> n >> x) sc.insert({fr, {n, strtoll(x.c_str(), 0, 0)}}); } }
		else if (k == "nv") nv = v;
		else o[k] = strtoll(v.c_str(), 0, 0);
	}
	std::vector<u8> rom(0x4C200); FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) return 2; fclose(f);
	long frames = atol(argv[2]); std::string dir = argv[3];
	FILE *log = fopen((dir + "/log.txt").c_str(), "w"), *ram = popen(("gzip -1 > " + dir + "/ram.gz").c_str(), "w"), *pix = popen(("gzip -1 > " + dir + "/pix.gz").c_str(), "w"), *au = fopen((dir + "/audio.s16").c_str(), "wb");
	auto *t = new Vtop; auto *r = t->rootp; long coin_at = -1;
	auto apply = [&]() { t->as_mame = t->raw = o["mame"]; t->raw0 = o["in0"]; t->raw1 = o["in1"]; t->joy1 = o["joy1"]; t->joy2 = o["joy2"]; t->osd_flip = o["flip"]; t->pause = o["pause"]; t->reset = o["reset"]; t->service_on = o["service"]; t->h_adj = o["h"] & 15; t->v_adj = o["v"] & 15; };
	auto tick = [&]() { bool c = t->cpu_step, y = t->ay_step; t->clk = t->cpu_clk = t->ay_clk = 0; t->eval(); t->clk = 1; t->cpu_clk = c; t->ay_clk = y; t->eval(); };
	apply(); t->reset = 1;
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); } t->rom_wr = 0;
	if (nv.size()) { std::vector<u8> d(2048); f = fopen(nv.c_str(), "rb"); if (!f || fread(d.data(), 1, 2048, f) != 2048) return 4; fclose(f); for (int i = 0; i < 2048; i++) { t->nv_wr = 1; t->nv_addr = i; t->nv_din = d[i]; tick(); } t->nv_wr = 0; }
	for (int i = 0; i < 64; i++) tick();
	B(video__DOT__h) = 0; B(video__DOT__v) = 224;      // MAME starts here
	for (int i = 0; i < o["hold"]; i++) tick();
	apply();
	auto &wram = B(ram__DOT__mem), &fg = B(video__DOT__fg__DOT__mem), &bg = B(video__DOT__bg__DOT__mem);
	ll clk = 0, acc = 0; long fr = 0, every = o["pix"]; std::vector<u8> img, d; bool pvb = true, phb = 1, phs = 0, pvs = 0, want = false, pn = false, rn = false; int pv = 224;
	ll hs0 = 0, hsp = 0, hsw = 0, vs0 = 0, vsp = 0, vsw = 0; long moved = 0; u8 ctl = 0; ll hb0 = 0, vb0 = 0, hd = 0, vd = 0; long w = 0, wd = 0, lines = 0, lost = 0; std::set<std::string> geo;
	while (fr < frames) {
		tick(); clk++;
		if (B(mwr)) { unsigned a = B(a); u8 q = B(cpu_do); if (a >= 0xC000) { auto &m = a < 0xE000 ? fg : bg; if (m[a & 2047] != q) moved++; } if ((a & 0xF800) == 0x9000) { if ((ctl ^ q) & 7) moved++; ctl = q; } if (a >= 0x9000 && a < 0xC000) fprintf(log, "m %lld %04x %02x\n", clk / 4, a, (unsigned)B(cpu_do)); }
		bool n = !B(m1_n) && !B(mreq_n) && B(a) == 0x66; if (n && !pn) fprintf(log, "N %lld\n", clk / 4); pn = n;
		if (!B(m1_n) && !B(mreq_n)) { unsigned a = B(a); if ((a == 0x1458 || a == 0x1800 || a == 0x1CFE || a == 0x1F15) && !rn) { rn = true; fprintf(log, "R %lld %04x %02x\n", clk / 4, a, B(cpu__DOT__u0__DOT__r) & 0x7F); } } else rn = false;
		if ((acc += 48000) >= 12000000) { acc -= 12000000; short s = t->audio; fwrite(&s, 2, 1, au); }
		int v = B(video__DOT__v);
		if (v == 224 && pv != 224) {
			fprintf(log, "F %lld %ld %ld\n", clk / 4, fr, moved); moved = 0;
			d.clear(); for (auto *m : {&wram, &fg, &bg}) for (int i = 0; i < 2048; i++) d.push_back((*m)[i]);
			fwrite(d.data(), 1, d.size(), ram);
			want = every && fr % every == 0 && fr >= o["skip"]; fr++;
			auto q = sc.equal_range(fr); for (auto i = q.first; i != q.second; ++i) { o[i->second.first] = i->second.second; if (i->second.first == "coin" && i->second.second) coin_at = fr + o["late"]; } apply();
			t->nmi_frame = o["mame"] && fr == coin_at - 1;
		}
		pv = v;
		if (!t->ce_pix) continue;
		if (t->hblank && !phb) hb0 = clk; if (t->vblank && !pvb) vb0 = clk; if (t->hsync && !phs) { hd = clk - hb0; hsp = clk - hs0; hs0 = clk; } if (!t->hsync && phs) hsw = clk - hs0;
		if (t->vsync && !pvs) { vd = clk - vb0; vsp = clk - vs0; vs0 = clk; } if (!t->vsync && pvs) vsw = clk - vs0; phs = t->hsync; pvs = t->vsync;
		if (!t->hblank && !t->vblank) { unsigned c = t->rgb; auto l = [](unsigned x) { return x > 200 ? 3 : x > 120 ? 2 : x > 40 ? 1 : 0; }; img.push_back(l(c >> 16) << 4 | l(c >> 8 & 255) << 2 | l(c & 255)); w++; }
		if (t->hblank && !phb && w) { wd = w; w = 0; lines++; } phb = t->hblank;
		if (t->vblank && !pvb) {
			char g[300]; int k = snprintf(g, 300, "%.3f kHz %.3f Hz, hsync %.2f us, vsync %.1f lines, %ld x %ld", 12000.0 / hsp, 12e6 / vsp, hsw / 12.0, (double)vsw / hsp, wd, lines); if (o["where"]) snprintf(g + k, 300 - k, ", hsync %lld dots and vsync %.1f lines after the start of blanking", hd / 2, (double)vd / hsp); if (fr > 3) geo.insert(g); lines = 0;
			if (want) { if (img.size() != 288 * 224) lost++; img.resize(288 * 224); fwrite(img.data(), 1, img.size(), pix); } want = false; img.clear(); w = 0;
		}
		pvb = t->vblank;
	}
	fclose(log); pclose(ram); pclose(pix); fclose(au);
	f = fopen((dir + "/nvram").c_str(), "wb"); fwrite(d.data(), 1, 2048, f); fclose(f);
	for (auto &g : geo) printf("%s\n", g.c_str()); printf("%ld frames, %ld pictures of wrong size\n", fr, lost);
}
