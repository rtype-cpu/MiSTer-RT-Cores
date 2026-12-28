// Runs the board and compares it with a log of MAME (mame_log.lua).
//   tb rom.bin seconds-or-pictures out_prefix [key=value ...]
//   mame=<folder>   compare every write, the memory and the picture with that run. Writes to 0E00-0FFF,
//                   where MAME has no memory, are left out
//   script=<file>   lines "picture field value"
//   dsw=<hex> flip= small= white= tone= hadj= vadj=   options of the core
//   early=<n>       the interrupts come this many cycles earlier (3 for MAME);  shot=<n,n,..>  pictures to save;  wav=1
//   pause=<a,b,..>  pictures of the beam at which the pause goes on and off
//   hashat=<n>      a sum over all writes and their cycles until interrupt n
//   rndpos=<n>      n changes of H and V Position at random clocks; rndsize=1 also Picture Size and Flip
//   rndpause=<n>    n pauses at random clocks (with rndseed=<n>)
//   rndcoin=<n>     n coins at random clocks, each coinms=<ms,ms,..> long, one length after the other;
//                   coingap=<ms> the longest time between them, else 1.2 to 1.6 s
//   opt=<picture>:<key>:<value>,...   change an option while it runs
// Results in <prefix>.txt, the first differences in <prefix>.dif
#include "Valinvade_board.h"
#include "Valinvade_board___024root.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <fstream>
#include <map>
#include <random>
#include <set>
#include <sstream>
#include <string>
#include <vector>
#ifndef K
#define K 1
#endif
#define B(x) r->alinvade_board__DOT__##x
typedef unsigned char u8; typedef long long ll; typedef unsigned long long u64;
#ifdef REAL
static const int MAMET = 0;
#else
static const int MAMET = 1;
#endif
static const double CLK = 12e6 * K;
int main(int argc, char **argv)
{
	if (argc < 4) return 2;
	std::map<std::string, std::string> o;
	for (int i = 4; i < argc; i++) { std::string s = argv[i]; size_t e = s.find('='); o[s.substr(0, e)] = s.substr(e + 1); }
	auto num = [&](const char *k, ll d, int base = 10) { return o.count(k) ? strtoll(o[k].c_str(), 0, base) : d; };
	std::vector<u8> rom(6144); FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, 6144, f) != 6144) return 2; fclose(f);
	long frames = atol(argv[2]); std::string p = argv[3]; bool cmp = o.count("mame");
	FILE *ml = 0, *mp = 0, *mr = 0; if (cmp) { auto op = [&](const char *n) { return popen(("gzip -dc " + o["mame"] + n).c_str(), "r"); }; ml = op("/log.gz"); mp = op("/pix.gz"); mr = op("/ram.gz"); }
	std::map<std::string, int> fld = {{"P1_Button_1",1},{"P1_Right",2},{"P1_Left",4},{"1_Player_Start",8},{"2_Players_Start",16},{"Coin_1",32}};
	std::multimap<long, std::pair<int,int>> sc; std::map<std::string,int> presses;
	if (o.count("script")) { std::ifstream s(o["script"]); if (!s) return 3; long fr; std::string n; int v; while (s >> fr >> n >> v) { if (n.substr(0, 5) == "poke_") { sc.insert({fr, {-1 - (int)strtol(n.c_str() + 5, 0, 16), v}}); continue; } if (!fld.count(n)) { printf("field %s\n", n.c_str()); return 3; } sc.insert({fr, {fld[n], v}}); if (v && fr < frames) presses[n]++; } }
	auto lst = [&](const char *k) { std::set<long> q; std::istringstream i(o[k]); std::string s; while (std::getline(i, s, ',')) q.insert(atol(s.c_str())); return q; };
	auto shots = lst("shot"), pauses = lst("pause");
	std::multimap<long, std::pair<std::string,int>> opts; { std::istringstream i(o["opt"]); std::string s; while (std::getline(i, s, ',')) { char n[32]; long a; int v; if (sscanf(s.c_str(), "%ld:%31[^:]:%d", &a, n, &v) != 3) return 3; opts.insert({a, {n, v}}); } }
	auto *t = new Valinvade_board; auto *r = t->rootp; int port = 0;
	auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	auto drive = [&]() { t->in = port & 31; t->coin = port >> 5 & 1; };
	auto setopt = [&](const std::string &n, int v) { if (n == "flip") t->flip = v; else if (n == "small") t->board_size = v; else if (n == "white") t->white = v; else if (n == "tone") t->tone_on = v; else if (n == "hadj") t->h_adj = v & 15; else if (n == "vadj") t->v_adj = v & 15; else if (n == "dsw") t->dsw = v; else if (n == "reset") t->reset = v; };
	t->dsw = 5; t->pause = 0; t->reset = 1; for (auto n : {"flip","small","white","tone","hadj","vadj"}) setopt(n, num(n, 0)); t->dsw = num("dsw", 5, 16); drive();
	for (int i = 0; i < 6144; i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); } t->rom_wr = 0;
	int early = num("early", MAMET ? 3 : 0);
	// The processor starts together with a period of the interrupt, as in MAME
	B(sub) = 0; B(hc) = early; B(v) = 112; B(h) = early * 3; B(ds) = 0; B(mc) = early; t->eval(); t->reset = 0;
	FILE *res = fopen((p + ".txt").c_str(), "w"), *dif = fopen((p + ".dif").c_str(), "w"), *au = num("wav", 0) ? fopen((p + ".s16").c_str(), "wb") : 0;
	auto &ram = B(ram__DOT__mem); auto &fb = B(fb__DOT__mem);
	ll cyc = 0, clk = 0, nw = 0, wbad = 0, extra = 0, cbad = 0, dcyc = 0, ops = 0, badop[256] = {0}, tones[256] = {0}; bool dset = false; long ndif = 0; u64 whash = 1469598103934665603ull; ll loud = 0;
	long gf = 0, mframe = 0, ramok = 0, rambad = 0, picok = 0, picbad = 0, noscan = 0, scans = 0; double at = 0;
	auto note = [&](const char *fmt, auto... a) { if (ndif++ < 300) fprintf(dif, fmt, a...); };
	struct Ev { ll c; unsigned a, d; } ev{}; bool have = false, eof = !cmp;
	auto next = [&]() { u8 b[9]; have = ml && fread(b, 1, 9, ml) == 9; if (!have) { eof = true; return; } ev.c = 0; for (int i = 5; i >= 0; i--) ev.c = ev.c << 8 | b[i]; ev.a = b[6] | b[7] << 8; ev.d = b[8]; };
	if (cmp) next();
	std::vector<u8> mpix(16384), mram(0xe00), shot; bool haveshot = false;
	auto script = [&](long k) { auto q = sc.equal_range(k); for (auto i = q.first; i != q.second; ++i) { if (i->second.first < 0) { B(ram__DOT__mem)[-1 - i->second.first] = i->second.second; continue; } if (i->second.second) port |= i->second.first; else port &= ~i->second.first; } drive(); };
	std::map<int,ll> hstart, vfirst, vsw_at, ack_at; ll irqc = -1, irqmax = 0, slow = 0; std::map<ll,ll> looplen; ll lastscan = -1; int lowstack = 255, minh = 99, maxh = -1;
	// The picture of the core must be: 240 lines made from the picture memory with the brightness of both rows
	std::vector<unsigned> img; ll hs0 = -1, vs0 = -1, hsmin = 1e9, hsmax = 0, vsmin = 1e9, vsmax = 0, hsw = 0, vsw = 0, hf = 0, hb = 0, hbs = 0, ceold = -1, cemin = 1e9, cemax = 0, tvs = 0; bool phs = 0, pvs = 0, phb = 1, pvb = 1; long dots = 0, maxd = 0, vl = 0, lastl = 0, fr = 0, bad = 0, moved = 0; std::vector<double> firstvs; u64 lasthash = 0; ll lastmove = 0, stillmax = 0;
	auto save = [&]() { int W = maxd, H = img.size() / maxd; FILE *g = fopen((p + "_" + std::to_string(fr) + ".ppm").c_str(), "wb"); fprintf(g, "P6\n%d %d\n255\n", H, W); for (int y = 0; y < W; y++) for (int x = 0; x < H; x++) { unsigned c = img[(H - 1 - x) * W + y]; u8 b[3] = {(u8)(c >> 16), (u8)(c >> 8), (u8)c}; fwrite(b, 1, 3, g); } fclose(g); };
	std::mt19937_64 rg(num("rndseed", 1)); auto rnd = [&](double a, double b) { return (ll)((a + (b - a) * (rg() % 1000000) / 1e6) * CLK); };
	ll npos = num("rndpos", 0), npause = num("rndpause", 0), ncoin = num("rndcoin", 0), posat = rnd(.05, .1), pauseat = rnd(1, 2), coinat = rnd(3, 4), posdone = 0, pausedone = 0, coindone = 0, pausecoin = 0, insync = 0, unstable = 0, edges = 0; bool rsize = num("rndsize", 0), rcoin = false, seen = false;
	std::vector<ll> cms; { std::istringstream i(o["coinms"]); std::string q; while (std::getline(i, q, ',')) cms.push_back(atol(q.c_str())); if (cms.empty()) cms = {100}; }
	std::map<ll,ll> hw, hp, vw, vp; ll hr = -1, vr = -1; bool rh = 0, rv = 0;
	while (fr < frames) {
		if (posdone < npos && clk >= posat) { if (t->hsync || t->vsync) insync++; t->h_adj = rg() & 15; t->v_adj = rg() & 15; if (rsize) { t->board_size = rg() & 1; t->flip = rg() & 1; } posdone++; posat = clk + rnd(0, .03); }
		if ((pausedone < npause || t->pause) && npause && clk >= pauseat) { t->pause = !t->pause; if (t->pause) { pausedone++; seen = t->coin; } else if (seen) pausecoin++; pauseat = clk + (t->pause ? rnd(0, .8) : rnd(0, num("pausegap", 1000) / 1e3)); }
		if (t->pause && t->coin) seen = true;
		if ((coindone < ncoin || rcoin) && clk >= coinat) { rcoin = !rcoin; if (rcoin) { coinat = clk + (ll)(cms[coindone % cms.size()] * CLK / 1000); coindone++; } else coinat = clk + (o.count("coingap") ? rnd(.03, num("coingap", 0) / 1e3) : rnd(1.2, 1.6)); port = rcoin ? port | 32 : port & ~32; drive(); }
		bool ff = false;
		if (B(ce_cycle) && !t->reset) {
			while (have && ev.a == 0xffff && ev.c <= cyc) {     // MAME's picture ends here
				if (fread(mpix.data(), 1, 16384, mp) != 16384 || fread(mram.data(), 1, 0xe00, mr) != 0xe00) { eof = true; have = false; break; }
				long b = 0; for (int i = 0; i < 0xe00; i++) if (!(i >= 0x200 && i < 0x400) && ram[i] != mram[i]) { b++; note("memory picture %ld address %04x ours %02x mame %02x\n", mframe, i, ram[i], mram[i]); }
				b ? rambad++ : ramok++;
				// MAME hands out the picture it made one interrupt earlier: the one of our last scan
				if (haveshot) { b = 0; for (int i = 0; i < 16384; i++) if ((shot[i >> 3] >> (i & 7) & 1) != (mpix[i] != 0)) b++; if (b) note("picture %ld: %ld dots\n", mframe, b); b ? picbad++ : picok++; } else if (mframe > 2) noscan++;
				haveshot = false; script(mframe - 1); mframe++; next();
			}
			unsigned a = B(a); bool we = B(cpu_we); u8 d = B(cpu_do);
			if (B(cpu_sync) && !B(cpu__DOT__poll)) { ops++; u8 q = B(cpu_di); if ((q & 3) == 3 || (q & 0x1f) == 0x12 || ((q & 0x1f) == 2 && q != 0xa2) || (q & 0x9f) == 0x04 || q == 0x0c || ((q & 0x1f) == 0x14 && q != 0x94 && q != 0xb4) || ((q & 0x1f) == 0x1c && q != 0xbc) || q == 0x80 || q == 0x89 || q == 0x9e || ((q & 0x1f) == 0x1a && q != 0x9a && q != 0xba)) badop[q]++; if (a == 0) irqc = cyc; if (a == 0xecca && irqc >= 0) { ll n = cyc - irqc; if (n > irqmax) irqmax = n; if (!MAMET && n > 16700) slow++; irqc = -1; }
				if (a >= 0xc400 && a < 0xcc00 && (a & 15) == 0) { if (a == 0xc400) { hstart[B(hc)]++; vfirst[(B(v) + 150) % 262 * 64 + B(hc)]++; } else looplen[cyc - lastscan]++; lastscan = cyc; } }
			if (!we && a == 0x8000 && B(cpu__DOT__pc) < 0x100) { int h = B(hc) & 31; minh = std::min(minh, h); maxh = std::max(maxh, h); }
			if (we && (a >> 8) == 1) lowstack = std::min(lowstack, (int)(a & 255));
			if (we) {
				nw++; whash = (whash ^ (a | d << 16 | (u64)cyc << 24)) * 1099511628211ull; if (a == 0xa000) vsw_at[(B(v) + 150) % 262 * 64 + B(hc)]++; if (a == 0xe800) ack_at[(B(v) + 150) % 262 * 64 + B(hc)]++; if (a == 0x2000) tones[d]++;
				if (cmp && !(MAMET && (a >> 9) == 7)) { if (!have) extra++; else {
					if (ev.a != a || ev.d != d) { wbad++; note("write cycle %lld ours %04x %02x mame %lld %04x %02x\n", cyc, a, d, ev.c, ev.a, ev.d); }
					ll dd = ev.c - cyc; if (!dset || dd != dcyc) { if (dset) { cbad++; note("cycle difference %lld -> %lld at %lld picture %ld\n", dcyc, dd, cyc, mframe); } dcyc = dd; dset = true; }
					next();
				} }
			}
			if ((a == 0xcbff) && !we) ff = true;
			cyc++;
		}
		if (!cmp && B(irq_time) && !t->pause) { script(gf++); if (gf == num("hashat", -1)) fprintf(res, "writes until interrupt %ld: %016llx, cycle %lld\n", gf, whash, cyc); }
		bool scanend = ff; int back = !B(front);
		bool pc = t->ce_pix; u64 before = t->rgb | (u64)t->hblank << 24 | (u64)t->vblank << 25 | (u64)t->hsync << 26 | (u64)t->vsync << 27;
		tick(); clk++;
		if (pc) { edges++; if (before != (t->rgb | (u64)t->hblank << 24 | (u64)t->vblank << 25 | (u64)t->hsync << 26 | (u64)t->vsync << 27)) unstable++; }
		if (t->hsync != rh) { rh = t->hsync; if (rh) { if (hr >= 0) hp[clk - hr]++; hr = clk; } else if (hr >= 0) hw[clk - hr]++; }
		if (t->vsync != rv) { rv = t->vsync; if (rv) { if (vr >= 0) vp[clk - vr]++; vr = clk; } else if (vr >= 0) vw[clk - vr]++; }
		if (scanend) { scans++; shot.assign(&fb[back << 11], &fb[back << 11] + 2048); haveshot = true; }
		if (t->audio) loud++;
		if (au) { at += 48000; if (at >= CLK) { at -= CLK; short s = t->audio; fwrite(&s, 2, 1, au); } }
		if (cmp && eof) break;
		if (!t->ce_pix) continue;
		if (ceold >= 0) { cemin = std::min(cemin, clk - ceold); cemax = std::max(cemax, clk - ceold); } ceold = clk;
		if (t->hblank && !phb) hbs = clk; if (!t->hblank && phb) hb = clk - hs0; phb = t->hblank;
		if (t->hsync && !phs) { if (hs0 >= 0) { hsmin = std::min(hsmin, clk - hs0); hsmax = std::max(hsmax, clk - hs0); } hs0 = clk; hf = clk - hbs; }
		if (!t->hsync && phs) hsw = clk - hs0;
		if (t->vsync && !pvs) { if (firstvs.size() < 4) firstvs.push_back(clk / CLK * 1e3); if (vs0 >= 0) { vsmin = std::min(vsmin, clk - vs0); vsmax = std::max(vsmax, clk - vs0); tvs++; } vs0 = clk; }
		if (!t->vsync && pvs) vsw = clk - vs0; phs = t->hsync; pvs = t->vsync;
		if (!t->hblank && !t->vblank) { img.push_back(t->rgb); dots++; } else if (t->rgb) bad++;
		if (t->hblank && dots) { vl++; maxd = dots; dots = 0; }
		if (t->vblank && !pvb) {
			lastl = vl; vl = 0; if (img.size() != (B(sm) ? 16384u : 30720u) && fr > 0) bad++;
			if (shots.count(fr) && img.size()) save();
			u64 q = 1469598103934665603ull; for (auto c : img) q = (q ^ c) * 1099511628211ull; if (q != lasthash) { moved++; stillmax = std::max(stillmax, fr - (long)lastmove + 0LL); lastmove = fr; lasthash = q; }
			img.clear(); fr++; if (pauses.count(fr)) t->pause = !t->pause;
			auto w = opts.equal_range(fr); for (auto i = w.first; i != w.second; ++i) setopt(i->second.first, i->second.second);
		}
		pvb = t->vblank;
	}
	fprintf(res, "pictures %ld  seconds %.1f  cycles %lld  switches %x  flip %d small %d hadj %d vadj %d\n", fr, clk / CLK, cyc, t->dsw, t->flip, t->board_size, t->h_adj, t->v_adj);
	fprintf(res, "hsync %.4f kHz (period %lld..%lld clocks), %.2f us wide, %.2f us after the picture, picture %.2f us after its start; vsync %.4f Hz (period %lld..%lld clocks), %.2f lines wide; visible %ld x %ld; dot clocks %lld..%lld; bad pictures %ld; first vsyncs ms", CLK / 1e3 / hsmax, hsmin, hsmax, hsw * 1e6 / CLK, hf * 1e6 / CLK, hb * 1e6 / CLK, CLK / vsmax, vsmin, vsmax, vsw / (double)hsmax, maxd, lastl, cemin, cemax, bad); for (double x : firstvs) fprintf(res, " %.2f", x);
	fprintf(res, "\n");
	fprintf(res, "position changes %lld (%lld during a sync), pauses %lld (%lld with a coin), coins %lld; ce_pix edges %lld, picture not stable at %lld\n", posdone, insync, pausedone, pausecoin, coindone, edges, unstable);
	for (auto q : {std::make_pair("hsync width", &hw), {"hsync period", &hp}, {"vsync width", &vw}, {"vsync period", &vp}}) { fprintf(res, "%s, clocks:", q.first); int n = 0; for (auto &x : *q.second) if (n++ < 40) fprintf(res, " %lld:%lld", x.first, x.second); fprintf(res, "\n"); }
	if (cmp) { fprintf(res, "all writes %lld: different %lld, more than MAME %lld; changes of the cycle difference %lld (last %lld)\n", nw, wbad, extra, cbad, dcyc);
		fprintf(res, "memory at each picture: equal %ld, different %ld;  picture: equal %ld, different %ld, not drawn %ld\n", ramok, rambad, picok, picbad, noscan); }
	fprintf(res, "clocks with sound %lld\n", loud); fprintf(res, "scans %ld, start on cycle", scans); for (auto &x : hstart) fprintf(res, " %d:%lld", x.first, x.second); fprintf(res, " of the line; cycles between lines"); for (auto &x : looplen) fprintf(res, " %lld:%lld", x.first, x.second);
	if (!MAMET) for (auto q : {std::make_pair("first line", &vfirst), {"A000", &vsw_at}, {"E800", &ack_at}}) { fprintf(res, "\n%s, lines after the interrupt:", q.first); int n = 0; for (auto &x : *q.second) if (n++ < 8) fprintf(res, " %.3f:%lld", x.first / 64.0, x.second); }
	fprintf(res, "\ncounter read %d..%d; longest interrupt program %lld cycles, too long %lld; lowest stack %02x\n", minh, maxh, irqmax, slow, lowstack);
	fprintf(res, "different pictures %ld, longest without a change %lld\npresses:", moved, std::max(stillmax, (ll)fr - lastmove)); for (auto &x : presses) fprintf(res, " %s:%d", x.first.c_str(), x.second);
	fprintf(res, "\nat the end: credits %02x score %02x%02x%02x / %02x%02x%02x high %02x%02x%02x ships %02x wave %02x bonus given %02x bonus at %02x\ntone values:", ram[0xa7], ram[0x99], ram[0x9a], ram[0x9b], ram[0x9c], ram[0x9d], ram[0x9e], ram[0x9f], ram[0xa0], ram[0xa1], ram[0xcf], ram[0xd1], ram[0xd0], ram[0xaa]); for (int i = 0; i < 256; i++) if (tones[i]) fprintf(res, " %02x:%lld", i, tones[i]);
	fprintf(res, "\ninstructions %lld, undocumented:", ops); for (int i = 0; i < 256; i++) if (badop[i]) fprintf(res, " %02x:%lld", i, badop[i]); fprintf(res, "\n");
	fclose(res); fclose(dif); if (au) fclose(au); return 0;
}
