// Runs the board and compares it with a log of MAME (mame_log.lua).
//   tb rom.bin frames out_prefix [key=value ...]
//   mame=<folder>  log.txt, pix.raw and ram.raw of MAME: compare with them
//   timing=mame    lines as long as in MAME (65.31 cycles); else those of the board
//   script=<file>  lines "picture field value", the same file as for MAME (seen one picture later, as there)
//   dsw=<hex>  flip=1  fill=<hex> RAM content at the start  shot=<n,n,..> pictures to save
//   vid=1  saves the colour numbers of the whole window for every picture
//   log=1  writes to VIC and 6821 go to <prefix>.dif as "W cycle address value picture" (without mame=)
//   hold=<n>  every n pictures the board stops for 3 pictures; the last of them goes to <prefix>.hold,
//             all 201 x 252 dots, colour number, +16 in the border, turned back if flip=1
//   off=<n>  cycles MAME is ahead at the start
// Results go to <prefix>.txt, differences (the first ones) to <prefix>.dif
#include "Vattackufo_board.h"
#include "Vattackufo_board___024root.h"
#include <algorithm>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <fstream>
#include <map>
#include <set>
#include <sstream>
#include <string>
#include <vector>
#define B(x) r->attackufo_board__DOT__##x
typedef unsigned char u8; typedef long long ll;
static const unsigned PAL[16] = {0x000000,0xffffff,0xf00000,0x00f0f0,0x600060,0x00a000,0x0000f0,0xd0d000,0xc0a000,0xffa000,0xf08080,0x00ffff,0xff00ff,0x00ff00,0x00a0ff,0xffff00};
#ifndef DOT
#define DOT 5
#endif
static const ll CLK = 14318181LL * 2 * DOT / 7;     // clocks per second: DOT per dot, 4 dots per cycle
struct Ev { char t; ll c; unsigned a, d; };
int main(int argc, char **argv)
{
	if (argc < 4) return 2;
	std::map<std::string, std::string> o;
	for (int i = 4; i < argc; i++) { std::string s = argv[i]; size_t e = s.find('='); o[s.substr(0, e)] = s.substr(e + 1); }
	auto num = [&](const char *k, ll d, int base = 10) { return o.count(k) ? strtoll(o[k].c_str(), 0, base) : d; };
	std::vector<u8> rom(8192); FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, 8192, f) != 8192) return 2; fclose(f);
	long frames = atol(argv[2]); std::string p = argv[3]; bool cmp = o.count("mame"), mt = o["timing"] == "mame"; ll off = num("off", 0); bool flip = num("flip", 0);
	std::ifstream ml; FILE *mp = 0, *mr = 0;
	if (cmp) { ml.open(o["mame"] + "/log.txt"); mp = fopen((o["mame"] + "/pix.raw").c_str(), "rb"); mr = fopen((o["mame"] + "/ram.raw").c_str(), "rb"); if (!ml || !mp || !mr) return 2; }
	// field -> port, mask
	std::map<std::string, std::pair<int,int>> fld = {{"Coin_1",{0,0x80}},{"1_Player_Start",{1,1}},{"2_Players_Start",{1,2}},{"P1_Left",{1,4}},{"P1_Right",{1,8}},{"P1_Button_1",{1,16}},{"P2_Left",{1,32}},{"P2_Right",{1,64}},{"P2_Button_1",{1,128}}};
	std::multimap<long, std::pair<std::pair<int,int>,int>> sc; std::multimap<long, std::pair<long,int>> poke; long npoke = 0; std::map<std::string,int> presses;
	if (o.count("script")) { std::ifstream s(o["script"]); std::string l; while (std::getline(s, l)) { std::istringstream q(l); long fr; std::string n; int v; if (q >> fr >> n >> v) { if (n[0] == '@') { poke.insert({fr, {strtol(n.c_str() + 1, 0, 16), v}}); continue; } if (!fld.count(n)) return 3; sc.insert({fr, {fld[n], v}}); if (v && fr < frames) presses[n]++; } } }
	std::set<long> shots; { std::istringstream q(o["shot"]); std::string s; while (std::getline(q, s, ',')) shots.insert(atol(s.c_str())); }
	auto *t = new Vattackufo_board; auto *r = t->rootp; u8 port[2] = {(u8)(num("dsw", 0x0c, 16) | 0xf0), 0xff}; port[0] |= 0xf0;
	auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	t->in_a = port[0]; t->in_b = port[1]; t->flip = flip; t->h_adj = num("hadj", 0) & 15; t->v_adj = num("vadj", 0) & 15; t->pause = 0; t->stretch = 0; t->reset = 1;
	for (int i = 0; i < 8192; i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); } t->rom_wr = 0;
	if (o.count("fill")) { int v = num("fill", 0, 16); for (int i = 0; i < 4096; i++) B(ram__DOT__mem)[i] = v; for (int i = 0; i < 1024; i++) { B(cram__DOT__mem)[i] = v; B(chram__DOT__mem)[i] = v; } }
	for (int i = 0; i < 64; i++) tick();
	while (B(sub) != 0) tick();
	B(vic__DOT__h) = 0; B(vic__DOT__line) = 0; t->eval(); t->reset = 0;

	FILE *res = fopen((p + ".txt").c_str(), "w"), *dif = fopen((p + ".dif").c_str(), "w"), *au = fopen((p + ".s16").c_str(), "wb"), *vid = num("vid", 0) ? fopen((p + ".vid").c_str(), "wb") : 0, *hf = num("hold", 0) ? fopen((p + ".hold").c_str(), "wb") : 0;
	std::vector<u8> all; long hold = num("hold", 0), held = 0;
	ll cyc = off, clk = 0; long fr = 0; ll at = 0;
	// MAME stops the processor at the whole cycle before a timer: line k starts in cycle floor(k * period)
	auto raster = [&](ll c) { return (long)(((__int128)(c + 1) * 261 * 60 - 1) / 1022727); };
	std::vector<ll> lastw(0x4000, -1); std::vector<u8> img, prev; std::set<int> used;
	long nw[0x20] = {0}, nr = 0, wbad = 0, rbad = 0, cbad = 0, extra = 0; ll dcyc = 0; bool dset = false;
	long fok = 0, fdiff = 0, cells = 0, cdiff = 0, cunex = 0, rambytes = 0, rambad = 0, ramfr = 0, badsize = 0; long badop[256] = {0}; std::map<int,long> outa; long hi_nib = 0, ram8r = 0, ram8w = 0, ops = 0, outc = 0; int lastout = 0; long volw = 0;
	std::vector<std::pair<ll, std::vector<u8>>> pend;     // MAME pictures waiting for ours
	std::vector<u8> ours; long ours_fr = 0, rowsd = 0, rowsn = 0, cnei = 0, ramedge = 0; std::vector<ll> ours_w; ll ours_from = 0;
	std::vector<u8> mpix(184 * 176 * 4), mram(5120);
	Ev ev; bool have = false, eof = !cmp; long mframe = 0;
	auto next = [&]() { have = false; std::string l; while (!eof) { if (!std::getline(ml, l)) { eof = true; break; } char c; unsigned a = 0, d = 0; ll cy; int n = sscanf(l.c_str(), "%c %lld %x %x", &c, &cy, &a, &d); if (n < 2) continue; ev = {c, cy, a, d}; have = true; break; } };
	next();
	long ndif = 0; auto note = [&](const char *fmt, auto... a) { if (ndif++ < 200) fprintf(dif, fmt, a...); };
	auto applyscript = [&](long k) {     // inputs count one picture later, RAM at once
		auto z = poke.equal_range(k + 1); for (auto i = z.first; i != z.second; ++i) { B(ram__DOT__mem)[i->second.first & 4095] = i->second.second; npoke++; }
		 auto q = sc.equal_range(k); for (auto i = q.first; i != q.second; ++i) { auto &x = i->second; if (x.second) port[x.first.first] &= ~x.first.second; else port[x.first.first] |= x.first.second; } };
	std::vector<std::pair<int,u8>> edges; ll wpass = -1, lastpass = -1; long steps = 0, wfr = 0, gaps[10] = {0}; std::vector<ll> works;
	auto mameframe = [&]() {     // at an F line: RAM now, picture later
		if (fread(mpix.data(), 1, mpix.size(), mp) != mpix.size() || fread(mram.data(), 1, 5120, mr) != 5120) { eof = true; have = false; return; }
		long b = 0; for (int i = 0; i < 5120; i++) { int ad = i < 4096 ? i : 0x1c00 + i - 4096; u8 v = i < 4096 ? B(ram__DOT__mem)[i] : B(chram__DOT__mem)[i - 4096]; if (v != mram[i]) { b++; edges.push_back({ad, mram[i]}); note("ram picture %ld address %04x ours %02x mame %02x\n", mframe, ad, v, mram[i]); } }
		rambytes += 5120; rambad += b; if (!b) ramfr++;
		std::vector<u8> q(184 * 176); for (int i = 0; i < 184 * 176; i++) { unsigned c = mpix[i*4] | mpix[i*4+1] << 8 | mpix[i*4+2] << 16; int k = 0; while (k < 16 && PAL[k] != c) k++; q[i] = k; }
		// Our last picture against MAME's of the same time (pend.back()). MAME draws all lines at once when the
		// program reads the line register or at the end, we draw when the beam is there: a dot row may show
		// what MAME has in the picture before or after.
		if (pend.size() == 2 && !ours.empty()) {
			bool any = false; auto &pr = pend[0].second, &cu = pend[1].second;
			for (int cy2 = 0; cy2 < 22; cy2++) for (int cx = 0; cx < 23; cx++) {
				cells++; int df = 0; bool nei = false;
				for (int y = 0; y < 8; y++) { int at2 = (cy2*8+y)*184 + cx*8; if (memcmp(&ours[at2], &cu[at2], 8)) { df++; rowsd++; if (memcmp(&ours[at2], &pr[at2], 8) && memcmp(&ours[at2], &q[at2], 8)) { nei = true; rowsn++; } } }
				if (!df) continue; any = true; cdiff++; if (!nei) continue; cnei++;
				int of = cy2 * 23 + cx; bool ex = ours_w[0x200 + of] >= ours_from || ours_w[0x600 + of] >= ours_from; int code = B(ram__DOT__mem)[0x200 + of];
				if (code < 128) for (int y = 0; y < 8; y++) ex |= ours_w[0x1c00 + code*8 + y] >= ours_from;
				note("picture %ld cell %d,%d is in no MAME picture, written %d\n", ours_fr, cx, cy2, ex); if (!ex) cunex++;
			}
			if (any) fdiff++; else fok++;
		}
		ours.clear(); pend.push_back({ev.c, q}); if (pend.size() > 2) pend.erase(pend.begin()); mframe++;
	};
	long sfr = 0; ll nextf = mt || cmp ? -1 : 0; long sline = -1; bool pvb = 0; ll hs0 = 0, hsp = 0, vs0 = 0, vsp = 0; bool phs = 0, pvs = 0; long vlines = 0, hdots = 0, maxd = 0, bord = 0;
	while (fr < frames) {
		// before the clock edge: what happens in this cycle
		if (B(ce_cycle)) {
			unsigned a = B(a); bool we = B(cpu_we);
			while (have && ev.t == 'F' && ev.c <= cyc) { mameframe(); applyscript(sfr++ - 1); if (!have) break; next(); }
			if (!cmp && cyc > 200 && B(vic__DOT__line) == 0 && B(vic__DOT__h) == 3) applyscript(sfr++ - 1);
			t->in_a = port[0]; t->in_b = port[1]; t->eval();     // a new input counts from this cycle on, as in MAME
			u8 d = we ? B(cpu_do) : B(cpu_di);
			for (auto &x : edges) if (we && x.first == (int)a && x.second == d) ramedge++;
			edges.clear();
			if (we) {
				lastw[a] = cyc; if (a >= 0x800 && a < 0x1000) ram8w++;
				if (a >= 0x600 && a < 0x7fa) used.insert(d & 15);
			}
			else { if (a >= 0x800 && a < 0x1000) ram8r++; if (a >= 0x400 && a < 0x800 && (B(ram__DOT__mem)[a] & 0xf0)) hi_nib++; }
			if (B(cpu_sync) && !B(cpu__DOT__poll)) { ops++; if ((d & 3) == 3 || (d & 0x1f) == 0x12 || d==0x02||d==0x22||d==0x42||d==0x62||d==0x82||d==0xc2||d==0xe2||d==0x04||d==0x0c||d==0x14||d==0x1c||d==0x34||d==0x3c||d==0x44||d==0x54||d==0x5c||d==0x64||d==0x74||d==0x7c||d==0x80||d==0x89||d==0x9c||d==0x9e||d==0xd4||d==0xdc||d==0xf4||d==0xfc||d==0x1a||d==0x3a||d==0x5a||d==0x7a||d==0xda||d==0xfa) badop[d]++; }
			// The program waits for line 208 (register 4 = 68 hex) once per step. Work: from there to the next look at the register.
			if (!we && a == 0x1004) { if (wpass >= 0) { ll wk = cyc - wpass; works.push_back(wk); wpass = -1; wfr = fr; } if (d == 0x68) { if (lastpass >= 0) { ll g = (cyc - lastpass + 8500) / 17000; gaps[g > 9 ? 9 : g]++; } lastpass = wpass = cyc; steps++; } }
			bool io = (a & 0x3800) == 0x1000, pr = (a & 0x3c00) == 0x1400;
			if ((we && io) || (!we && pr)) {
				if (we) { nw[pr ? 16 + (a & 3) : a & 15]++; } else nr++;
				if (cmp) {
					if (!have) { if (!eof) extra++; else extra += 1; }
					else {
						bool same = ev.t == (we ? 'W' : 'R') && ev.a == a && ev.d == d;
						if (!same) { (we ? wbad : rbad)++; note("%s cycle %lld ours %04x %02x mame %c %lld %04x %02x\n", we ? "write" : "read", cyc, a, d, ev.t, ev.c, ev.a, ev.d); }
						ll dd = ev.c - cyc; if (!dset || dd != dcyc) { if (dset) { cbad++; note("cycle shift %lld -> %lld at %lld\n", dcyc, dd, cyc); } dcyc = dd; dset = true; }
						next();
					}
				} else if (we && num("log", 0)) fprintf(dif, "W %lld %04x %02x %ld\n", cyc, a, d, sfr);
			}
		}
		bool ce = t->ce_pix, cyend = B(ce_cycle);
		if (mt && cyend) t->stretch = raster(cyc + 1) == raster(cyc);
		r->__Vtrigprevexpr___TOP__clk__0 = r->__Vtrigprevexpr___TOP__clk__1 = 0; t->clk = 1; t->eval(); clk++;     // a rising edge without the work of the falling one
		 if (cyend) { cyc++; int oa = t->out_a; outa[oa]++; if (oa != lastout) { outc++; lastout = oa; } }
		if ((at += 48000) >= CLK) { at -= CLK; short s = t->audio; fwrite(&s, 2, 1, au); }
		if (!ce) continue;
		if (t->hsync && !phs) { hsp = clk - hs0; hs0 = clk; } if (t->vsync && !pvs) { vsp = clk - vs0; vs0 = clk; } phs = t->hsync; pvs = t->vsync;
		if (!t->hblank && !t->vblank) { hdots++; if (hf) all.push_back(t->color | t->border << 4); if (!t->border) img.push_back(t->color); else bord++; }
		if (t->hblank && hdots) { vlines++; maxd = hdots; hdots = 0; }
		if (t->vblank && !pvb) {
			if (hf) {
				long k = fr % hold; if (k == hold - 1) { if (all.size() != 201 * 252) badsize++; else { if (flip) std::reverse(all.begin(), all.end()); fwrite(all.data(), 1, all.size(), hf); held++; } }
				all.clear(); t->pause = (k >= hold - 4 && k < hold - 1);
			}
			if (img.size() == 184 * 176) {
				if (flip) { std::vector<u8> z(img.rbegin(), img.rend()); img = z; }
				if (vid) fwrite(img.data(), 1, img.size(), vid);
				if (shots.count(fr)) { FILE *g = fopen((p + "_" + std::to_string(fr) + ".ppm").c_str(), "wb"); fprintf(g, "P6\n176 184\n255\n"); for (int y = 183; y >= 0; y--) for (int x = 0; x < 176; x++) { unsigned c = PAL[img[x * 184 + y]]; u8 b[3] = {(u8)(c >> 16), (u8)(c >> 8), (u8)c}; fwrite(b, 1, 3, g); } fclose(g); }
				if (cmp && !pend.empty()) { ours = img; ours_fr = fr; ours_w = lastw; ours_from = pend.back().first - 2 * 17046; }
			}
			else if (fr > 20) badsize++;
			img.clear(); fr++; if (fr % 500 == 0) { printf("%s %ld\n", p.c_str(), fr); fflush(stdout); }
			if (cmp && eof) break;
			if (fr < frames) { vlines = 0; bord = 0; }
		}
		pvb = t->vblank;
	}
	fprintf(res, "pictures %ld  seconds %.1f  cycles %lld  timing %s  flip %d  switches %02x\n", fr, clk / (double)CLK, cyc - off, mt ? "mame" : "board", flip, (unsigned)num("dsw", 12, 16));
	fprintf(res, "hsync %.4f kHz  vsync %.4f Hz (last picture)  visible %ld x %ld  border dots %ld\n", CLK / 1000.0 / hsp, (double)CLK / vsp, maxd, vlines, bord);
	long tw = 0; for (int i = 0; i < 20; i++) tw += nw[i];
	fprintf(res, "writes by register: VIC"); for (int i = 0; i < 16; i++) fprintf(res, " %X:%ld", i, nw[i]); fprintf(res, "  PIA"); for (int i = 0; i < 4; i++) fprintf(res, " %d:%ld", i, nw[16+i]); fprintf(res, "\nwrites total %ld  PIA reads total %ld\n", tw, nr);
	if (cmp) {
		fprintf(res, "compared with MAME: writes different %ld, PIA reads different %ld, not in MAME %ld, changes of the cycle difference %ld (difference %lld)\n", wbad, rbad, extra, cbad, dcyc);
		fprintf(res, "RAM: %ld samples, %ld equal; %ld bytes, %ld different, of these %ld written by us with the same value in the cycle that starts at the sample\n", mframe, ramfr, rambytes, rambad, ramedge);
fprintf(res, "pictures: %ld compared, %ld equal, %ld with differing cells; cells %ld, differing %ld\n", fok + fdiff, fok, fdiff, cells, cdiff);
		fprintf(res, "dot rows of 8 differing %ld: %ld are in MAME's picture before or after, %ld in neither (%ld cells, %ld of them without a write in that time)\n", rowsd, rowsd - rowsn, rowsn, cnei, cunex);
	}
	fprintf(res, "pictures of a wrong size %ld\n", badsize); if (hf) fprintf(res, "still pictures saved %ld\n", held);
	if (npoke) fprintf(res, "RAM bytes set by the script %ld\n", npoke);
	fprintf(res, "presses:"); for (auto &x : presses) fprintf(res, " %s:%d", x.first.c_str(), x.second);
	fprintf(res, "\nsteps of the program (line 208 seen) %ld; pictures from one to the next:", steps); for (int i = 0; i < 10; i++) if (gaps[i]) fprintf(res, " %d%s:%ld", i, i == 9 ? "+" : "", gaps[i]);
	long near = 0, over = 0; for (ll w : works) { if (w > 65 * 261 * 1 && w <= 17045) near++; if (w > 17045) over++; } fprintf(res, "; work longer than 16965 and up to 17045 cycles %ld, longer %ld", near, over);
	fprintf(res, "\nport A outputs (bits 5,4): changes %ld;", outc); for (auto &x : outa) fprintf(res, " value %d for %ld cycles", x.first, x.second);
	fprintf(res, "\ninstructions %ld, undocumented:", ops); long bo = 0; for (int i = 0; i < 256; i++) if (badop[i]) { fprintf(res, " %02x:%ld", i, badop[i]); bo += badop[i]; } fprintf(res, " total %ld\n", bo);
	fprintf(res, "colour numbers written:"); for (int c : used) fprintf(res, " %d", c);
	fprintf(res, "\n0800-0FFF: reads %ld writes %ld; reads of 0400-07FF with something in bits 4-7: %ld\n", ram8r, ram8w, hi_nib);
	fclose(res); fclose(dif); fclose(au); if (vid) fclose(vid); if (hf) fclose(hf); return 0;
}
