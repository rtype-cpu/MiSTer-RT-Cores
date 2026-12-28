// Runs the board and compares it with a log of MAME (mame_log.lua).
//   tb rom.bin pictures out_prefix [key=value ...]
//   mame=<folder>  log.txt, pix.gz and ram.gz of MAME: compare with them
//   script=<file>  lines "picture field value", the same file as for MAME (seen one picture later, as there)
//   dsw=<hex>  flip=1  hadj= vadj=  shot=<n,n,..> pictures to save  stats=1
//   irqo= ticko= vbo= fo=  cycles by which interrupt, plunger, blanking and script come earlier than in MAME's clock
// obj_ext: interrupts at the times of MAME 0.276 (one cycle long, 60 Hz); obj_board: those of the board
// Results go to <prefix>.txt, the first differences to <prefix>.dif
#include "Vminigolf_board.h"
#include "Vminigolf_board___024root.h"
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <fstream>
#include <map>
#include <set>
#include <sstream>
#include <string>
#include <vector>
#define B(x) r->minigolf_board__DOT__##x
typedef unsigned char u8; typedef long long ll;
#ifndef EXT
#define EXT 0
#endif
#ifndef FAST
#define FAST 0
#endif
struct Ev { char t; ll c; unsigned a, d; };
static u8 tiles[1024], spr[256];
// The picture as MAME makes it from the memory: 0 black, 1 grey, 2 white
static void line(const u8 *m, int y, u8 *o)
{
	for (int x = 0; x < 256; x++) { u8 c = m[(y >> 3) << 5 | x >> 3]; o[x] = !(tiles[(c & 127) << 3 | (y & 7)] >> (7 - (x & 7)) & 1) ? 1 : c & 128 ? 2 : 0; }
	for (int i = 0; i < 2; i++) for (int k = 0; k < 2; k++) {
		int sx = m[0x390 + 2 * i] - (k ? 15 : 7), row = y - (m[0x398 + 4 * i + 2 * k] - 16), n = m[0x399 + 4 * i + 2 * k] & 15;
		if (row >= 0 && row < 16) for (int b = 0; b < 8; b++) if (spr[n << 4 | row] >> b & 1) { int x = sx + b; if (x >= 0 && x < 256) o[x] = i ? 2 : 0; }
	}
}
int main(int argc, char **argv)
{
	if (argc < 4) return 2;
	std::map<std::string, std::string> o;
	for (int i = 4; i < argc; i++) { std::string s = argv[i]; size_t e = s.find('='); o[s.substr(0, e)] = s.substr(e + 1); }
	auto num = [&](const char *k, ll d, int base = 10) { return o.count(k) ? strtoll(o[k].c_str(), 0, base) : d; };
	std::vector<u8> rom(0x4600); FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) return 2; fclose(f);
	memcpy(tiles, &rom[0x4000], 1024); for (int i = 0; i < 256; i++) spr[i] = (rom[0x4400 + i] & 15) | (rom[0x4500 + i] & 15) << 4;
	long frames = atol(argv[2]); std::string p = argv[3]; bool cmp = o.count("mame"), flip = num("flip", 0);
	std::ifstream ml; FILE *mp = 0, *mr = 0;
	if (cmp) { ml.open(o["mame"] + "/log.txt"); mp = popen(("gzip -dc " + o["mame"] + "/pix.gz").c_str(), "r"); mr = popen(("gzip -dc " + o["mame"] + "/ram.gz").c_str(), "r"); if (!ml || !mp || !mr) return 2; }
	enum { COIN1, COIN2, SLAM, SERVICE, START, COURSE, PULL, DIAL, NF };
	std::map<std::string, int> fld = {{"Coin_1",COIN1},{"Coin_2",COIN2},{"Tilt",SLAM},{"Service_Mode",SERVICE},{"1_Player_Start",START},{"Course_Select",COURSE},{"P1_Button_1",PULL},{"Dial",DIAL}};
	std::multimap<long, std::pair<int,int>> sc; std::map<std::string,int> presses;
	if (o.count("script")) { std::ifstream s(o["script"]); std::string l; while (std::getline(s, l)) { std::istringstream q(l); long fr; std::string n; int v; if (q >> fr >> n >> v) { if (!fld.count(n)) return 3; sc.insert({fr, {fld[n], v}}); if (v && fr < frames) presses[n]++; } } }
	std::set<long> shots; { std::istringstream q(o["shot"]); std::string s; while (std::getline(q, s, ',')) shots.insert(atol(s.c_str())); }
	auto *t = new Vminigolf_board; auto *r = t->rootp; int val[NF] = {0}, imp[2] = {0}; bool svc = false;
	auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	auto drive = [&]() { t->coin = EXT ? (imp[0] > 0) | (imp[1] > 0) << 1 : (val[COIN1] != 0) | (val[COIN2] != 0) << 1; t->slam = val[SLAM] != 0; t->service = svc; t->start = val[START] != 0; t->course = val[COURSE] != 0; t->pull = val[PULL] != 0; t->dial = val[DIAL]; };
	t->dsw = num("dsw", 0x40, 16); t->flip = flip; t->h_adj = num("hadj", 0) & 15; t->v_adj = num("vadj", 0) & 15; t->pause = 0; t->reset = 1; t->x_vblank = 1; drive();
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); } t->rom_wr = 0;
	auto &ram = B(ram__DOT__mem); for (int i = 0; i < 1024; i++) ram[i] = 0;
	{ long s = num("fill", -1); if (s >= 0) for (int i = 0; i < 1024; i++) { s = (s * 1103515245L + 12345) & 0x7fffffff; ram[i] = (s >> 16) & 255; } }   // fill=<seed>: random contents at power-on
	FILE *rd = o.count("dump") ? fopen((p + ".ram").c_str(), "wb") : 0;   // dump=1: the RAM at every picture
	tick(); t->reset = 0;
	// MAME starts at the beginning of the border below the picture
	B(h) = EXT ? 0 : 32; B(v) = 224;   // the board sees its interrupt 4 cycles later than MAME B(sub) = 0; t->eval();

	FILE *res = fopen((p + ".txt").c_str(), "w"), *dif = fopen((p + ".dif").c_str(), "w");
	const double CPF = EXT ? 12600.0 : 48.0 * 262; const ll irqo = num("irqo", 3), ticko = num("ticko", 4), vbo = num("vbo", 0), fc = num("fc", 1), fo = num("fo", 0);
	ll cyc = 0, nw = 0, wbad = 0, extra = 0, cbad = 0, dcyc = 0, ios[128] = {0}, wdmax = 0, wdlast = 0, lampn[256] = {0}, snd[256] = {0}, tune = 0; bool dset = false;
	std::vector<ll> lastw(1024, -99); long atonce = 0;   // RAM differences in bytes that are being written in the very cycles of MAME's snapshot
	long fr = 0, mframe = 0, rambad = 0, ramst = 0, ramok = 0, picok = 0, picbad = 0, ndif = 0, sfr = 0, lok = 0, lbad = 0, lskip = 0, badsize = 0, d6 = 0; int d6o = 0;
	std::vector<u8> img, mpix(256 * 224 * 4), mram(1024), want(256 * 224), l1(256);
	auto note = [&](const char *fmt, auto... a) { if (ndif++ < 300) fprintf(dif, fmt, a...); };
	Ev ev; bool have = false, eof = !cmp;
	auto next = [&]() { have = false; std::string l; while (!eof) { if (!std::getline(ml, l)) { eof = true; break; } char c; unsigned a = 0, d = 0; ll cy; int n = sscanf(l.c_str(), "%c %lld %x %x", &c, &cy, &a, &d); if (n < 2 || c == 'D') continue; ev = {c, cy, a, d}; have = true; break; } };
	ll tr0 = num("trace", 0), tr1 = tr0 ? tr0 + num("tracelen", 5000) : 0; FILE *trf = tr0 ? fopen((p + ".trace").c_str(), "w") : 0;   // trace=<cycle> tracelen=<cycles>
	next(); bool pp = false; double trel = 0, tpush = 0;   // plunger: MAME's own formula
	auto applyscript = [&](long k) {
		for (int i = 0; i < 2; i++) if (imp[i]) imp[i]--;
		auto qd = sc.equal_range(k + 1); for (auto i = qd.first; i != qd.second; ++i) if (i->second.first == DIAL) val[DIAL] = i->second.second;   // MAME takes the dial at once
		qd = sc.equal_range(k - 1); for (auto i = qd.first; i != qd.second; ++i) if (i->second.first == SERVICE && i->second.second) svc = !svc;   // and this switch a picture later
		auto q = sc.equal_range(k); for (auto i = q.first; i != q.second; ++i) { int n = i->second.first, v = i->second.second; if (n == DIAL || n == SERVICE) continue; if (n < 2 && v && !val[n]) imp[n] = 1; val[n] = v; } drive(); };
	auto save = [&](const std::vector<u8> &im) { FILE *g = fopen((p + "_" + std::to_string(fr) + ".pgm").c_str(), "wb"); fprintf(g, "P5\n224 256\n255\n"); for (int y = 0; y < 256; y++) for (int x = 0; x < 224; x++) fputc(im[x * 256 + 255 - y] == 0 ? 0 : im[x * 256 + 255 - y] == 1 ? 128 : 255, g); fclose(g); };
	auto mameframe = [&]() {
		if (fread(mpix.data(), 1, mpix.size(), mp) != mpix.size() || fread(mram.data(), 1, 1024, mr) != 1024) { eof = true; have = false; return; }
		long b = 0, st = 0; std::vector<u8> snap(1024); for (int i = 0; i < 1024; i++) snap[i] = ram[i];
		for (int i = 0; i < 1024; i++) if (ram[i] != mram[i]) { if (cyc - lastw[i] <= 3) { atonce++; snap[i] = mram[i]; continue; } i >= 0x3f0 ? st++ : b++; note("ram picture %ld address %04x ours %02x mame %02x\n", mframe, i + 0x800, ram[i], mram[i]); }
		b ? rambad++ : st ? ramst++ : ramok++; b = 0;
		if (mframe > 1) for (int i = 0; i < 256 * 224; i++) { int c = mpix[i * 4]; if (c != (want[i] == 0 ? 0 : want[i] == 1 ? 128 : 255)) { if (!b++) note("colour picture %ld x %d y %d ours %d mame %02x\n", mframe, i & 255, i >> 8, want[i], c); } }
		b ? picbad++ : picok++; mframe++; for (int y = 0; y < 224; y++) line(&snap[0], y, &want[y * 256]);
	};
	ll clk = 0, hs0 = 0, hspmin = 1e9, hspmax = 0, vs0 = 0, vspmin = 1e9, vspmax = 0, hsw = 0, vsw = 0, hsn = 0; bool phs = 0, pvs = 0, pvb = 1, phb = 1; long dots = 0, vlines = 0, maxd = 0, lastlines = 0; bool lwr = false, lval = false; int wl = 0;
	while (fr < frames) {
		if (B(ce_cpu)) {
			while (have && ev.t == 'F' && ev.c + fc <= cyc) { mameframe(); if (!have) break; next(); }
			if (EXT) {
				auto at = [&](ll c) { double pos = fmod((double)(c + 4 * CPF), CPF) / CPF * 262; double q = fmod(pos + 224 - 16 + 262, 262); double pl = 262 / CPF; // time of a 32-line timer within the cycle before c
					return fmod(q, 32) < pl && q < 262 - 38 + 32; };
				t->x_irq = at(cyc + irqo); t->x_tick = at(cyc + ticko); double e = fmod((double)(cyc + vbo), CPF); t->x_vblank = e < CPF * 38 / 262;
				if (t->x_tick) { ll c = cyc + ticko; double q = fmod(fmod((double)(c + 4 * CPF), CPF) / CPF * 262 + 224 - 16 + 262, 262), T = c - fmod(q, 32) * CPF / 262; if (pp && !t->pull) trel = T; if (!pp && t->pull) tpush = T; pp = t->pull; }
				double w = (cyc - trel) / 756000 * ((trel - tpush) / 756000 + 0.2); t->x_bar = (w >= 0 && w <= 0.001) | (w >= 0.006 && w <= 0.007) << 1; t->eval();
			}
			if (std::floor((cyc + fo) / CPF) != std::floor((cyc + fo - 1) / CPF) && cyc) applyscript(sfr++ - 1), t->eval();
			unsigned a = B(a); bool we = B(cpu_we); u8 d = B(cpu_do);
			if (we && (a & 0x3c00) == 0x800) lastw[a & 1023] = cyc; if (we && (a & 0x3e80) == 0x80) lastw[(a & 0x7f) | 0x380] = cyc;
			if (we && ((a & 0x3c00) == 0x800 || (a & 0x3e80) == 0x80)) lwr = true;
			if (cyc >= tr0 && cyc < tr1) fprintf(trf, "%lld %04x %s%02x%s\n", cyc, a, we ? "W " : "", we ? d : B(cpu_di), B(cpu_sync) ? " *" : "");
			if (we && a < 0x80) {
				nw++; ios[a]++; if (a == 0x44) { if (cyc - wdlast > wdmax) wdmax = cyc - wdlast; wdlast = cyc; } if (a == 0x42) lampn[d]++; if (a == 0x24) snd[d]++; if (a == 0x68 || a == 0x69) tune++;
				if (cmp) {
					if (have && ev.t == 'F' && ev.c - cyc <= 1) { mameframe(); if (have) next(); }   // MAME logs them in either order
					if (!have) extra++;
					else {
						if (ev.t != 'W' || ev.a != a || ev.d != d) { wbad++; note("write cycle %lld ours %04x %02x mame %c %lld %04x %02x\n", cyc, a, d, ev.t, ev.c, ev.a, ev.d); }
						ll dd = ev.c - cyc; if (!dset || dd != dcyc) { if (dset) { cbad++; note("cycle difference %lld -> %lld at %lld picture %ld\n", dcyc, dd, cyc, mframe); } dcyc = dd; dset = true; }
						next();
					}
				}
			}
			if (ram[0x3d6] != d6o) { d6++; d6o = ram[0x3d6]; }
			cyc++;
		}
		bool ce = t->ce_pix;
		if (!FAST && ce && B(h) == 340) { int v = B(v) == 261 ? 0 : B(v) + 1; lval = v < 224; if (lval) { line(&ram[0], flip ? 223 - v : v, l1.data()); wl = v; } lwr = false; }
		tick(); clk++;
		if (!ce) continue;
		if (t->hsync && !phs) { ll q = clk - hs0; if (++hsn > 2) { if (q < hspmin) hspmin = q; if (q > hspmax) hspmax = q; } hs0 = clk; }
		if (!t->hsync && phs) hsw = clk - hs0;
		if (t->vsync && !pvs) { ll q = clk - vs0; if (vs0) { if (q < vspmin) vspmin = q; if (q > vspmax) vspmax = q; } vs0 = clk; } if (!t->vsync && pvs) vsw = clk - vs0; phs = t->hsync; pvs = t->vsync;
		if (FAST) dots = 0; else if (!t->hblank && !t->vblank) { img.push_back(t->color); dots++; }
		if (t->hblank && dots) {
			vlines++; maxd = dots; dots = 0;
			if (lval && img.size() == size_t(wl + 1) * 256) { bool ok = true; for (int x = 0; x < 256; x++) if (img[wl * 256 + x] != l1[flip ? 255 - x : x]) { ok = false; if (!lwr) note("beam picture %ld x %d y %d ours %d want %d\n", fr, x, wl, img[wl * 256 + x], l1[flip ? 255 - x : x]); break; } ok ? lok++ : lwr ? lskip++ : lbad++; }
		}
		if (t->vblank && !pvb) {
			if (rd) fwrite(&ram[0], 1, 1024, rd);
			lastlines = vlines; vlines = 0;
			if (img.size() == 256 * 224) { if (shots.count(fr)) save(img); } else if (fr > 1 && !FAST) badsize++;
			img.clear(); fr++; if (cmp && eof) break;
		}
		pvb = t->vblank;
	}
	const double CLK = 6048000.0 * 3 / (FAST ? 8 : 1);
	fprintf(res, "pictures %ld  seconds %.1f  cycles %lld  switches %02x flip %d  game ticks %ld\n", fr, clk / CLK, cyc, t->dsw, flip, d6);
	fprintf(res, "hsync %.4f kHz (%lld..%lld clocks), %.2f us wide  vsync %.4f Hz (%lld..%lld clocks), %.2f lines wide  visible %ld x %ld, wrong size %ld\n", CLK / 1000 / hspmax, hspmin, hspmax, hsw * 1e6 / CLK, CLK / vspmax, vspmin, vspmax, vsw / (double)hspmax, maxd, lastlines, badsize);
	if (cmp) {
		fprintf(res, "writes to 0000-007F %lld: different %lld, not in MAME %lld; cycle difference changes %lld (last %lld)\n", nw, wbad, extra, cbad, dcyc);
		fprintf(res, "RAM at each picture: equal %ld, only the stack differs %ld, different %ld;  picture made from it: equal %ld, different %ld;  bytes being written during the snapshot %ld\n", ramok, ramst, rambad, picok, picbad, atonce);
	}
	fprintf(res, "beam: lines as the memory says %ld, written meanwhile %ld, wrong %ld\npresses:", lok, lskip, lbad); for (auto &x : presses) fprintf(res, " %s:%d", x.first.c_str(), x.second);
	fprintf(res, "\nwrites:"); for (int i = 0; i < 128; i++) if (ios[i]) fprintf(res, " %02x:%lld", i, ios[i]); fprintf(res, "\nsound 0024:"); for (int i = 0; i < 256; i++) if (snd[i]) fprintf(res, " %02x:%lld", i, snd[i]);
	fprintf(res, "  loudspeaker %lld  longest time without watchdog %.1f ms\nlamps:", tune, wdmax / 756.0); for (int i = 0; i < 256; i++) if (lampn[i]) fprintf(res, " %02x:%lld", i, lampn[i]); fprintf(res, "\n");
	fclose(res); fclose(dif); return 0;
}
