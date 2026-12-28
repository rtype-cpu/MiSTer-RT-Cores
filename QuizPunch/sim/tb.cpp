// Runs the whole board with its own timing and writes a log that a patched MAME replays and checks (mamepatch/).
//   tb rom.bin pictures out_prefix [key=value ...]
//   script=<file>  "picture IN0|IN1|DSW mask 0|1", 1 = pressed    dsw=<hex>   turn=1 hadj= vadj=
//   shorter=<0..2> Shorter Picture   moves=<seed> H, V Position and Shorter Picture changed at random moments, and looks at every sync
//   shot=<n,n,..|every:n>  wav=1  ym=1 writes to the YM2203 with their time   log=<file> replay log
//   auto=<players mask> plays by itself: waits until the clock of the question runs, then presses the right button (FCD6, in Quiz Punch 2 FCE9),
//   wrong=<percent> sometimes the one beside it, from=<n> from picture n on
//   stress=<seed> load on the SDRAM   ph=<0..11> other phase between processor and SDRAM
//   coins=<seed> npress=<n> the button through coins.sv: random presses of 0.02 to 2 s, half of those in pauses wholly inside; counts the credits
//   load=<seed> gaps between the bytes of the ROM   rsts=<seed> (rgap=<seconds between them>) resets of random length at random moments, at the end the ROM once more
//   pshort=1 pauses of 0.1 s at most, the fifth 10.5 s
//   pauses=<seed> random pauses   nv=<file> nvout=<file> EEPROM   rst=<n> reset at picture n   pic=1 checksum of each picture
// Records of the replay log, 8 bytes: number of the M1 cycle (4), kind (1), address (2), data (1). Kind | 80h: sound processor
#include "Vtop.h"
#include "Vtop___024root.h"
#include <algorithm>
#include <cstdio>
#include <cstdlib>
#include <fstream>
#include <map>
#include <set>
#include <sstream>
#include <string>
#include <vector>
#define B(x) r->top__DOT__board__DOT__##x
#define S(x) r->top__DOT__board__DOT__sound__DOT__##x
typedef unsigned char u8; typedef unsigned u32; typedef long long ll;
static FILE *lg = 0;
static void rec(u32 n, u8 k, unsigned a, u8 d) { if (lg) { u8 b[8] = {(u8)n, (u8)(n >> 8), (u8)(n >> 16), (u8)(n >> 24), k, (u8)a, (u8)(a >> 8), d}; fwrite(b, 1, 8, lg); } }
struct Cpu { u32 n = 0; bool m1 = 1, io = 1, rd = 1, wr = 1; ll irqs = 0, nmis = 0; };
int main(int argc, char **argv)
{
	if (argc < 4) return 2;
	std::map<std::string, std::string> o;
	for (int i = 4; i < argc; i++) { std::string s = argv[i]; size_t e = s.find('='); o[s.substr(0, e)] = s.substr(e + 1); }
	auto num = [&](const char *k, ll d, int base = 10) { return o.count(k) ? strtoll(o[k].c_str(), 0, base) : d; };
	std::vector<u8> rom(0xC0000); FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) return 2; fclose(f);
	long frames = atol(argv[2]); std::string p = argv[3];
	struct Sc { std::string p; unsigned k; int v; }; std::multimap<long, Sc> sc;
	if (o.count("script")) { std::ifstream s(o["script"]); if (!s) return 2; std::string l; while (std::getline(s, l)) { std::istringstream q(l); long fr; std::string n; unsigned k; int v; if (q >> fr >> n >> std::hex >> k >> v) sc.insert({fr, {n, k, v}}); } }
	std::set<long> shots; long every = 0; { std::string s = o["shot"]; if (s.rfind("every:", 0) == 0) every = atol(s.c_str() + 6); else { std::istringstream q(s); while (std::getline(q, s, ',')) shots.insert(atol(s.c_str())); } }
	auto *t = new Vtop; auto *r = t->rootp;
	bool all = num("all", 0);   // all=1: the processors and the sound chip see every clock, as on the FPGA
	auto tick = [&]() {
		bool c = t->cpu_step | all, y = t->ym_step | all, u = t->mcu_step | all, k = t->chip_busy | all; t->now++;
		// a falling edge matters only for the chip and the held values; otherwise the model is just told that clk was low
		if (c | y | u | k) { t->clk = 0; t->cpu_clk = 0; t->ym_clk = 0; t->mcu_clk = 0; t->pre = c | y | u; t->nclk = k; t->eval(); }
		else r->__Vtrigprevexpr___TOP__clk__0 = r->__Vtrigprevexpr___TOP__clk__1 = 0;
		t->clk = 1; t->cpu_clk = c; t->ym_clk = y; t->mcu_clk = u; t->pre = 0; t->nclk = 0; t->eval();
	};
	t->second = num("game", 1) == 2;
	t->reset = 1; t->in_dsw = num("dsw", 0xff, 16); t->in_p = 0xff; t->in_sys = 0xff; t->turn = num("turn", 0); t->h_adj = num("hadj", 0) & 15; t->v_adj = num("vadj", 0) & 15; t->pause_in = 0;
	t->rom_load = 0; t->shorter = num("shorter", 0); t->rom_wr = 0; t->nv_wr = 0; t->nv_addr = 0;
	t->locked = 0;
	t->clk = 0; t->nclk = 0; t->eval();   // Verilator takes no edges in its first evaluation; without this the first clock would be lost
	for (int i = 0; i < 5000; i++) tick();   // the PLL needs a while
	t->locked = 1; while (t->rom_wait) tick();
		int lseed = num("load", 0); auto load = [&](size_t n) { t->rom_load = 1; for (int i = 0; i < 8; i++) tick(); while (t->rom_wait) tick(); for (size_t i = 0; i < n; i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); t->rom_wr = 0; tick(); while (t->rom_wait) tick(); if (lseed) for (int k = rand() % 30; k > 0; k--) tick(); } t->rom_load = 0; };
	srand(lseed); load(rom.size()); u32 bad_load = t->c_bad; t->coin_part = o.count("coins"); t->button = 0;
	{ u8 nv[128]; std::fill(nv, nv + 128, 0xff); if (o.count("nv")) { FILE *g = fopen(o["nv"].c_str(), "rb"); if (g) { size_t z = fread(nv, 1, 128, g); (void)z; fclose(g); } }
	for (int i = 0; i < 128; i++) { t->nv_wr = 1; t->nv_addr = i; t->nv_din = nv[i]; tick(); } t->nv_wr = 0; }
	for (int i = 0; i < 9000; i++) tick();
	if (o.count("log")) { lg = fopen(o["log"].c_str(), "wb"); setvbuf(lg, 0, _IOFBF, 1 << 20); }
	FILE *res = fopen((p + ".txt").c_str(), "w"), *au = num("wav", 0) ? fopen((p + ".s16").c_str(), "wb") : 0, *ym = num("ym", 0) ? fopen((p + ".ym").c_str(), "w") : 0, *pc = num("pic", 0) ? fopen((p + ".pic").c_str(), "w") : 0;
	long fr = 0; auto apply = [&](long k) { auto q = sc.equal_range(k); for (auto i = q.first; i != q.second; ++i) { auto &s = i->second; if (s.p == "IN0") t->in_p = s.v ? t->in_p & ~s.k : t->in_p | s.k; else if (s.p == "IN1") t->in_sys = s.v ? t->in_sys & ~s.k : t->in_sys | s.k; else t->in_dsw = s.v ? t->in_dsw & ~s.k : t->in_dsw | s.k; } };
	int au_pl = num("auto", 0), au_wr = num("wrong", 0), au_run = 0, au_still = 0, au_want = 0, au_answers = 0; long au_from = num("from", 0), au_t[2] = {-1, -1}; bool au_done = false; u32 au_old = 0; int au_b[2] = {0, 0}; unsigned au_rnd = 12345;
	auto play = [&]() {
		u32 h = 0; for (int p = 0; p < 4; p++) for (int y = 1; y < 15; y++) h = h * 31 + B(text__BRA__0__KET____DOT__mem__DOT__mem)[p * 512 + y * 32];
		if (h != au_old) { au_run++; au_still = 0; } else if (++au_still > 12) { au_run = 0; au_done = false; } au_old = h;
		for (int p = 0; p < 2; p++) if (au_b[p] && fr >= au_t[p] + 8) { t->in_p |= au_b[p]; au_b[p] = 0; }
		if (fr >= au_from && au_run == 12 && !au_done) { au_done = true; au_want = B(ram__DOT__mem)[t->second ? 0x1ce9 : 0x1cd6] & 15; for (int p = 0; p < 2; p++) if (au_pl >> p & 1) au_t[p] = fr + 17 * (p + 1); }
		for (int p = 0; p < 2; p++) if (au_t[p] == fr && au_want) { au_rnd = au_rnd * 1103515245 + 12345; int n = au_want; if ((int)((au_rnd >> 16) % 100) < au_wr) n = (n << 1 | n >> 3) & 15; au_b[p] = n << (p ? 0 : 4); t->in_p &= ~au_b[p]; au_answers++; }
	};
	const int W = 384, H = 224; std::vector<u32> img; img.reserve(W * H + 10);
	auto ppm = [&](const std::string &n) { FILE *g = fopen(n.c_str(), "wb"); fprintf(g, "P6\n%d %d\n255\n", H, W); bool u = t->turn; for (int y = 0; y < W; y++) for (int x = 0; x < H; x++) { u32 c = u ? img[(H - 1 - x) * W + y] : img[x * W + W - 1 - y]; u8 b[3] = {(u8)(c >> 16), (u8)(c >> 8), (u8)c}; fwrite(b, 1, 3, g); } fclose(g); };
	ll pseed = num("pauses", 0), pnext = pseed ? 30000000 : -1, npause = 0, ptime = 0; srand(pseed); long rst = num("rst", -1);
	Cpu M, Z; ll clk = 0, run = 0, acc = 0; const ll CLK = 48000000; long badsize = 0, pics = 0, late = 0, resets = 0, badbank = 0, bankrd = 0; bool dog = 0, first = true; std::map<int, long> outs; long e0 = 0; ll e0t = 0, e0max = 0, e0sum = 0;
	int peak = 0, low = 0; u32 pcrc = 0;
	ll vbs = 0, vfr = 0, hs0 = 0, hsp = 0, hsw = 0, hbs = 0, hf = 0, vs0 = 0, vsp = 0, vsw = 0, hmn = 1e9, hmx = 0, vmn = 1e9, vmx = 0; bool phs = 0, pvs = 0, phb = 1, pvb = 1; long dots = 0, maxd = 0, lines = 0, lastlines = 0, nvs = 0;
	// reads of the banks: clocks from the request to the byte, and clocks it was there before the processor took it
	ll rq0 = 0, got0 = 0, waitmax = 0; ll reserve = 1000; bool prq = 0; u32 obad = 0; int stress = num("stress", 0), ph = num("ph", 0); u32 srnd = stress;
	if (o.count("ph")) for (int i = 0; i < ph; i++) { B(cpu) = (B(cpu) + 1) % 12; }
	int cseed = num("coins", 0), npress = cseed ? num("npress", 60) : 0, done = 0, inpause = 0, cred = 0, cadd = 0, gone = 0; ll cnext = cseed ? 300000000 + cseed * 7919 : -1, cend = -1; unsigned cat = t->second ? 0x1cba : 0x1ca2;
	FILE *cl = cseed ? fopen((p + ".coins").c_str(), "w") : 0; bool ob = 0, oc = 0, opz = 0; std::map<int, int> perlen; std::vector<double> lens;
	ll rgap = num("rgap", 0), rseed = num("rsts", 0), rnext = rseed ? 20000000 + rgap * 48000000 : -1, rend = -1; long nrst = 0; bool pshort = num("pshort", 0); srand(pseed + cseed + rseed);
	std::vector<u32> img2; std::vector<u32> crc2; size_t at2 = 0; long edge_bad = 0, edge_same = 0, moved = 0; bool pvb2 = 1;
	unsigned lh = 1; bool running = false;
	int mseed = num("moves", 0); ll mnext = mseed ? 5000000 : -1, hs1 = 0, vs1 = 0; long nmove = 0, hsn = 0, vsn = 0, hsbad = 0, vsbad = 0, inpic = 0; bool xh = 0, xv = 0; srand(pseed + cseed + rseed + mseed);
	t->reset = 0; apply(0);
	while (fr < frames) {
		bool ce = t->ce_pix, hb = t->hblank, vbl = t->vblank, hsy = t->hsync, vsy = t->vsync; u32 dot = t->rgb; bool pe = B(picture_end), irq0 = B(irq); bool psd = t->pause;
		// stress=<seed>: refresh and both users of the picture ask again and again, at random moments
		if (stress) { srnd = srnd * 1664525 + 1013904223; u32 q = srnd >> 24; if (q & 1) B(ref_rq) = 1; if (q & 2) B(tile_rq) = 1; if (q & 4) B(chin_rq) = 1; }
		if (cseed) {
			if (clk == cend) { t->button = 0; cend = -1; done++; cnext = clk + 960000 + rand() % 40000000; }
			if (clk == cnext && cend < 0 && done < npress) { cend = clk + (rand() % 3 ? 960000 + rand() % 9000000 : 960000 + rand() % 95040000); if (t->pause && pnext > 0 && cend >= pnext) cend = std::max(clk + 960000, pnext - 100); lens.push_back((cend - clk) / 48e6); t->button = 1; inpause += t->pause && cend < pnext; }
			if (cl && (t->button != ob || t->coin != oc || t->pause != opz || B(ram__DOT__mem)[cat] != cred)) { ob = t->button; oc = t->coin; opz = t->pause; fprintf(cl, "%ld line %d button %d coin %d pause %d credits %d\n", fr, (int)t->m_v, ob, oc, opz, B(ram__DOT__mem)[cat]); }
			int c = B(ram__DOT__mem)[cat]; if (c != cred) { if (c == cred + 1) cadd++; else if (c < cred) gone++; else cadd += 100; cred = c; }
		}
		if (clk == rnext) { t->reset = 1; rend = clk + 1 + (rand() % 2 ? rand() % 60 : rand() % 30000); nrst++; } if (clk == rend) { t->reset = 0; rnext = clk + 1 + (rand() % 4 ? (rgap ? rgap * 48000000LL + rand() % 100000000 : rand() % 40000000) : rand() % 3000); }
		u8 mdi = t->m_di, sdi = t->s_di;   // what the processors take at this edge; afterwards it may be another value
		bool okc = B(q0_ok) && B(own) == 1;
		tick(); clk++; if (!psd) run++;
		if (clk == mnext) { t->h_adj = rand() & 15; t->v_adj = rand() & 15; t->shorter = rand() % 3; nmove++; mnext = clk + 1 + (rand() % 3 ? rand() % 2400000 : rand() % 20000); }
		if (t->hsync && !xh) hs1 = clk; if (!t->hsync && xh) { hsn++; if (clk - hs1 != 228) hsbad++; } if (t->vsync && !xv) vs1 = clk; if (!t->vsync && xv) { vsn++; if (clk - vs1 != 9450) vsbad++; }
		if ((t->hsync && !t->hblank) || (t->vsync && !t->vblank)) inpic++; xh = t->hsync; xv = t->vsync;
		if (!ce) moved += t->hblank != hb || t->vblank != vbl || t->hsync != hsy || t->vsync != vsy || t->rgb != dot;
		else {
			if (!t->hblank && !t->vblank) img2.push_back(t->rgb);
			if (t->vblank && !pvb2) { u32 c = 2166136261u; for (u32 x : img2) c = (c ^ x) * 16777619u; crc2.push_back(c); img2.clear(); }
			pvb2 = t->vblank;
		}
		if (t->c_bad != obad) { printf("SDRAM rule broken at clock %lld, line %d\n", clk, (int)t->m_v); obad = t->c_bad; }
		if (B(cpu_rq) && !prq) rq0 = clk; prq = B(cpu_rq); if (okc) { got0 = clk; waitmax = std::max(waitmax, clk - rq0); }
		// main processor
		if (!B(rst_n)) { if (running) { rec(M.n, 'R', 0, 0); resets++; } running = false; M.m1 = M.io = M.rd = M.wr = 1; }
		else {
			running = true;
			bool m1 = t->m_m1, io = t->m_io, rd = t->m_rd, wr = t->m_wr;
			if (M.m1 && !m1) { if (t->m_int) { rec(M.n, 'Q', 0, 0); M.irqs++; } M.n++; }
			if (!M.rd && rd) { unsigned a = t->m_a;
				if (!M.io) { rec(M.n, 'I', a & 255, mdi); if ((a & 255) == 0xe0) { ll d = run - e0t; e0++; e0sum += d; e0max = std::max(e0max, d); } }
				else if ((a >> 13) == 4) { bankrd++; reserve = std::min(reserve, got0 < rq0 ? -1LL : clk - got0 - 1); if (mdi != rom[(B(bank) << 13 | (a & 0x1fff)) & 0x3ffff]) badbank++; } }
			if (M.io && !io && (t->m_a & 255) == 0xe0) e0t = run;
			if (M.wr && !wr) { unsigned a = t->m_a; u8 d = t->m_do; if (!io) { rec(M.n, 'O', a & 255, d); outs[a & 255]++; } else rec(M.n, 'W', a, d); }
			M.m1 = m1; M.io = io; M.rd = rd; M.wr = wr;
		}
		{ // sound processor
			bool m1 = t->s_m1, io = t->s_io, rd = t->s_rd, wr = t->s_wr;
			if (Z.m1 && !m1) { if (t->s_nmi) { rec(Z.n, 'N' | 128, 0, 0); Z.nmis++; } else if (t->s_int) { rec(Z.n, 'Q' | 128, 0, 0); Z.irqs++; } Z.n++; }
			if (!Z.rd && rd && !Z.io) rec(Z.n, 'I' | 128, t->s_a & 255, sdi);
			if (Z.wr && !wr) { unsigned a = t->s_a; u8 d = t->s_do; if (!io) { rec(Z.n, 'O' | 128, a & 255, d); if (ym && (a & 0xfe) == 0x60) fprintf(ym, "%lld %d %02x\n", run, a & 1, d); } else rec(Z.n, 'W' | 128, a, d); }
			Z.m1 = m1; Z.io = io; Z.rd = rd; Z.wr = wr;
		}
		if (pe) { if (irq0) late++; fr++; apply(fr); if (au_pl) play(); if (fr == rst) { t->reset = 1; } if (fr == rst + 3) t->reset = 0; }
		if (t->m_h == 0 && lh != 0 && t->m_v >= 16 && t->m_v < 240 && !t->pause) rec(M.n, 'L', t->m_v, 0);
		lh = t->m_h;
		if (clk == pnext) { t->pause_in = !t->pause_in; npause += t->pause_in; ll q = pshort ? (t->pause_in ? (npause == 5 ? 504000000 : 1000 + rand() % 4800000) : 1000 + rand() % 24000000) : t->pause_in ? 1000 + rand() % 40000000 : 1000 + rand() % 90000000; if (t->pause_in && cseed && done < npress && cend < 0 && rand() % 2) { cnext = clk + 900000 + rand() % 2000000; q = std::max(q, cnext - clk + 960000 + rand() % 6000000); } if (t->pause_in) ptime += q; pnext = clk + q; }
		if (au && (acc += 48000) >= CLK) { acc -= CLK; if (!psd) { short s = t->audio; fwrite(&s, 2, 1, au); } }
		if (!ce) continue;
		{ int m = (short)t->audio; peak = std::max(peak, m); low = std::min(low, m); }
		if (hb && !phb) hbs = clk; phb = hb;
		if (hsy && !phs) { hsp = clk - hs0; hs0 = clk; hf = clk - hbs; if (nvs > 2) { hmn = std::min(hmn, hsp); hmx = std::max(hmx, hsp); } } if (!hsy && phs) hsw = clk - hs0;
		if (vbl && !pvb) vbs = clk;
		if (vsy && !pvs) { vfr = clk - vbs; vsp = clk - vs0; vs0 = clk; nvs++; if (nvs > 2) { vmn = std::min(vmn, vsp); vmx = std::max(vmx, vsp); } } if (!vsy && pvs) vsw = clk - vs0; phs = hsy; pvs = vsy;
		if (!hb && !vbl) { img.push_back(dot); dots++; }
		if (hb && dots) { lines++; maxd = dots; dots = 0; }
		if (vbl && !pvb) {
			lastlines = lines; lines = 0;
			{ u32 c = 2166136261u; for (u32 x : img) c = (c ^ x) * 16777619u; if (at2 < crc2.size()) { if (img.size() == (size_t)(W * H)) (crc2[at2] == c ? edge_same : edge_bad)++; at2++; } }
			if (img.size() != (size_t)(W * H)) { if (!first) badsize++; }
			else if (!psd) {
				u32 c = 2166136261u; for (u32 x : img) c = (c ^ x) * 16777619u; c ^= c >> 24;
				if (pc) fprintf(pc, "%ld %06x\n", fr, c & 0xffffff);
				rec(M.n, 'P', c & 0xffff, c >> 16 & 255); pcrc = pcrc * 31 + c; pics++;
				if (shots.count(fr) || (every && fr % every == 0)) ppm(p + "_" + std::to_string(fr) + ".ppm");
			}
			first = false; img.clear();
			if (nvs % 1000 == 0) { printf("%s %ld\n", p.c_str(), fr); fflush(stdout); }
		}
		pvb = vbl;
	}
	fprintf(res, "pictures %ld, %.1f s, switches %02x\n", fr, clk / (double)CLK, (unsigned)t->in_dsw);
	fprintf(res, "line %.4f kHz, sync %.2f us, starts %.2f us after the picture; picture rate %.4f Hz, sync %.2f lines; visible %ld x %ld, wrong size %ld\n", CLK / 1000. / hsp, hsw * 1e6 / CLK, hf * 1e6 / CLK, (double)CLK / vsp, vsw / (double)hsp, maxd, lastlines, badsize);
	fprintf(res, "sync clear of the picture: %.2f us before, %.2f us after; %.2f lines before, %.2f lines after\n", hf * 1e6 / CLK, (hsp - hsw - hf - maxd * 6) * 1e6 / CLK, vfr / (double)hsp, (vsp - vsw - vfr) / (double)hsp - lastlines);
	fprintf(res, "all lines %lld to %lld clocks, all pictures %lld to %lld clocks, %ld vertical syncs\n", hmn, hmx, vmn, vmx, nvs);
	fprintf(res, "main: %u opcode fetches, interrupts %lld (still waiting at the next one %ld), restarts %ld; answers of the 68705 %ld, mean %.1f us, longest %.1f us\n", M.n, M.irqs, late, resets, e0, e0 ? e0sum / 48. / e0 : 0, e0max / 48.);
	fprintf(res, "sound: %u opcode fetches, interrupts %lld, commands %lld; output %d to %d of 32767\n", Z.n, Z.irqs, Z.nmis, low, peak);
	fprintf(res, "SDRAM: %ld bank reads, wrong or late %ld; broken rules %u, refreshes %u (%.0f in 64 ms)\n", bankrd, badbank, t->c_bad, t->c_refs, t->c_refs / (clk / (double)CLK) * 0.064);
	fprintf(res, "broken rules while the ROM was loaded %u; words for the picture %u, wrong %u\n", bad_load, t->words, t->wrong);
	fprintf(res, "picture read before and after the edge of ce_pix: %ld the same, %ld not; video signals moved at other clocks %ld times\n", edge_same, edge_bad, moved);
	if (cseed) { double lo = 9, hi = 0; for (double x : lens) lo = std::min(lo, x), hi = std::max(hi, x); fprintf(res, "coin presses %d of %.3f to %.3f s, %d of them wholly in a pause; credits counted %d, taken away %d times\n", done, lo, hi, inpause, cadd, gone); fclose(cl); }
	if (rseed) { u32 b0 = t->c_bad; t->reset = 1; load(0xA0000); for (int i = 0; i < 9000; i++) tick(); fprintf(res, "resets %ld; ROM loaded again after them, broken rules in it %u\n", nrst, t->c_bad - b0); }
	fprintf(res, "banks: longest read %lld clocks, smallest reserve %lld clocks of 1/48 us%s\n", waitmax, bankrd ? reserve : 0, stress ? ", memory under stress" : "");
	fprintf(res, "pictures %ld, checksum of all %08x\n", pics, pcrc);
	fprintf(res, "syncs: %ld lines, %ld not 38 dots; %ld pictures, %ld not 3 lines; clocks of a sync inside the picture %ld; changes of position and length %ld\n", hsn, hsbad, vsn, vsbad, inpic, nmove);
	if (pseed) fprintf(res, "pauses %lld, asked for %.1f s in all\n", npause, ptime / (double)CLK);
	if (au_pl) fprintf(res, "questions answered by itself %d\n", au_answers);
	fprintf(res, "outputs:"); for (auto &x : outs) fprintf(res, " %x:%ld", x.first, x.second); fprintf(res, "\n");
	if (o.count("nvout")) { t->reset = 1; FILE *g = fopen(o["nvout"].c_str(), "wb"); for (int i = 0; i < 128; i++) { t->nv_addr = i; tick(); tick(); fputc(t->nv_dout, g); } fclose(g); }
	if (lg) fclose(lg); fclose(res); if (au) fclose(au); if (ym) fclose(ym); if (pc) fclose(pc);
	return 0;
}
