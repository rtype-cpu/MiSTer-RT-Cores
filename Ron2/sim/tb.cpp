// Runs the board, alone or against a log of MAME (mame_log.lua)
//   tb rom.bin frames out_prefix [key=value ...]
//   mame=<folder>   compare with it, frame as in MAME        script=<file>  "frame port mask 0|1", the same file as for MAME
//   reads=1         the n-th read of a port gets what MAME's program got at its n-th read
//   dsw=<hex>  fast=<0|1>  turn=1  hadj= vadj=  mark1= mark2=  shot=<n,n,..|every:n>  maz=1 also MAME's  wav=1  as=<0|1> timing of MAME
// Results go to <prefix>.txt, the first differences to <prefix>.dif
#include "Vron2_board.h"
#include "Vron2_board___024root.h"
#include <algorithm>
#include <cstdio>
#include <cstdlib>
#include <cstdarg>
#include <deque>
#include <fstream>
#include <map>
#include <set>
#include <sstream>
#include <string>
#include <vector>
#define B(x) r->ron2_board__DOT__##x
typedef unsigned char u8; typedef long long ll;
struct Ev { ll c; unsigned a, d, pc; };
int main(int argc, char **argv)
{
	if (argc < 4) return 2;
	std::map<std::string, std::string> o;
	for (int i = 4; i < argc; i++) { std::string s = argv[i]; size_t e = s.find('='); o[s.substr(0, e)] = s.substr(e + 1); }
	auto num = [&](const char *k, ll d, int base = 10) { return o.count(k) ? strtoll(o[k].c_str(), 0, base) : d; };
	std::vector<u8> rom(0x8220); FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) return 2; fclose(f);
	long frames = atol(argv[2]); std::string p = argv[3]; bool cmp = o.count("mame"), as = num("as", cmp), give = num("reads", 0);
	std::deque<Ev> mm; long mf = 0; FILE *mp = 0, *mr = 0, *ma = 0; std::vector<u8> rd; size_t rp = 0; long rbad = 0; const long pev = num("pix", 1);
	if (cmp) {
		std::ifstream l(o["mame"] + "/log.txt"); std::string s; if (!l) return 2;
		while (std::getline(l, s)) { ll c; unsigned a, d, pc; if (s[0] == 'F') { mf++; continue; } if (sscanf(s.c_str(), "m %lld %x %x %x", &c, &a, &d, &pc) == 4) mm.push_back({c, a, d, pc}); }
		if (pev) mp = popen(("gzip -dc " + o["mame"] + "/pix.gz").c_str(), "r");
		mr = popen(("gzip -dc " + o["mame"] + "/ram.gz").c_str(), "r"); ma = fopen((o["mame"] + "/ay.bin").c_str(), "rb");
		FILE *g = fopen((o["mame"] + "/reads.bin").c_str(), "rb"); int c; while (g && (c = fgetc(g)) != EOF) rd.push_back(c); if (g) fclose(g);
	}
	size_t nmm = mm.size();
	// An interrupt that comes in the very clock in which an instruction ends is taken there by MAME after some instructions and
	// one later after others. So each interrupt is given at the clock where MAME took it, which its first port write shows
	std::map<long, int> nmi; const ll MF = 320 * 264 * 3; for (auto &e : mm) if (e.a == 10 && e.d == 0 && e.pc == 0x56) nmi[e.c / MF] = 1 + (e.c % MF - 275) / 4;
	struct S { std::string p; unsigned k; int v; }; std::multimap<long, S> sc;
	if (o.count("script")) { std::ifstream s(o["script"]); if (!s) return 2; std::string l; while (std::getline(s, l)) { std::istringstream q(l); long fr; std::string n; unsigned k; int v; if (q >> fr >> n >> std::hex >> k >> v) sc.insert({fr, {n, k, v}}); } }
	std::set<long> shots; long every = 0; { std::string s = o["shot"]; if (s.rfind("every:", 0) == 0) every = atol(s.c_str() + 6); else { std::istringstream q(s); while (std::getline(q, s, ',')) shots.insert(atol(s.c_str())); } }
	auto *t = new Vron2_board; auto *r = t->rootp;
	auto tick = [&]() { bool c = t->cpu_step, s = t->snd_step; 
		t->clk = 0; t->cpu_clk = 0; t->snd_clk = 0; t->eval();
		t->clk = 1; t->cpu_clk = c; t->snd_clk = s; t->eval();
	 };
	bool turn = num("turn", 0); unsigned dsw = num("dsw", 0xFF, 16);
	t->as_mame = as; t->mame_late = num("late", 1); t->fast = num("fast", as); t->turn = turn; t->h_adj = num("hadj", 0) & 15; t->v_adj = num("vadj", 0) & 15; t->pause = 0; t->reset = 1; t->pitch = num("pitch", 0);
	t->mark1 = num("mark1", 15); t->mark2 = num("mark2", 15); t->dsw = dsw; t->give = 0;
	unsigned pan[2] = {0, 0}; bool coin = 0;
	// place of each key: port PLp_1..8, mask -> bit of the panel
	auto keybit = [](int pl, int row, unsigned m) -> int {
		int c = row & 3;
		if (pl == 0) { if (row < 4) return m == 1 ? c : m == 2 ? 4 + c : m == 0x10 ? 8 + c : (c == 0 ? 12 : c == 1 ? 13 : c == 2 ? 15 : 14); if (c == 3) return 20; if (m == 1) return 16 + c; return c == 0 ? 21 : c == 1 ? 22 : 19; }
		if (row < 4) return m == 1 ? c : m == 2 ? 4 + c : 8 + c; if (m == 1) return c == 0 ? 12 : c == 1 ? 13 : c == 2 ? 15 : 14; if (c == 3) return 20; if (m == 0x10) return 16 + c; return 19; };
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); } t->rom_wr = 0; for (int i = 0; i < 9000; i++) tick();
	B(timing__DOT__h) = num("h0", as ? 2 : 0); B(timing__DOT__v) = as ? 240 : 224; B(pdiv) = num("p0", 0); B(cdiv) = num("c0", 0); B(half) = 0; t->reset = 0;
	const u8 *bank[4] = {&B(upper__DOT__mem)[0], &B(ram__DOT__mem)[0], &B(lower__DOT__mem)[0], &B(ram__DOT__mem)[1024]};
	auto &regs = B(sound__DOT__ay__DOT__u_jt49__DOT__regarray);
	FILE *res = fopen((p + ".txt").c_str(), "w"), *dif = fopen((p + ".dif").c_str(), "w"), *au = num("wav", 0) ? fopen((p + ".s16").c_str(), "wb") : 0, *lg = num("log", 0) ? fopen((p + ".log").c_str(), "w") : 0, *rl = num("ram", 0) ? popen(("gzip -1 > " + p + ".ram.gz").c_str(), "w") : 0;
	std::map<std::string, long> ndif; auto note = [&](const char *kind, const char *fmt, ...) { if (ndif[kind]++ < 60) { va_list v; va_start(v, fmt); fprintf(dif, "%s ", kind); vfprintf(dif, fmt, v); va_end(v); } };
	ll clk = 0, acc = 0, asum = 0, an = 0; const ll CLK = 15468480;
	long wm = 0, wmbad = 0; std::map<ll, long> hm; std::map<int, long> badat; std::map<unsigned, long> sounds; long words[4] = {0, 0, 0, 0}, wbits = 0; bool ptalk = false;
	long fr = 0, ramok = 0, rambad = 0, clip = 0, ayok = 0, aybad = 0, picok = 0, picbad = 0, worst = 0, badsize = 0; ll dotsbad = 0, unexp = 0; int peak = 0, low = 0;
	const int N = 256 * 224; std::vector<unsigned> img, col, shown, shown1, prevm, curm(N); std::vector<u8> mraw(256 * 240 * 4), mram(4096), mine(4096); bool pend = false; long mextra = 0;
	auto apply = [&](long k) { auto q = sc.equal_range(k); for (auto i = q.first; i != q.second; ++i) { auto &s = i->second; if (s.p == "IN3") coin = s.v; else if (s.p[0] == 'N') { int w = s.p[4] - '1'; pan[w] = s.v ? pan[w] | 1u << 20 : pan[w] & ~(1u << 20); } else { int b = keybit(s.p[2] - '1', s.p[4] - '1', s.k), w = s.p[2] - '1'; pan[w] = s.v ? pan[w] | 1u << b : pan[w] & ~(1u << b); } } };
	auto ppm = [&](const std::string &n, const std::vector<unsigned> &m) { FILE *g = fopen(n.c_str(), "wb"); fprintf(g, "P6\n224 256\n255\n"); for (int y = 0; y < 256; y++) for (int x = 0; x < 224; x++) { unsigned c = m[x * 256 + 255 - y]; u8 b[3] = {(u8)(c >> 16), (u8)(c >> 8), (u8)c}; fwrite(b, 1, 3, g); } fclose(g); };
	auto mcol = [](unsigned d) { return d & 4 ? (d & 2 ? 0xFFFFFFu : 0x0000FFu) : d & 2 ? 0xFFFF00u : d & 1 ? 0xFFFFFFu : 0u; };   // MAME's colours for {4N, 4L, 4K}
	ll hs0 = 0, hsp = 0, hsw = 0, hbs = 0, hf = 0, vs0 = 0, vsp = 0, vsw = 0; bool phs = 0, pvs = 0, phb = 1, pvb = 1; long dots = 0, maxd = 0, lines = 0, lastlines = 0;
	bool started = false, ior = false;
	while (fr < frames) {
		if (B(iow)) {
			unsigned a = B(ma) & 0xff, d = B(mdo);
			if (a == 7) sounds[d]++;
			if (lg && (a == 7 || a == 0)) fprintf(lg, "%ld %x %02x\n", fr, a, d);
			if (cmp) { if (mm.empty()) note("write", "%ld %x %02x not in MAME\n", fr, a, d); else { Ev e = mm.front(); mm.pop_front(); if (e.a != a || e.d != d) { wmbad++; note("write", "%ld frame %ld ours %lld %x %02x MAME %lld %x %02x pc %04x\n", wm, fr, clk, a, d, e.c, e.a, e.d, e.pc); } else hm[clk - e.c]++; } }
			wm++;
		}
		bool rn = B(ior);
		if (rn && !ior && give) { if (rp + 1 < rd.size()) { if (rd[rp] != (B(ma) & 0xff)) rbad++; t->give_d = rd[rp + 1]; t->give = 1; rp += 2; } else t->give = 0; }
		if (rn && !ior && lg && num("rlog", 0)) fprintf(lg, "r %ld %x %02x\n", fr, B(ma) & 255, (unsigned)B(port));
		ior = rn;
		bool pe = B(picture_end);
		if (pe && cmp && num("follow", 1)) { auto q = nmi.find((clk + MF / 2) / MF); t->mame_late = q == nmi.end() ? 1 : q->second; }
		if (!started || pe) {
			long k = fr;
			for (int b = 0; b < 4; b++) std::copy(bank[b], bank[b] + 1024, mine.begin() + b * 1024);
			if (started && rl) fwrite(mine.data(), 1, 4096, rl);
			if (started && cmp && k < mf) {
				if (fread(mram.data(), 1, 4096, mr) == 4096) { long bad = 0; for (int i = 0; i < 4096; i++) if (mine[i] != mram[i]) { if (num("stack", 0) || !(i >= 0x700 && i < 0x7e0)) { bad++; badat[i]++; note("memory", "frame %ld %04x ours %02x MAME %02x\n", k, 0x8000 + i, mine[i], mram[i]); } } bad ? rambad++ : ramok++; }
				u8 q[16]; if (ma && fread(q, 1, 16, ma) == 16) { bool bad = false; for (int i = 0; i < 14; i++) { u8 mk[14] = {255,15,255,15,255,15,31,255,31,31,31,255,255,15}; if ((q[i] ^ regs[i]) & mk[i]) { bad = true; note("sound", "frame %ld register %d ours %02x MAME %02x\n", k, i, regs[i], q[i]); } } bad ? aybad++ : ayok++; }
				if (mp && k % pev == 0 && fread(mraw.data(), 1, mraw.size(), mp) == mraw.size()) {
					std::vector<unsigned> m(N); for (int i = 0; i < N; i++) m[i] = mraw[i*4] | mraw[i*4+1] << 8 | mraw[i*4+2] << 16;
					for (size_t i = N * 4; i < mraw.size(); i += 4) if (mraw[i] | mraw[i+1] | mraw[i+2]) mextra++;
					if (num("maz", 0) && (shots.count(k) || (every && k % every == 0))) ppm(p + "_m" + std::to_string(k) + ".ppm", m);
					prevm.swap(curm); curm.swap(m); pend = true;
				}
			}
			apply(started ? fr - 1 : -2);     // MAME gives an input to the program one picture later
			t->panel1 = pan[0]; t->panel2 = pan[1]; t->coin = coin;
		}
		bool ce = t->ce_pix, hb = t->hblank, vbl = t->vblank, hsy = t->hsync, vsy = t->vsync; unsigned dot = B(dot), c3 = t->rgb; tick(); clk++;
		bool tk = B(sound__DOT__talk); if (tk && !ptalk) { int w = B(sound__DOT__first) == 0 ? 0 : B(sound__DOT__first) == 0x6b ? 1 : B(sound__DOT__first) == 0x99 ? 2 : 3; words[w]++; if (lg) fprintf(lg, "%ld word %d\n", fr, w + 1); } if (tk) wbits++; ptalk = tk;
		if (ce) { short s = t->audio; peak = std::max<int>(peak, s); low = std::min<int>(low, s); clip += s == 32767 || s == -32768; }
		if (au) { asum += (short)t->audio; an++; if ((acc += 480000) >= CLK) { acc -= CLK; short s = asum / an; asum = an = 0; fwrite(&s, 2, 1, au); } }     // 480 kHz, each the mean of its time
		started = true;
		if (pe) fr++;
		if (!ce) continue;
		if (hb && !phb) hbs = clk; phb = hb;
		if (hsy && !phs) { hsp = clk - hs0; hs0 = clk; hf = clk - hbs; } if (!hsy && phs) hsw = clk - hs0;
		if (vsy && !pvs) { vsp = clk - vs0; vs0 = clk; } if (!vsy && pvs) vsw = clk - vs0; phs = hsy; pvs = vsy;
		if (!hb && !vbl) { img.push_back(mcol(dot)); col.push_back((c3 & 4 ? 0xFF0000 : 0) | (c3 & 2 ? 0xFF00 : 0) | (c3 & 1 ? 0xFF : 0)); dots++; }
		if (hb && dots) { lines++; maxd = dots; dots = 0; }
		if (vbl && !pvb) {
			lastlines = lines; lines = 0;
			if (img.size() != (size_t)N) { if (fr > 1) badsize++; }
			else {
				if (turn && num("back", 1)) { std::reverse(img.begin(), img.end()); std::reverse(col.begin(), col.end()); }
				long k = as ? fr : fr - 1;   // in MAME's frame the picture is over before the frame number changes
				if (shots.count(k) || (every && k % every == 0)) ppm(p + "_" + std::to_string(k) + ".ppm", col);
				if (cmp && pend && shown1.size() == (size_t)N) {      // MAME hands out at call k the picture before the one just ended
					long b = 0, u = 0; int fx = -1, fy = -1; for (int i = 0; i < N; i++) if (shown1[i] != curm[i]) { b++; if (fx < 0) { fx = i & 255; fy = i >> 8; } if (prevm.size() != (size_t)N || shown1[i] != prevm[i]) u++; }
					if (b) { picbad++; dotsbad += b; unexp += u; worst = std::max(worst, b); note("picture", "%ld: %ld dots differ, %ld also from the one before, first x %d y %d\n", k, b, u, fx, fy); } else picok++;
					pend = false;
				}
				shown1.swap(shown); shown = img;
			}
			img.clear(); col.clear();
			if (fr % 1000 == 0) { printf("%s %ld\n", p.c_str(), fr); fflush(stdout); }
		}
		pvb = vbl;
	}
	fprintf(res, "pictures %ld, %.1f s, switches %02x, timing %s, Z80 %s\n", fr, clk / (double)CLK, dsw, as ? "MAME" : "board", t->fast ? "3.867 MHz" : "1.934 MHz");
	fprintf(res, "line %.4f kHz, sync %.2f us, starts %.2f us after the picture; picture rate %.4f Hz, sync %.2f lines; visible %ld x %ld, wrong size %ld\n", CLK / 1000. / hsp, hsw * 1e6 / CLK, hf * 1e6 / CLK, (double)CLK / vsp, vsw / (double)hsp, maxd, lastlines, badsize);
	fprintf(res, "sound %d to %d of 32767, %ld dots at the limit; words started %ld %ld %ld %ld, %.2f s of voice; commands", low, peak, clip, words[0], words[1], words[2], words[3], wbits / (double)CLK); for (auto &x : sounds) fprintf(res, " %02x:%ld", x.first, x.second); fprintf(res, "\n");
	if (cmp) {
		std::vector<std::pair<long, ll>> q; for (auto &x : hm) q.push_back({x.second, x.first}); std::sort(q.rbegin(), q.rend()); fprintf(res, "crystal clocks later than MAME:"); for (size_t i = 0; i < q.size() && i < 10; i++) fprintf(res, " %lld:%ld", q[i].second, q[i].first); fprintf(res, "\n");
		fprintf(res, "port writes %ld of %zu, different %ld", wm, nmm, wmbad); if (!hm.empty()) fprintf(res, ", time %lld to %lld crystal clocks", hm.begin()->first, hm.rbegin()->first);
		if (give) fprintf(res, "; port reads used %zu of %zu, wrong port %ld", rp / 2, rd.size() / 2, rbad); fprintf(res, "\n");
		fprintf(res, "memory (4 KB, stacks left out) at each picture: equal %ld, different %ld;", ramok, rambad); int n = 0; for (auto &x : badat) if (n++ < 12) fprintf(res, " %04x:%ld", 0x8000 + x.first, x.second); fprintf(res, "\n");
		fprintf(res, "sound chip registers at each picture: equal %ld, different %ld\n", ayok, aybad);
		fprintf(res, "pictures: equal %ld, different %ld, worst %ld dots, all %lld dots, of these unlike the picture before too %lld; MAME has %ld dots in lines 224 to 239\n", picok, picbad, worst, dotsbad, unexp, mextra);
	}
	fclose(res); fclose(dif); if (au) fclose(au); if (lg) fclose(lg); if (rl) pclose(rl); return 0;
}
