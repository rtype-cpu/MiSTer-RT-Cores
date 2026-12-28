// Runs the board and writes pictures, sound (s16le, 48 kHz), memories and register
// writes in the same form as mame_frames.lua.
//   tb rom.bin frames out_prefix [key=value ...]
//   keys: dsw btn (start1 start2 shot1 shot2) dial1 dial2 coin mame set2, usejoy joy joy1 stick pot spin mouse
//   (MiSTer controls), pads sens hadj vadj pause reset flip, script=<file>
//   bot=1: plays by itself with coins, starts, shots and the bat under the ball (same rules as play/bot.lua)
//   trace=n: from frame n also the sound program's work: latch written (lw), cleared (lc), read (lr), memory writes (zw)
//   pix=0, ram=0 or snd=0: do not save them.  every=n: memories only every n frames
// script lines: "frame name value"; the name w20410 writes a byte of the work memory
// PREFIX.snap.gz and .sidx: the pictures of the second picture circuit in top.sv, for sorting the unequal ones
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
#define T(x) r->top__DOT__##x
#define B(x) r->top__DOT__board__DOT__##x
static const long HT = 384, VT = 264, PD = 8, W = 256, H = 224;
int main(int argc, char **argv)
{
	if (argc < 4) return 2;
	std::map<std::string, long> o = {{"dsw",0xC0},{"mame",1},{"pix",1},{"ram",1},{"snd",1},{"every",1}};
	std::multimap<long, std::pair<std::string,long>> script;
	for (int i = 4; i < argc; i++) {
		std::string a = argv[i]; size_t e = a.find('='); std::string k = a.substr(0, e), v = a.substr(e + 1);
		if (k == "script") {
			std::ifstream f(v); if (!f) { fprintf(stderr, "script\n"); return 2; } std::string line;
			while (std::getline(f, line)) { std::istringstream s(line); long fr; std::string n, val;
				if (s >> fr >> n >> val) script.insert({fr, {n, strtol(val.c_str(), 0, 0)}}); }
		} else o[k] = strtol(v.c_str(), 0, 0);
	}
	std::vector<unsigned char> rom(0x5A500, 0);
	FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) { fprintf(stderr, "rom\n"); return 2; } fclose(f);
	long frames = atol(argv[2]); std::string p = argv[3];
	auto *t = new Vtop; auto *r = t->rootp;
	auto apply = [&]() { t->dsw = o["dsw"]; t->btn = o["btn"]; t->d1 = o["dial1"] & 15; t->d2 = o["dial2"] & 15; t->cn = o["coin"]; t->flip = o["flip"]; t->set2 = o["set2"]; t->mame = o["mame"];
		t->joy_0 = o["joy"]; t->joy_1 = o["joy1"]; t->use_joy = o["usejoy"]; t->stick = o["stick"]; t->pot = o["pot"]; t->spin = o["spin"]; t->mouse = o["mouse"]; t->pad_speed = o["pads"]; t->spin_sens = o["sens"];
		t->h_adj = o["hadj"] & 15; t->v_adj = o["vadj"] & 15; t->pause = o["pause"]; t->reset = o["reset"]; };
	auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	apply(); t->reset = 1; t->loading = 1;
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); t->rom_wr = 0; tick(); }
	// MAME starts at the vertical blanking
	for (long i = 0; i < 2 * HT * VT * PD; i++) { tick(); if (t->vbl_tick) break; }
	t->loading = 0; t->reset = 0;
	apply();
	auto gz = [&](const char *e) { return popen(("gzip -1 > " + p + e).c_str(), "w"); };
	FILE *au = fopen((p + ".s16").c_str(), "wb"), *lg = fopen((p + ".log").c_str(), "w"), *ix = fopen((p + ".idx").c_str(), "w"), *rw = gz(".raw.gz"), *rm = gz(".ram.gz");
	std::vector<unsigned short> img, last, img2, last2; long pics2 = 0; FILE *rs = gz(".snap.gz"), *is = fopen((p + ".sidx").c_str(), "w"); long fr = 0, clk = 0, pics = 0, lhs = 0, lvs = 0, hp = 0, vp = 0, n2 = 0, over = 0, over_f = -1, coins = 0, moved = 0; bool phs = 0, pvs = 0, pk = 0, p2 = 0;
	long hmin = 1 << 30, hmax = 0, vmin = 1 << 30, vmax = 0, hw0 = 1 << 30, hw1 = 0, vw0 = 1 << 30, vw1 = 0;
	std::map<int, long> when; long au_n = 0; const bool snd_on = o["snd"];
	while (fr < frames) {
		tick(); clk++;
		if (B(wr)) { int s = B(sel), a = (int)(B(a) & 0xFFFF) << 1;
			if (s >= 3) fprintf(lg, "%ld main %05x %04x\n", clk, (s << 17 | (a & 0x1FFFF)), B(dout)); else if (s == 2) when[B(video__DOT__v)]++; }
		if (B(irq2) && !p2) n2++; p2 = B(irq2);
		if (B(m_we) && B(m_a) == 0x29 && B(m_d) != 0x21) { coins++; fprintf(lg, "%ld coin %02x %ld\n", clk, B(m_d), fr); }
		bool k = B(sound__DOT__ay_wr); if (k && !pk) fprintf(lg, "%ld ay %x %02x\n", clk, B(sound__DOT__ay_a), B(sound__DOT__dout));
		pk = k;
		if (o["trace"] && fr >= o["trace"]) {
			static int q = 0; int a = B(sound__DOT__a), z = B(sound__DOT__mem_wr) ? 1 : !B(sound__DOT__iorq_n) && !B(sound__DOT__wr_n) && (a & 255) == 2 ? 2 : !B(sound__DOT__iorq_n) && !B(sound__DOT__rd_n) && (a & 255) == 1 ? 3 : 0;
			static int din = 0; if (z == 3) din = B(sound__DOT__din);
			if (z == 1 && q != 1) fprintf(lg, "%ld zw %04x %02x\n", clk, a, B(sound__DOT__dout));
			if (z == 2 && q != 2) fprintf(lg, "%ld lc 2 %02x\n", clk, B(sound__DOT__latch));
			if (z != 3 && q == 3) fprintf(lg, "%ld lr 1 %02x\n", clk, din);
			q = z; if (B(sound__DOT__latch_wr)) fprintf(lg, "%ld lw 0 %02x\n", clk, B(sound__DOT__latch_d));
		}
		if (B(video__DOT__left) && B(video__DOT__pix) && (B(video__DOT__wx) & 256)) { over++; if (over_f < 0) over_f = fr; }
		if (snd_on && clk / 1000 > au_n) { au_n++; short x = (short)t->audio; fwrite(&x, 2, 1, au); }
		if (t->ce_pix) {
			if (t->hsync && !phs) { hp = clk - lhs; if (lhs) { hmin = std::min(hmin, hp); hmax = std::max(hmax, hp); } lhs = clk; }
			if (!t->hsync && phs && lhs) { hw0 = std::min(hw0, clk - lhs); hw1 = std::max(hw1, clk - lhs); }
			if (t->vsync && !pvs) { vp = clk - lvs; if (lvs) { vmin = std::min(vmin, vp); vmax = std::max(vmax, vp); } lvs = clk; }
			if (!t->vsync && pvs && lvs) { vw0 = std::min(vw0, clk - lvs); vw1 = std::max(vw1, clk - lvs); }
			phs = t->hsync; pvs = t->vsync;
			if (!t->hblank && !t->vblank) { unsigned c = t->rgb; img.push_back((c >> 12 & 0xF00) | (c >> 8 & 0xF0) | (c >> 4 & 15)); img2.push_back(t->s_rgb); }
		}
		static int wait = 0;
		if (t->vbl_tick) {
			wait = 20;
			memcpy(&T(snap__DOT__spr__DOT__hi__DOT__mem), &B(video__DOT__spr__DOT__hi__DOT__mem), 4096);
			memcpy(&T(snap__DOT__spr__DOT__lo__DOT__mem), &B(video__DOT__spr__DOT__lo__DOT__mem), 4096);
			t->s_bgc = B(bgc); t->s_flip = B(b_flip);
			fprintf(lg, "%ld frame %04lx 0\n", clk, fr);
			auto pair = [&](auto &hi, auto &lo, int n) { std::vector<unsigned char> q(n * 2); for (int i = 0; i < n; i++) { q[2 * i] = hi[i]; q[2 * i + 1] = lo[i]; } fwrite(q.data(), 1, q.size(), rm); };
			if (o["ram"] && fr % o["every"] == 0) {
				pair(B(video__DOT__spr__DOT__hi__DOT__mem), B(video__DOT__spr__DOT__lo__DOT__mem), 4096);
				pair(B(ram_hi__DOT__mem), B(ram_lo__DOT__mem), 2048);
			}
		}
		if (wait && !--wait) {
			if (fr && img.size() != W * H) fprintf(stderr, "frame %ld: %zu pixels\n", fr, img.size());
			img.resize(W * H);
			if (o["pix"] && img != last) { fwrite(img.data(), 2, img.size(), rw); last = img; pics++; }
			img.clear(); img2.resize(W * H);
			if (o["pix"] && img2 != last2) { fwrite(img2.data(), 2, img2.size(), rs); last2 = img2; pics2++; }
			img2.clear(); fprintf(is, "%ld\n", pics2 - 1);
			fprintf(ix, "%ld\n", pics - 1);
			fr++;
			if (o["bot"]) {
				auto rd = [&](int a) { return (int)(a & 1 ? B(ram_lo__DOT__mem)[(a & 0xFFF) >> 1] : B(ram_hi__DOT__mem)[(a & 0xFFF) >> 1]); };
				const bool two = o["set2"]; int bat = rd(two ? 0x20219 : 0x20305), ball = rd(two ? 0x20116 : 0x20112);
				static int d = 0, old = 0; int e = ball + (int)(fr / 40 % 5 - 2) * 3 - bat; d += std::max(-6, std::min(6, e));
				o["dial1"] = o["dial2"] = d & 15; if (ball != old) moved++; old = ball;
				o["coin"] = fr % 900 >= 230 && fr % 900 < 238 ? 1 : two && fr % 900 >= 250 && fr % 900 < 258 ? 2 : 0;
				long b = fr % 120 < 8 ? (two ? 2 : 1) : fr % 50 < 6 ? 12 : 0; o["btn"] = fr < 300 ? 0 : b;
			}
			auto e = script.equal_range(fr); for (auto i = e.first; i != e.second; ++i) {
				const std::string &n = i->second.first; long v = i->second.second;
				if (n[0] == 'w') { int a = strtol(n.c_str() + 1, 0, 16) & 0xFFF; if (a & 1) B(ram_lo__DOT__mem)[a >> 1] = v; else B(ram_hi__DOT__mem)[a >> 1] = v; }
				else o[n] = v;
			}
			apply();
		}
	}
	printf("line %.4f kHz, picture %.4f Hz, %ld lines; between syncs %ld-%ld and %ld-%ld clocks, sync length %ld-%ld and %ld-%ld; timer interrupts %.1f a second; coins taken %ld; dots right of the edge %ld (first frame %ld)\n",
		48000.0 / hp, 48e6 / vp, vp / hp, hmin, hmax, vmin, vmax, hw0, hw1, vw0, vw1, n2 * 48e6 / clk, coins, over, over_f);
	long vis = 0, all = 0; for (auto &q : when) { all += q.second; if (q.first >= 16 && q.first < 240) vis += q.second; } printf("  sprite memory: %ld writes, %ld while the picture is shown\n", all, vis);
	if (o["bot"]) printf("  bot: the ball moved in %ld of %ld pictures\n", moved, frames);
	fclose(au); fclose(lg); fclose(ix); pclose(rw); pclose(rm); pclose(rs); fclose(is);
}
