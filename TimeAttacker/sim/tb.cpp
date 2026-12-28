// tb rom.bin frames out_prefix [key=value]   the keys of cap.lua's script, and
//   mame=1 (interrupts and ports as MAME) t0=<clocks to the first picture end> flip black pause cocktail pic=n script=<file>
#include "Vboard.h"
#include "Vboard___024root.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <map>
#include <string>
#include <vector>
#include <fstream>
#include <sstream>
#include <algorithm>
#ifndef DIV
#define DIV 8
#endif
#define R(x) r->board__DOT__##x
int main(int argc, char **argv)
{
	std::map<std::string, long> S = {{"dsw1",0xDF},{"dsw2",0xFD},{"in",0x0E},{"pad",0x80},{"pad2",0x80},{"auto",0},{"mame",0},{"t0",533339},{"lead",24},{"irq0",0},{"flip",0},{"black",0},{"pause",0},{"pic",0},{"pauses",0},{"seed",1},{"hadj",0},{"vadj",0}};
	std::multimap<long, std::pair<std::string,long>> script;
	for (int i = 4; i < argc; i++) {
		std::string a = argv[i]; size_t e = a.find('='); std::string k = a.substr(0, e), v = a.substr(e + 1);
		if (k == "script") { std::ifstream f(v); if (!f) { perror(v.c_str()); return 2; } std::string l; while (std::getline(f, l)) { std::istringstream s(l); long n; std::string kk, vv; if (s >> n >> kk >> vv) script.insert({n, {kk, strtol(vv.c_str(), 0, 0)}}); } }
		else S[k] = strtol(v.c_str(), 0, 0);
	}
	std::vector<unsigned char> rom(8192); FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, 8192, f) != 8192) { puts("rom?"); return 2; } fclose(f);
	long frames = atol(argv[2]); std::string pre = argv[3];
	auto *t = new Vboard; auto *r = t->rootp;
	auto apply = [&] { t->dsw1 = S["dsw1"]; t->dsw2 = S["dsw2"]; t->in_c000 = S["in"] >> 4; t->medal = S["in"] >> 3 & 1; t->bat1 = S["pad"]; t->bat2 = S["mame"] ? S["pad"] : S["pad2"];
		t->mame = S["mame"]; t->osd_flip = S["flip"]; t->black_bg = S["black"]; t->pause = S["pause"]; t->h_adj = S["hadj"] & 15; t->v_adj = S["vadj"] & 15; };
	auto tick = [&] { bool e = t->ce_pix && !R(halt); t->clk = 0; t->clk_cpu = 0; t->eval(); t->clk = 1; t->clk_cpu = e; t->eval(); };
	auto run = [&](long n) { auto q = script.equal_range(n); for (auto i = q.first; i != q.second; ++i) S[i->second.first] = i->second.second; apply(); };
	run(0); t->reset = 1; t->mame_irq = 0;
	for (int i = 0; i < 8192; i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); }
	t->rom_wr = 0; for (int i = 0; i < 64; i++) tick();
	t->reset = 0;
	FILE *ram = fopen((pre + ".ram").c_str(), "wb"), *pix = fopen((pre + ".pix").c_str(), "wb"), *au = fopen((pre + ".s16").c_str(), "wb"), *lg = fopen((pre + ".log").c_str(), "w");
	long n = 0, clk = 0, irq = 0; double next = S["t0"] * DIV / 8.0, nirq = next - S["lead"] * DIV / 8.0;   // the T80 looks at its interrupt input some clocks before the end of an instruction
	 bool mm = S["mame"];
	int pc0 = 0, pvb = 1, phs = 0, pvs = 0; std::vector<unsigned char> img; long lh = 0, lv = 0, hp = 0, vp = 0, maxirq = 0, irqs = 0, resets = 0, lat = 0, maxlat = 0;
	bool pack = false, inirq = false; long tirq = 0;
	// pauses=<count>: that many, at random moments and of random length, spread over the run. They must change nothing
	std::vector<long> pz; size_t np = 0; double acc = 0; long hclk = 0, loud = 0, wrong = 0; std::vector<unsigned char> last, first; long stale = 0;
	if (S["pauses"]) { srand(S["seed"]); const long F = 65536 * DIV; long at = 0; for (int i = 0; i < S["pauses"]; i++) { long gap = F * frames / S["pauses"]; at += gap / 4 + rand() % (gap); long len = 1000 + rand() % (4 * F); pz.push_back(at); pz.push_back(at + len); at += len; } }
	while (n < frames) {
		bool ce = t->ce_pix, fr = mm ? clk >= next : t->frame && !R(halt);
		if (mm) { bool q = clk >= nirq; if (q) nirq += 4e6 * DIV / 60; t->mame_irq = q || (clk == 0 && S["irq0"]); }
		if (fr) {
			n++; next += 4e6 * DIV / 60;
			fwrite(&R(ram__DOT__mem)[0], 1, 1024, ram); fwrite(&R(code_ram__DOT__mem)[0], 1, 1024, ram); fwrite(&R(attr_ram__DOT__mem)[0], 1, 1024, ram);
			unsigned char g[5] = {R(c000), R(c001), R(bat_reg), R(ball_x), R(ball_y)}; fwrite(g, 1, 5, ram);
			run(n);
			if (S["auto"]) { int p = std::clamp((int)R(ram__DOT__mem)[0x39] - 5 + (int)(n / 64 * 7) % 9, 13, 232); S["pad"] = mm ? (p >> 4 | (p & 15) << 4) : p; S["pad2"] = p; apply(); }
		}
		if (np < pz.size() && clk >= pz[np]) { S["pause"] = !(np & 1); np++; apply(); }
		bool halted = R(halt); tick(); clk++;
		if (!halted) { acc += 48000.0 / (4e6 * DIV); if (acc >= 1) { acc -= 1; short s = t->audio; fwrite(&s, 2, 1, au); } }
		else { hclk++; if (t->audio && R(halt)) loud++; }
		if (R(c000) != pc0) { fprintf(lg, "%ld %02X\n", n, pc0 = R(c000)); }
		if (!R(iorq_n) && !R(m1_n)) { if (!pack) { irqs++; inirq = true; tirq = clk; } pack = true; } else pack = false;
		if (!R(m1_n) && !R(mreq_n) && !R(rd_n)) {
			int a = R(a);
			if (a == 0 && clk > 1000) { static long lr = 0; if (clk - lr > 100) { resets++; if (n > 0) fprintf(lg, "%ld restart\n", n); } lr = clk; }
			if (a == 0x497 && inirq) { maxirq = std::max(maxirq, clk - tirq); inirq = false; }
		}
		if (!ce) continue;
		if (t->hsync && !phs) { hp = clk - lh; lh = clk; } if (t->vsync && !pvs) { vp = clk - lv; lv = clk; } phs = t->hsync; pvs = t->vsync;
		if (!t->hblank && !t->vblank) img.push_back(t->rgb | t->grey << 3);
		// the first picture of a pause was drawn while the game ran and is kept; the ones after it must all be alike
		if (t->vblank && !pvb) {
			if (R(halt)) { if (first.empty()) first = img; else { if (last.size() && last != img) wrong++; last = img; } }
			else {
				if (first.size()) { if (last.size() && last != img) wrong++; stale += first != img; img = first; first.clear(); last.clear(); }
				if (S["pic"] && n % S["pic"] == 0) { if (img.size() != 200 * 232) printf("picture %ld: %zu dots\n", n, img.size()); img.resize(200 * 232); int k = n; fwrite(&k, 4, 1, pix); fwrite(img.data(), 1, img.size(), pix); }
			}
			img.clear();
		}
		pvb = t->vblank;
	}
	printf("%s: %ld frames, line %.3f kHz, picture %.3f Hz, %ld interrupts, longest %ld CPU clocks, restarts %ld\n", pre.c_str(), n, 4e3 * DIV / hp, 4e6 * DIV / vp, irqs, maxirq / DIV, resets);
	if (S["pauses"]) printf("pauses %zu, %.1f pictures long together, %ld paused pictures that moved, %ld clocks with sound, %ld first pictures unlike the still one\n", np / 2, hclk / (65536.0 * DIV), wrong, loud, stale);
	return 0;
}
