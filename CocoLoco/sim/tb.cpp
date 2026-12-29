// Runs the board and compares it with a log of MAME (mame_log.lua).
//   tb rom.bin frames out_prefix [key=value ...]
//   mame=<folder>  log.txt, pix.gz and ram.gz of MAME: compare with them (obj_mame)
//   script=<file>  lines "picture field value", the same file as for MAME (seen one picture later, as there)
//   dsw1=<hex> dsw2=<hex>  flip=1  rate=<0..2> (1, the board, if not given)  two=1 (board 112-025)  zp=1 (saves page 0 at each picture)  shot=<n,n,..> pictures to save  wav=1
//   off=<n>  cycles MAME is ahead at the start
// Results go to <prefix>.txt, the first differences to <prefix>.dif
#include "Vcocoloco_board.h"
#include "Vcocoloco_board___024root.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <fstream>
#include <map>
#include <set>
#include <sstream>
#include <string>
#include <vector>
#define B(x) r->cocoloco_board__DOT__##x
typedef unsigned char u8; typedef long long ll;
static const unsigned PAL[8] = {0xffff00,0x00ff00,0x007fff,0xaaff55,0xff7f00,0x00ffff,0xff0000,0xffffff};
static const ll CLK = 5000000LL * DOT;    // clocks per second
struct Ev { char t; ll c; unsigned a, d; };
int main(int argc, char **argv)
{
	if (argc < 4) return 2;
	std::map<std::string, std::string> o;
	for (int i = 4; i < argc; i++) { std::string s = argv[i]; size_t e = s.find('='); o[s.substr(0, e)] = s.substr(e + 1); }
	auto num = [&](const char *k, ll d, int base = 10) { return o.count(k) ? strtoll(o[k].c_str(), 0, base) : d; };
	std::vector<u8> rom(12288); FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, 12288, f) != 12288) return 2; fclose(f);
	long frames = atol(argv[2]); std::string p = argv[3]; bool cmp = o.count("mame"), flip = num("flip", 0); ll off = num("off", 0);
	std::ifstream ml; FILE *mp = 0, *mr = 0;
	if (cmp) { ml.open(o["mame"] + "/log.txt"); mp = popen(("gzip -dc " + o["mame"] + "/pix.gz").c_str(), "r"); mr = popen(("gzip -dc " + o["mame"] + "/ram.gz").c_str(), "r"); if (!ml || !mp || !mr) return 2; }
	std::map<std::string, int> fld = {{"Coin_1",1},{"1_Player_Start",2},{"Select_/_Speed-Up_Button",4},{"P1_Left",8},{"P1_Right",16},{"P1_Down",32},{"P1_Up",64},{"Coin_25",3},{"P2_Left",128},{"P2_Right",256},{"P2_Down",512},{"P2_Up",1024}}; bool own2 = false;
	std::multimap<long, std::pair<int,int>> sc; std::map<std::string,int> presses;
	if (o.count("script")) { std::ifstream s(o["script"]); std::string l; while (std::getline(s, l)) { std::istringstream q(l); long fr; std::string n; int v; if (q >> fr >> n >> v) { if (n.rfind("poke_", 0) == 0) { sc.insert({fr, {-(int)strtol(n.c_str() + 5, 0, 16) - 1, v}}); continue; } if (n.rfind("P2_", 0) == 0) own2 = true; if (!fld.count(n)) return 3; sc.insert({fr, {fld[n], v}}); if (v && fr < frames) presses[n]++; } } }
	std::set<long> shots; { std::istringstream q(o["shot"]); std::string s; while (std::getline(q, s, ',')) shots.insert(atol(s.c_str())); }
	auto *t = new Vcocoloco_board; auto *r = t->rootp; int port = 0;
	auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	auto drive = [&]() { t->buttons = port & 7; t->stick1 = t->stick2 = (port >> 6 & 1) << 3 | (port >> 5 & 1) << 2 | (port >> 4 & 1) << 1 | (port >> 3 & 1); if (own2) t->stick2 = port >> 7 & 15; };
	t->dsw1 = num("dsw1", 0xf0, 16); t->dsw2 = num("dsw2", 0x10, 16); t->two_sticks = num("two", 0); t->rate = num("rate", 1); t->flip = flip; t->h_adj = num("hadj", 0) & 15; t->v_adj = num("vadj", 0) & 15; t->pause = 0; t->shorter = 0; t->reset = 1; drive();
	for (int i = 0; i < 12288; i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); } t->rom_wr = 0; t->reset = 0;
	while (B(clearing)) tick();
	// MAME starts at the beginning of the border below the picture
	B(gh) = 0; B(gv) = 256; B(h) = 0; B(v) = 256; B(sub) = 0; B(phase) = 0; t->eval();

	FILE *res = fopen((p + ".txt").c_str(), "w"), *dif = fopen((p + ".dif").c_str(), "w"), *zp = num("zp", 0) ? fopen((p + ".zp").c_str(), "wb") : 0, *au = num("wav", 0) ? fopen((p + ".s16").c_str(), "wb") : 0;
	auto &ram = B(ram__DOT__mem); auto &col = B(col__DOT__mem);
	ll cyc = off, clk = 0, at = 0, nw = 0, wbad = 0, extra = 0, cbad = 0, dcyc = 0, ops = 0, oddpen = 0; bool dset = false; ll badop[256] = {0}, pens[16] = {0}, outs[256] = {0};
	long fr = 0, mframe = 0, rambad = 0, ramst = 0, ramok = 0, picok = 0, picbad = 0, beamcells = 0, beamdiff = 0, beamnone = 0, beamunex = 0, badsize = 0, ndif = 0, sfr = 0;
	std::vector<ll> lastw(0x4000, -1); std::vector<u8> img, mpix(256 * 256 * 4), mram(0x4000), prevm(65536), curm(65536), shown; bool haveprev = false; ll fprev = 0;
	auto note = [&](const char *fmt, auto... a) { if (ndif++ < 300) fprintf(dif, fmt, a...); };
	Ev ev; bool have = false, eof = !cmp;
	auto next = [&]() { have = false; std::string l; while (!eof) { if (!std::getline(ml, l)) { eof = true; break; } char c; unsigned a = 0, d = 0; ll cy; int n = sscanf(l.c_str(), "%c %lld %x %x", &c, &cy, &a, &d); if (n < 2) continue; ev = {c, cy, a, d}; have = true; break; } };
	ll tr = num("trace", 0);    // prints 60 cycles from here
	next(); ll lead = num("lead", 2); bool early = false;    
	// The coin interrupt acts this many cycles before the input changes. MAME looks at the interrupt after the first
	// byte of an instruction is read, this processor (as the real one) before that: 2 cycles give the same instruction.
	auto coinat = [&](long k) { auto q = sc.equal_range(k); for (auto i = q.first; i != q.second; ++i) if (i->second.first > 0 && (i->second.first & 1) && i->second.second) return true; return false; };
	auto applyscript = [&](long k) { auto q = sc.equal_range(k); for (auto i = q.first; i != q.second; ++i) { if (i->second.first < 0) ram[-i->second.first - 1] = i->second.second; else if (i->second.second) port |= i->second.first; else port &= ~i->second.first; } drive(); };
	auto same = [](const u8 *s, const u8 *m) { for (int i = 0; i < 8; i++) if ((s[i] & 8 ? s[i] : 0) != m[i]) return false; return true; };
	auto mameframe = [&]() {
		if (fread(mpix.data(), 1, mpix.size(), mp) != mpix.size() || fread(mram.data(), 1, 0x4000, mr) != 0x4000) { eof = true; have = false; return; }
		long b = 0, st = 0; for (int i = 0; i < 0x4000; i++) if (ram[i] != mram[i]) { (i >> 8) == 1 ? st++ : b++; note("ram picture %ld address %04x ours %02x mame %02x\n", mframe, i, ram[i], mram[i]); }
		if (zp) for (int i = 0; i < 256; i++) fputc(ram[i], zp);    // page 0 at each picture
		b ? rambad++ : st ? ramst++ : ramok++;
		// MAME hands out the picture it made at the end of the picture before, from the memory of that moment
		b = 0; if (haveprev) for (int y = 1; y < 256; y++) for (int x = 0; x < 256; x++) {
			int i = (y * 256 + x) * 4; unsigned c = mpix[i] | mpix[i+1] << 8 | mpix[i+2] << 16; u8 q = curm[y * 256 + x]; unsigned w = q ? PAL[q & 7] : 0;
			if (w != c) { b++; note("colour picture %ld x %d y %d ours %06x mame %06x\n", mframe, x, y, w, c); }
		}
		if (haveprev) b ? picbad++ : picok++;
		prevm.swap(curm);
		for (int y = 1; y < 256; y++) for (int x = 0; x < 256; x++) { int ad = (x >> 3) << 8 | (256 - y); curm[y * 256 + x] = (ram[0x2000 + ad] >> (x & 7) & 1) ? 8 | col[ad] : 0; }
		// What our beam drew since the last one: each cell of 8 dots is in MAME's picture before or after,
		// or was written more than once in between
		if (haveprev && shown.size() == 65536) for (int y = 0; y < 255; y++) for (int x = 0; x < 256; x += 8) {
			u8 *s = &shown[y * 256 + x]; beamcells++; if (same(s, &curm[(y + 1) * 256 + x])) continue;
			beamdiff++; if (same(s, &prevm[(y + 1) * 256 + x])) continue;
			beamnone++; int ad = 0x2000 | x << 5 | (255 - y); if (lastw[ad] < fprev) { beamunex++; note("beam picture %ld x %d y %d\n", mframe, x, y); }
		}
		haveprev = true; fprev = ev.c; mframe++;
	};
	auto save = [&]() { FILE *g = fopen((p + "_" + std::to_string(fr) + ".ppm").c_str(), "wb"); fprintf(g, "P6\n256 256\n255\n"); for (int y = 0; y < 256; y++) for (int x = 0; x < 256; x++) { u8 k = img[(255 - x) * 256 + y]; unsigned c = k & 8 ? PAL[k & 7] : 0; u8 b[3] = {(u8)(c >> 16), (u8)(c >> 8), (u8)c}; fwrite(b, 1, 3, g); } fclose(g); };
	ll hs0 = 0, hsp = 0, vs0 = 0, vsp = 0; bool phs = 0, pvs = 0, pvb = 1, phb = 1; long dots = 0, maxd = 0, vlines = 0, lastlines = 0; bool pgvb = 1; long gfr = 0; ll hsw = 0, vsw = 0, hfront = 0, hbs = 0;
	while (fr < frames) {
		if (B(ce_cycle)) {
			while (have && ev.t == 'F' && ev.c <= cyc) { mameframe(); applyscript(sfr++ - 1); if (early) B(cpu__DOT__nmi_old) = 0; early = false; if (!have) break; next(); }
			if (lead && !early && have && ev.t == 'F' && ev.c <= cyc + lead && coinat(sfr - 1)) { B(cpu__DOT__nmi_req) = 1; early = true; }
			unsigned a = B(a); bool we = B(cpu_we); u8 d = B(cpu_do);
			if (we && a < 0x4000) lastw[a] = cyc;
			if (B(cpu_sync) && !B(cpu__DOT__poll)) { ops++; u8 q = B(cpu_di); if ((q & 3) == 3 || (q & 0x1f) == 0x12 || ((q & 0x1f) == 2 && q != 0xa2) || (q & 0x9f) == 0x04 || q == 0x0c || (q & 0x1f) == 0x14 && q != 0x94 && q != 0xb4 || (q & 0x1f) == 0x1c && q != 0xbc || q == 0x80 || q == 0x89 || q == 0x9e || (q & 0x1f) == 0x1a && q != 0x9a && q != 0xba) badop[q]++; }
			if (we && ((a & 0xf000) == 0x6000 || (a & 0xf000) == 0x8000)) {
				nw++; if (a == 0x8003) { pens[d & 15]++; if (d & 1) oddpen++; } if (a == 0x8005) outs[d]++;
				if (cmp) {
					if (!have) extra++;
					else {
						if (ev.t != 'W' || ev.a != a || ev.d != d) { wbad++; note("write cycle %lld ours %04x %02x mame %c %lld %04x %02x\n", cyc, a, d, ev.t, ev.c, ev.a, ev.d); }
						ll dd = ev.c - cyc; if (!dset || dd != dcyc) { if (dset) { cbad++; note("cycle difference %lld -> %lld at %lld picture %ld\n", dcyc, dd, cyc, mframe); } dcyc = dd; dset = true; }
						next();
					}
				}
			}
			if (tr && cyc >= tr && cyc < tr + 60) printf("%lld %04x %02x %c%c nmi %d poll %d\n", cyc, a, we ? d : B(cpu_di), B(cpu_sync) ? 'S' : ' ', we ? 'W' : 'R', t->buttons & 1, B(cpu__DOT__poll));
			cyc++;
		}
		bool ce = t->ce_pix; tick(); clk++;
		if (au && (at += 48000) >= CLK) { at -= CLK; short s = t->audio; fwrite(&s, 2, 1, au); }
		if (!ce) continue;
		if (!cmp && B(gv) == 256 && B(gh) == 0) applyscript(gfr++);
		if (t->hblank && !phb) hbs = clk; phb = t->hblank;
		if (t->hsync && !phs) { hsp = clk - hs0; hs0 = clk; hfront = clk - hbs; } if (!t->hsync && phs) hsw = clk - hs0; if (t->vsync && !pvs) { vsp = clk - vs0; vs0 = clk; } if (!t->vsync && pvs) vsw = clk - vs0; phs = t->hsync; pvs = t->vsync;
		if (!t->hblank && !t->vblank) { img.push_back(t->color); dots++; }
		if (t->hblank && dots) { vlines++; maxd = dots; dots = 0; }
		if (t->vblank && !pvb) {
			lastlines = vlines; vlines = 0;
			if (img.size() == 65536) { if (flip) img = std::vector<u8>(img.rbegin(), img.rend()); if (shots.count(fr)) save(); shown = img; }
			else if (fr > 1) badsize++;
			img.clear(); fr++; if (fr % 1000 == 0) { printf("%s %ld\n", p.c_str(), fr); fflush(stdout); }
			if (cmp && eof) break;
		}
		pvb = t->vblank;
	}
	fprintf(res, "pictures %ld  seconds %.1f  cycles %lld  switches %02x %02x  rate %d flip %d\n", fr, clk / (double)CLK, cyc - off, t->dsw1, t->dsw2, t->rate, flip);
	fprintf(res, "hsync %.4f kHz, %.2f us wide, %.2f us after the picture  vsync %.4f Hz, %.2f lines wide  visible %ld x %ld\n", CLK / 1000.0 / hsp, hsw * 1e6 / CLK, hfront * 1e6 / CLK, (double)CLK / vsp, hsw ? vsw / (double)hsp : 0, maxd, lastlines);
	if (cmp) {
		fprintf(res, "writes to chips %lld: different %lld, not in MAME %lld; cycle difference changes %lld (last %lld)\n", nw, wbad, extra, cbad, dcyc);
		fprintf(res, "RAM at each picture: equal %ld, only the stack differs %ld, different %ld;  picture made from it: equal %ld, different %ld\n", ramok, ramst, rambad, picok, picbad);
		fprintf(res, "beam: cells %ld, not as MAME's picture after %ld, nor before %ld, of these not written meanwhile %ld\n", beamcells, beamdiff, beamnone, beamunex);
	}
	fprintf(res, "pictures of a wrong size %ld\npresses:", badsize); for (auto &x : presses) fprintf(res, " %s:%d", x.first.c_str(), x.second);
	fprintf(res, "\npens:"); for (int i = 0; i < 16; i++) if (pens[i]) fprintf(res, " %x:%lld", i, pens[i]); fprintf(res, "  8005:"); for (int i = 0; i < 256; i++) if (outs[i]) fprintf(res, " %02x:%lld", i, outs[i]);
	fprintf(res, "\ninstructions %lld, undocumented:", ops); for (int i = 0; i < 256; i++) if (badop[i]) fprintf(res, " %02x:%lld", i, badop[i]); fprintf(res, "\n");
	fclose(res); fclose(dif); if (zp) fclose(zp); if (au) fclose(au); return 0;
}
