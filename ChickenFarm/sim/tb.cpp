// Runs the board and writes pictures, sound (s16le, 48 kHz) and register writes in the same form as mame.lua
//   tb rom.bin frames out_prefix [key=value ...]
//   keys: in0 in1 dsw joy usejoy (1: joy and dsw through controls.sv), long flip hadj vadj pause reset empty,
//         shift (script lines come this many frames later), ramfill, script=<file>
// script lines: "frame name value"; names as above, or coin service test b1 b2 b3 (1 = pressed)
#include "Vtop.h"
#include "Vtop___024root.h"
#include "verilated.h"
#include "pix.h"
#include <cstdlib>
#include <cstring>
#include <map>
#include <zlib.h>
#include <algorithm>
#include <random>
#include <fstream>
#include <sstream>
#define B(x) r->top__DOT__board__DOT__##x
#define I(x) r->top__DOT__board__DOT__cpu__DOT__u_core__DOT__u_icache__DOT__##x
#ifdef FAST
#define BUSY r->top__DOT__busy
#else
#define BUSY r->top__DOT__sdram__DOT__busy
#endif
const double KHZ = 45158.4;
#ifdef FAST
#define MEM r->top__DOT__mem
#else
#define MEM r->top__DOT__chip__DOT__mem
#endif
int main(int argc, char **argv)
{
	if (argc < 4) return 2;
	std::map<std::string, long> o = {{"in0",0x9b3d},{"in1",0xffff},{"dsw",0x9b30}};
	std::multimap<long, std::pair<std::string,long>> script;
	for (int i = 4; i < argc; i++) {
		std::string a = argv[i]; size_t e = a.find('='); std::string k = a.substr(0, e), v = a.substr(e + 1);
		if (k == "script") {
			std::ifstream f(v); if (!f) { fprintf(stderr, "script\n"); return 2; } std::string line;
			while (std::getline(f, line)) { std::istringstream s(line); long fr; std::string n, val; if (s >> fr >> n >> val) script.insert({fr, {n, strtol(val.c_str(), 0, 0)}}); }
		} else o[k] = strtol(v.c_str(), 0, 0);
	}
	auto *t = new Vtop; auto *r = t->rootp;
	{ std::vector<uint16_t> m(0x440000); FILE *f = fopen(argv[1], "rb"); if (!f || fread(m.data(), 2, m.size(), f) != m.size()) { fprintf(stderr, "rom\n"); return 2; } fclose(f);
	  for (size_t i = 0; i < m.size(); i++) MEM[i] = m[i]; for (size_t i = 0; i < 0x40000; i++) MEM[0x440000 + i] = o["ramfill"] ? (o["ramfill"] == 1 ? 0xffff : (uint16_t)(i * 40503u >> 3)) : 0; }
#ifdef CHK
	std::vector<uint16_t> rom(0x440000); for (size_t i = 0; i < rom.size(); i++) rom[i] = MEM[i];
	long cn[4] = {}, ce_[4] = {};
#endif
	long frames = atol(argv[2]); std::string p = argv[3];
	auto apply = [&]() {
		t->in0 = (((o["in0"] & 0x000f) | (o["dsw"] & 0xfff0)) & ~(o["coin"] ? 4 : 0) & ~(o["service"] ? 1 : 0)) | (o["test"] ? 2 : 0);
		t->in1 = o["in1"] & ~(o["b1"] ? 0x10 : 0) & ~(o["b2"] ? 0x20 : 0) & ~(o["b3"] ? 8 : 0);
		t->joy = o["joy"]; t->use_joy = o["usejoy"]; t->dsw = o["dsw"]; t->long_line = o["long"]; t->flip = o["flip"]; t->h_adj = o["hadj"] & 15; t->v_adj = o["vadj"] & 15;
		t->pause = o["pause"]; t->reset = o["reset"]; t->no_tickets = o["empty"]; };
#ifdef FAST
	auto tick = [&]() { t->clk = 0; t->clk_mem = 0; t->eval(); t->clk = 1; t->clk_mem = 1; t->eval(); };
#else
	// clk_mem edge, then the chip's clock 0.6 periods later
	auto tick = [&]() { t->clk_mem = 1; t->clk = 1; t->eval(); t->clk_chip = 1; t->eval(); t->clk_mem = 0; t->clk_chip = 0; t->eval();
		t->clk_mem = 1; t->eval(); t->clk_chip = 1; t->eval(); t->clk_mem = 0; t->clk = 0; t->clk_chip = 0; t->eval(); };
#endif
	apply(); t->reset = 1; t->init = 1; for (int i = 0; i < 20; i++) tick(); t->init = 0;
	do tick(); while (!t->ready); for (int i = 0; i < 20; i++) tick();
	apply();
	FILE *au = fopen((p + ".s16").c_str(), "wb"), *lg = fopen((p + ".log").c_str(), "w"); Pix pix(p);
	std::vector<uint16_t> img; long fr = 0, clk = 0, lhs = 0, lvs = 0, hp = 0, vp = 0, waits = 0, rowbad = 0, aacc = 0, hs_w = 0, fp = 0, lde = 0; bool phs = 0, pvs = 0, pvb = 1;
	unsigned ctl = 0; long tk = 0; bool pn = 0; long reqc = 0, maxreq = 0;
	auto done = [&]() { fclose(au); fclose(lg); };
	long stopclk = 0;
#ifdef CHK
	auto busy = [&]() {
		// half of the time busy, now and then for up to 40 clocks together
		if (o["rlat"]) { static uint64_t q = o["rlat"] * 0x9E3779B97F4A7C15ull; static int run = 0; q ^= q << 13; q ^= q >> 7; q ^= q << 17;
			if (run) run--; else if ((q & 63) == 0) run = q >> 8 & 63; BUSY = run ? 1 : q >> 20 & 1; }
	};
	auto check = [&]() {
		if (!t->reset) {
			if (I(c_ack) && I(c_ifetch)) { uint32_t a = I(c_pc); uint16_t v = I(c_rdata); static uint32_t la = 0;
				if (a >> 23 == 0x1ff) { uint16_t w = rom[0x300000 + (a >> 4 & 0x7ffff)]; cn[0]++; if (v != w && ce_[0]++ < 20) printf("program %08x: %04x, ROM %04x, before %08x, %.5f ms\n", a, v, w, la, (clk - stopclk) / KHZ); } else if (a >> 22 == 0) { uint16_t w = MEM[0x440000 + (a >> 4)]; cn[3]++; if (v != w && ce_[3]++ < 20) printf("program in RAM %08x: %04x, RAM %04x, before %08x, %.5f ms\n", a, v, w, la, (clk - stopclk) / KHZ); }
				la = a; }
			if (B(cpu_ok) && B(cpu_rd) && B(cpu_addr) < 0x440000) { uint16_t w = rom[B(cpu_addr)]; cn[1]++; if (B(cpu_q) != w && ce_[1]++ < 20) printf("ROM read %06x: %04x, ROM %04x, %.5f ms\n", B(cpu_addr), B(cpu_q), w, (clk - stopclk) / KHZ); }
			if (B(snd_ok) && B(snd_rd)) { uint32_t a = B(snd_addr); uint8_t w = rom[a >> 1] >> (a & 1 ? 8 : 0); cn[2]++; if (B(snd_q) != w && ce_[2]++ < 20) printf("sound byte %06x: %02x, ROM %02x, %.5f ms\n", a, B(snd_q), w, (clk - stopclk) / KHZ); }
		}
	};
	// rrst=n: n counted resets at random moments, every second one during the start (a start is cut off for it), the others while a
	// game runs. After each one the program words are checked and the first drawing starts and picture 60 must be as at the first start.
	uint32_t ref_pic = 0; std::vector<std::string> ref_blit;
	if (o["rrst"]) { std::mt19937 g(o["seed"] + 9); std::vector<uint16_t> im; std::vector<std::string> bl; static unsigned q[8]; long f = 0, k = 0, up = 0, early = 0, rdp = 0, rds = 0, rdg = 0, wrongb = 0, wrongp = 0; bool pv = 1; uint32_t pic60 = 0;
		auto step = [&]() { bool ce = t->ce_pix, hb = t->hblank, vb = t->vblank; unsigned c = t->rgb;
			if (B(io_wr) && B(wr_blt)) { unsigned a = B(addr) >> 4 & 7; q[a] = B(wdata) & 0xffff; if (a == 7 && bl.size() < 60) { char s[80]; if (q[6] == 2 && q[7] == 2) sprintf(s, "page"); /* the other registers are not used then */ else sprintf(s, "%x %x %x %x %x %x", q[1], q[2], q[3], q[5], q[6], q[7]); bl.push_back(s); } }
			busy(); tick(); check(); k++;
			if (ce) { if (!hb && !vb) im.push_back((c >> 9 & 0x7c00) | (c >> 6 & 0x3e0) | (c >> 3 & 0x1f)); if (vb && !pv) { if (++f == 60) pic60 = crc32(0, (unsigned char *)im.data(), im.size() * 2); im.clear();
				t->joy = (f >= 62 && f < 68) || (f >= 80 && f < 86) ? 0x80 : (f >= 100 && f < 110) ? 0x10 : 0; } pv = vb; } };
		auto reset = [&]() { rdp += B(cpu_rd); rds += B(snd_rd); rdg += t->rootp->top__DOT__gfx_rd; t->joy = 0; t->reset = 1; for (long n = 128 + g() % 300; n; n--) { busy(); tick(); } t->reset = 0; f = k = 0; pv = 1; pic60 = 0; bl.clear(); im.clear(); };
		auto start = [&]() { while (f < 60 && k < 90000000) step(); };
		t->use_joy = 1; start(); ref_pic = pic60; ref_blit = bl; printf("first start: picture 60 %08x, %zu drawing starts, %.1f ms\n", ref_pic, ref_blit.size(), k / KHZ);
		for (long n = 0; n < o["rrst"]; n++) {
			if (n & 1) { reset(); for (long m = g() % 40000000; m; m--) step(); early++; }     // up to 0.89 s after a start
			else for (long m = g() % 130000000; m; m--) step();                                          // up to 2.9 s later, a game runs from picture 100
			if (n & 2) for (long m = 0; m < 3000000 && !(B(cpu_rd) && !B(cpu_ok)); m++) step();             // half of them in the middle of a processor read
			long p0 = f; long c0 = cn[0] + cn[3]; reset(); start(); size_t m = std::min(bl.size(), ref_blit.size()); bool eb = m >= 5 && std::equal(bl.begin(), bl.begin() + m, ref_blit.begin()), ep = pic60 == ref_pic;
			if (!eb) for (size_t x = 0; x < m; x++) if (bl[x] != ref_blit[x]) { printf("start %zu: %s, first time %s\n", x, bl[x].c_str(), ref_blit[x].c_str()); break; }
			wrongb += !eb; wrongp += !ep; up += eb && ep; printf("reset %ld in picture %ld: picture 60 %08x, %zu drawing starts %s, %ld program words\n", n + 1, p0, pic60, bl.size(), eb ? "equal" : "DIFFERENT", cn[0] + cn[3] - c0); fflush(stdout); }
		printf("%ld counted resets, %ld during the start: the game came up after %ld, wrong drawing starts %ld, wrong picture %ld; of all resets %ld during a processor read, %ld sound, %ld picture\n", o["rrst"], early, up, wrongb, wrongp, rdp, rds, rdg);
		reset(); }
	// resets=n: that many resets, each while a word or a sound byte or a picture group is on its way
	{ std::mt19937 g(o["seed"] + 1); long hit[3] = {}; for (long n = 0; n < o["resets"]; n++) {
		for (long k = g() % 7000000 + 100000; k; k--) { tick(); check(); }
		for (long want = n % 3, k = 0; k < (o["deep"] ? 95000000 : 3000000) && !(want == 0 ? B(cpu_rd) && !B(cpu_ok) : want == 1 ? B(snd_rd) && !B(snd_ok) : t->rootp->top__DOT__gfx_rd != 0); k++) { tick(); check(); }
		hit[0] += B(cpu_rd); hit[1] += B(snd_rd); hit[2] += t->rootp->top__DOT__gfx_rd;
		for (long k = g() % 4; k; k--) { tick(); check(); }
		t->reset = 1; for (long k = 128 + g() % 300; k; k--) tick(); t->reset = 0; }
	  if (o["resets"]) printf("%ld resets: %ld with a processor read on its way, %ld sound, %ld picture\n", o["resets"], hit[0], hit[1], hit[2]); }
#endif
	std::mt19937 rnd(o["seed"] + 5); long pnext = o["pauses"] ? 3000000 : -1, pdone = 0, pin = 0, dup = 0, coinp = 0, cstep = 0, cclk = 0; bool seen = 0;
	long snext = o["moves"] ? 90000000 : -1, sdone = 0, shin = 0, svin = 0, badh = 0, badv = 0, gaph = 0, gapv = 0, sinpic = 0, sh = 0, sv = 0, lh = -1, lv = -1, bh = -1, bv = -1; bool qh = 0, qv = 0;
	#define STOP r->top__DOT__stopped
	while (fr < frames) {
		// pauses=n: at random moments, 1 ms to 0.35 s long. coinp=1: every coin of the script is pressed and released inside a pause
		if (pnext >= 0 && !cstep) { if (pnext-- == 0) { if (t->pause) { t->pause = 0; pnext = pdone < o["pauses"] ? 1000000 + rnd() % 14000000 : -1; } else { t->pause = 1; pdone++; pnext = 45000 + rnd() % 15800000; } } }
		if (cstep) { if (cstep == 1 && STOP) { cstep = 2; cclk = 0; } else if (cstep == 2) { cclk++; if (cclk == 1000000) t->joy |= 0x80; if (cclk == 5600000) t->joy &= ~0x80; if (cclk == 6600000) { t->pause = 0; cstep = 0; coinp++; } } }
		// moves=n: H and V Position, and now and then the picture rate, changed at random moments, half of them near or in a pulse
		if (snext >= 0 && snext-- == 0) { int k = sdone % 4; if ((k == 1 && !t->hsync) || (k == 2 && !t->vsync)) snext = 0; else {
			shin += t->hsync; svin += t->vsync; if (rnd() & 1) t->h_adj = rnd() & 15; else t->v_adj = rnd() & 15; if (rnd() % 4 == 0) { t->h_adj = rnd() & 15; t->v_adj = rnd() & 15; } if (rnd() % 8 == 0) t->long_line = !t->long_line;
			sdone++; snext = sdone < o["moves"] ? 1 + rnd() % 1500000 : -1; } }
		if (o["moves"]) { const long L = 701 * 4, D = 4;
			if (t->hsync && !qh) { sh++; if (lh >= 0 && fr > 60 && (clk - lh < L - 15 * D || clk - lh > L + 31 * D)) gaph++; lh = bh = clk; }
			if (!t->hsync && qh && fr > 60 && clk - bh != 55 * D) badh++;
			if (t->vsync && !qv) { sv++; if (lv >= 0 && fr > 60 && (clk - lv < 246 * L || clk - lv > 280 * (L + 15 * D))) gapv++; lv = bv = clk; }
			if (!t->vsync && qv && fr > 60 && clk - bv != 5 * L && clk - bv != 5 * (L + 15 * D)) badv++;
			if (fr > 60 && ((t->hsync && !t->hblank) || (t->vsync && !t->vblank))) sinpic++;
			qh = t->hsync; qv = t->vsync; }
		// as arcade_video of MiSTer: the values just before the clock edge at which ce_pix is high
		bool ce = t->ce_pix, m_hs = t->hsync, m_vs = t->vsync, m_hb = t->hblank, m_vb = t->vblank; unsigned m_rgb = t->rgb;
		if (B(io_wr)) { unsigned a = B(addr), d = B(wdata) & 0xffff; double ms = (clk - stopclk) / KHZ;
			if (B(wr_blt)) { static unsigned g[8]; g[a >> 4 & 7] = d; if ((a >> 4 & 7) == 7) fprintf(lg, "%.4f blit %x %x %x %x %x %x\n", ms, g[1], g[2], g[3], g[5], g[6], g[7]); }
			else if (B(wr_ok1)) fprintf(lg, "%.4f oki1 %02x\n", ms, d & 255);
			else if (B(wr_ok2)) fprintf(lg, "%.4f oki2 %02x\n", ms, d & 255);
			else if (B(wr_ok3)) fprintf(lg, "%.4f oki3 %02x\n", ms, d & 255);
			else if (B(wr_ctl)) { if ((d & 255) != ctl) fprintf(lg, "%.4f ctl %02x\n", ms, d & 255); ctl = d & 255; } }
		if (B(cpu_rd) || B(cpu_wr)) { reqc++; if (reqc > maxreq) maxreq = reqc; } else reqc = 0;
		if (B(notch_s) && !pn) tk++; pn = B(notch_s);
		if (o["trace"]) { static uint32_t last = 0; static long n = 0; if (B(pc) != last) { last = B(pc); if ((clk - stopclk) / KHZ > o["trace"] && n++ < 300) printf("pc %08x at %.5f\n", last, (clk - stopclk) / KHZ); } }
#ifdef CHK
		busy();
#endif
		tick(); clk++; if (STOP) stopclk++; else seen = 0;
#ifdef CHK
		check();
#endif
		if (!STOP) aacc += 48000; if (aacc >= KHZ * 1000) { aacc -= long(KHZ * 1000); short x = (short)t->audio; fwrite(&x, 2, 1, au); }
		if (ce) {
			if (m_hs && !phs) { hp = clk - lhs; lhs = clk; fp = clk - lde; }
			if (!m_hs && phs) hs_w = clk - lhs;
			if (m_vs && !pvs) { vp = clk - lvs; lvs = clk; }
			phs = m_hs; pvs = m_vs;
			if (!m_hb && !m_vb) { lde = clk; unsigned c = m_rgb; img.push_back((c >> 9 & 0x7c00) | (c >> 6 & 0x3e0) | (c >> 3 & 0x1f)); }
			if (m_vb && !pvb) {
				if (img.size() != 512 * 236) { fprintf(stderr, "frame %ld: %zu dots\n", fr, img.size()); img.resize(512 * 236); }
				if (STOP && seen) { dup++; img.clear(); pvb = m_vb; continue; }     // the same moment of the game again
				seen = STOP;
				pix.put(img); img.clear(); fprintf(lg, "%.4f frame %ld\n", (clk - stopclk) / KHZ, fr); fr++;
				auto e = script.equal_range(fr - o["shift"]); for (auto i = e.first; i != e.second; ++i) { if (o["coinp"] && i->second.first == "joy" && (i->second.second & 0x80)) { t->pause = 1; cstep = 1; continue; } o[i->second.first] = i->second.second; } if (!cstep && pnext < 0) apply(); else { bool q = t->pause; apply(); t->pause = q; }
				if (fr % 60 == 0) { printf("frame %ld\n", fr); fflush(stdout); fflush(lg); }
			}
			pvb = m_vb;
		}
	}
	printf("line %.4f kHz, picture %.4f Hz, %ld lines, sync %ld clocks, %ld after the picture; %ld tickets; longest memory wait %ld clocks\n", KHZ / hp, KHZ * 1000 / vp, vp / hp, hs_w, fp, tk, maxreq);
#ifdef CHK
	printf("compared with the ROM: program words taken %ld, wrong %ld; words read from the ROM %ld, wrong %ld; sound bytes %ld, wrong %ld; program words from RAM %ld, wrong %ld\n", cn[0], ce_[0], cn[1], ce_[1], cn[2], ce_[2], cn[3], ce_[3]);
#endif
	if (o["pauses"] || o["coinp"]) printf("%ld pauses, %ld coins inside a pause, %ld pictures while stopped, %.1f s\n", pdone, coinp, dup, stopclk / KHZ / 1000);
	if (o["moves"]) printf("%ld changes of the position (%ld inside a line pulse, %ld inside a picture pulse): %ld line pulses, %ld of wrong length, %ld with a wrong distance; %ld picture pulses, %ld of wrong length, %ld with a wrong distance; %ld clocks of sync in the picture\n", sdone, shin, svin, sh, badh, gaph, sv, badv, gapv, sinpic);
	done(); delete t;
}
