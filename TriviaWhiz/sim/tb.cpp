// Runs the board and writes the same log as cap.lua.
// tb rom frames outdir [key=value]
//   mame=1     never turned or blanked, inputs straight to the ports, as in MAME
//   script=f   lines "frame name value": in0 in1 in2 (ports, active low) or joy1 joy2 (pads), dsw flip pause reset
//   pix=n      every n-th picture     dsw= key= flip= skip=n
//   orig=1     the board's own line rate; mame=1 always has it
//   nvload=f nvsave=f  battery RAM from a file before the start, to a file at the end, through the port of the SD card
//   press=f    lines "frame mask ms delay [kind]": at that frame, delay ms later, a copy of the whole run presses these pad buttons (or in1 with mame=1)
//              for ms and prints how much credits= and coins= (addresses) rose, after= ms after the last one was used; expect= other number; procs=n copies at a time; the run itself has no press
//              kind 1: twice, 50 ms apart   2: during a pause of 0.4 s   3: five times, 50 ms apart
//   auto=n     presses by itself: 14 kinds each time the program has not read the port for 60 ms, and a random one about every n pictures
//   gaps=ms    print each time the program does not read the players' port for longer: picture where it ends, length
//   pauses=n   n random pauses of 1 to 10 pictures, the 5th of 10 s; times and counts in all files leave them out. seed= other moments
//   random=n   n random changes of position and line rate, with the processor in reset; checks every sync pulse
//   sync=1     only measures the sync for every entry of the position menu, both line rates
//   t0= t1=   write down these memory writes one by one
//   rnd=       first of the 3 bytes where the program keeps MAME's random bit (6671 in 6221-02)
//   line=      where the picture stands when the program starts
#include "Vtop.h"
#include "Vtop___024root.h"
#include <cstdio>
#include <sys/wait.h>
#include <unistd.h>
#include <cstdlib>
#include <cstring>
#include <fstream>
#include <map>
#include <random>
#include <set>
#include <sstream>
#include <string>
#include <vector>
#define B(x) r->top__DOT__board__DOT__##x
#define C(x) r->top__DOT__controls__DOT__##x
typedef unsigned char u8; typedef long long ll;
int main(int argc, char **argv)
{
	std::map<std::string, ll> o{{"dsw", 0xFE}, {"key", 2}, {"in0", 0x7F}, {"in1", 0xFF}, {"in2", 0xFF}, {"credits", 0x602b}, {"coins", 0x6058}, {"after", 300}};
	std::multimap<long, std::pair<std::string, ll>> sc;
	std::string nvl, nvs; struct P { long mask, ms, delay, kind; }; std::multimap<long, P> press; bool child = false; int kids = 0; ll on = 0, half = 0; int c0 = 0, n0 = 0; P me{}; long mefr = 0;
	for (int i = 4; i < argc; i++) {
		std::string s = argv[i]; size_t e = s.find('='); std::string k = s.substr(0, e), v = s.substr(e + 1);
		if (k == "script") { std::ifstream f(v); std::string l; while (std::getline(f, l)) { std::istringstream q(l); long fr; std::string n, x; if (q >> fr >> n >> x) sc.insert({fr, {n, strtoll(x.c_str(), 0, 0)}}); } }
		else if (k == "press") { std::ifstream f(v); std::string l; while (std::getline(f, l)) { std::istringstream q(l); long a, b, c, d, e = 0; if (q >> a >> b >> c >> d) { q >> e; press.insert({a, {b, c, d, e}}); } } }
		else if (k == "nvload") nvl = v; else if (k == "nvsave") nvs = v;
		else o[k] = strtoll(v.c_str(), 0, 0);
	}
	std::vector<u8> rom(0x5C000); FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) return 2; fclose(f);
	long frames = atol(argv[2]); std::string dir = argv[3];
	FILE *log = fopen((dir + "/log.txt").c_str(), "w"), *ram = popen(("gzip -1 > " + dir + "/ram.gz").c_str(), "w"), *pix = popen(("gzip -1 > " + dir + "/pix.gz").c_str(), "w"), *au = fopen((dir + "/audio.s16").c_str(), "wb");
	auto *t = new Vtop; auto *r = t->rootp;
	auto apply = [&]() { t->as_mame = t->raw = o["mame"]; t->raw0 = o["in0"]; t->raw1 = o["in1"]; t->raw2 = o["in2"]; t->joy1 = o["joy1"]; t->joy2 = o["joy2"]; t->dsw = o["dsw"]; t->osd_flip = o["flip"]; t->longer = !o["mame"] && !o["orig"]; t->h_adj = o["h"]; t->v_adj = o["v"]; t->pause = o["pause"]; t->reset = o["reset"]; t->key = o["key"]; };
	auto tick = [&]() { bool c = t->cpu_step, y = t->ay_step; t->clk = t->cpu_clk = t->ay_clk = 0; t->eval(); t->clk = 1; t->cpu_clk = c; t->ay_clk = y; t->eval(); };
	apply(); t->reset = 1;
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); } t->rom_wr = 0;
	if (!nvl.empty()) { FILE *n = fopen(nvl.c_str(), "rb"); if (!n) return 3; for (int i = 0; i < 2048; i++) { t->nv_addr = i; t->nv_din = fgetc(n); t->nv_wr = 1; tick(); } t->nv_wr = 0; fclose(n); }
	for (int i = 0; i < 64; i++) tick();
	if (o["random"]) {                        // every pulse must be whole and outside the picture, every picture have 268 lines
		std::mt19937 rng(o["seed"] + 1); long n = o["random"], done = 0, bad = 0, pics = 0, lines = 0, lh = 0; bool ph = t->hsync, pv = t->vsync, seen = false; long h0 = 0, v0 = 0, w = 0; long lv = 0; ll next = 20000, c = 0; std::set<std::string> kinds;
		t->reset = 1;
		while (done < n || c < next) {
			if (c == next) { o["h"] = rng() % 16; o["v"] = rng() % 16; o["orig"] = rng() % 2; o["flip"] = rng() % 2; apply(); t->reset = 1; done++; next = c + 1 + rng() % 1000000; }
			tick(); c++; if (!t->ce_pix) continue; w++;
			if (t->hsync && !ph) { long p = w - h0; if (h0 && (p < 500 || p > 750)) { bad++; kinds.insert("line of " + std::to_string(p)); } h0 = w; lines++; }
			if (!t->hsync && ph && h0 && w - h0 != 48) { bad++; kinds.insert("hsync of " + std::to_string(w - h0)); }
			if (t->vsync && !pv) { if (seen && (lines - lv < 258 || lines - lv > 278)) { bad++; kinds.insert("picture of " + std::to_string(lines - lv)); } lv = lines; v0 = w; seen = true; pics++; }
			if (!t->vsync && pv && seen) { long k = lines - lv; if (k != 3) { bad++; kinds.insert("vsync of " + std::to_string(k)); } }
			if ((t->hsync && !t->hblank) || (t->vsync && !t->vblank && !t->hblank)) { bad++; kinds.insert("pulse in the picture"); }
			ph = t->hsync; pv = t->vsync;
		}
		printf("%ld changes, %ld pictures, %ld lines, %ld faults\n", done, pics, lines, bad); for (auto &k : kinds) printf("  %s\n", k.c_str()); return bad != 0;
	}
	if (o["sync"]) {                          // the processor stands still in reset
		long bad = 0, all = 0;
		for (int orig = 0; orig < 2; orig++) { std::set<std::string> seen; for (int h = 0; h < 16; h++) for (int v = 0; v < 16; v++) {
			o["orig"] = orig; o["h"] = h; o["v"] = v; apply(); t->reset = 1; for (long i = 0; i < 700000; i++) tick(); std::set<long> hw, hp, vw, vp; long n = 0, over = 0, h0 = 0, v0 = 0, hc = 0, vc = 0; bool ph = t->hsync, pv = t->vsync;
			for (long i = 0; i < 20000000 / 59 * 5; i++) {
				tick(); if (!t->ce_pix) continue; n++;
				if (t->hsync && !ph) { if (++hc > 300) hp.insert(n - h0); h0 = n; } if (!t->hsync && ph && hc > 300) hw.insert(n - h0);
				if (t->vsync && !pv) { if (++vc > 2) vp.insert(n - v0); v0 = n; } if (!t->vsync && pv && vc > 2) vw.insert(n - v0);
				if (hc > 300 && ((t->hsync && !t->hblank) || (t->vsync && !t->vblank && !t->hblank))) over++;
				ph = t->hsync; pv = t->vsync;
			}
			long H = orig ? 616 : 632; bool ok = hw == std::set<long>{48} && hp == std::set<long>{H} && vw == std::set<long>{3 * H} && vp == std::set<long>{268 * H} && !over; all++; bad += !ok;
			if (!ok) printf("orig %d h %d v %d: hsync %ld of %ld, %zu widths, vsync %ld of %ld, %zu widths, %ld dots in the picture\n", orig, h, v, *hw.begin(), *hp.begin(), hw.size(), vw.empty() ? 0 : *vw.begin(), vp.empty() ? 0 : *vp.begin(), vw.size(), over);
		} printf("orig %d: %.3f kHz %.3f Hz\n", orig, 10000.0 / (orig ? 616 : 632), 1e7 / (orig ? 616 : 632) / 268); }
		printf("%ld of %ld places have whole pulses outside the picture\n", all - bad, all); return bad != 0;
	}
	if (o.count("line")) while (B(video__DOT__crtc__DOT__line) != o["line"] || B(video__DOT__crtc__DOT__hcc) != o["hcc"]) tick();
	apply();
	auto &wram = B(ram__DOT__mem); auto &vram = B(video__DOT__vram__DOT__mem), &aram = B(video__DOT__aram__DOT__mem); auto &pal = B(video__DOT__palette__DOT__mem);
	unsigned wh = 0; long wn = 0, ws = 0; if (!o.count("rnd")) o["rnd"] = 0x6681;
	int ac = o["credits"] & 2047, an = o["coins"] & 2047; ll clk = 0, acc = 0, lastpoll = 0, idle = 0; long fr = 0, every = o.count("pix") ? o["pix"] : 1; std::vector<u8> img, d; bool pv = B(video__DOT__crtc__DOT__line) >= 256, pvb = t->vblank, phb = 1, phs = 0, pvs = 0, plock = 0; bool want = false;
	ll hs0 = 0, hsp = 0, hsw = 0, vs0 = 0, vsp = 0, vsw = 0; long w = 0, wd = 0, lines = 0, ht = 0; std::set<std::string> geo; long lost = 0; int pa = -1;
	std::mt19937 rng(o["seed"] + 1); ll real = 0, early = 0, npause = o["pauses"], pgap = npause ? frames * 2 * 338000 / npause : 1, pnext = rng() % pgap; int pk = 0;
	auto outs = [&]() { return (unsigned long long)t->rgb << 4 | t->hblank << 3 | t->vblank << 2 | t->hsync << 1 | t->vsync; };
	auto spawn = [&](P q) {
		if (child) return; while (kids >= (o.count("procs") ? o["procs"] : 1)) { wait(nullptr); kids--; }
		fflush(stdout); mefr = fr; me = q; if (fork() == 0) { child = true; c0 = wram[ac]; n0 = wram[an]; on = real + 1 + me.delay * 20000 + (me.kind == 2 ? 1000000 : 0); } else kids++; };
	while (fr < frames) {
		u8 pc = t->ce_pix; unsigned long long pv0 = outs(); tick(); if (!B(still)) clk++; real++;
		if (!pc && outs() != pv0) early++;                 // the picture must stand still until the clock that takes it
		if (npause && real >= pnext) { if (!t->pause) { o["pause"] = 1; pk++; pnext = real + (pk == 5 ? 200000000LL : 20000 + rng() % 3340000); } else { o["pause"] = 0; pnext = real + rng() % pgap; npause--; } apply(); }
		if (!child && B(poll)) { if (o["gaps"] && clk - lastpoll > o["gaps"] * 20000) printf("gap %ld %lld ms\n", fr, (clk - lastpoll) / 20000); lastpoll = clk; }
		if (o["auto"] && !child && !B(still) && fr > 200 && clk - lastpoll == 1200000) for (long k = 0; k < 4; k++) for (long ms : {20, 100, 200, 500}) for (long m : {512, 1024}) if (k == 0 || ms == 100) spawn({m, ms, 0, k});   // while the program does not look
		if (child) {
			ll per = me.ms * 20000 + 1000000, x = real - on; int times = me.kind == 1 ? 2 : me.kind == 3 ? 5 : 1; bool p = x >= 0 && x < per * times && x % per < me.ms * 20000;
			if (p != half) { half = p; if (o["mame"]) o["in1"] = p ? 0xFF & ~me.mask : 0xFF; else o["joy1"] = p ? me.mask : 0; apply(); }
			if (me.kind == 2 && x == -1000000) { o["pause"] = 1; apply(); } if (me.kind == 2 && x == 7000000) { o["pause"] = 0; apply(); }
			if (x < per * times || C(slot1__DOT__busy) || C(slot2__DOT__busy) || C(slot1__DOT__more) || C(slot2__DOT__more) || t->pause || ((wram[ac] - c0 & 255) < (o.count("expect") ? o["expect"] : times) && x < 240000000)) idle = real;
			if (real - idle > o["after"] * 20000 || x > 300000000) {
				int n = wram[an] - n0 & 255, e = o.count("expect") ? o["expect"] : times; printf("%s %ld %ld %ld %ld kind %ld credits %d coins %d of %d, %.2f s\n", n == e && (wram[ac] - c0 & 255) == e ? "ok" : "BAD", mefr, me.mask, me.ms, me.delay, me.kind, wram[ac] - c0 & 255, n, e, x / 20e6);
				fflush(stdout); _exit(0); }
			continue;
		}
		if (!child && (B(mwr) || B(iow))) {
			unsigned a = B(a), v = B(cpu_do);
			if (B(mwr) && a >= 0x6780 && a < 0x6800) ws++;       // the stack is only counted, see cap.lua
			else if (B(mwr)) { unsigned d = (a >= o["rnd"] && a < o["rnd"] + 3) ? v & 0x7f : v; wh = wh * 31 + a * 257 + d; if (wn >= o["t0"] && wn < o["t1"]) fprintf(log, "X %lld %04x %02x\n", clk / 8, a, v); if (++wn % 1000 == 0) fprintf(log, "W %lld %ld %08x %ld\n", clk / 8, wn, wh, ws); }
			if (B(iow)) fprintf(log, "i %lld %04x %02x\n", clk / 8, a, v);
			else if (a < 0x6000 || (a >= 0x6800 && a < 0xE800) || (a >= 0xFC00)) fprintf(log, "m %lld %04x %02x\n", clk / 8, a, v);
		}
		if (!B(still) && (acc += 48000) >= 20000000) { acc -= 20000000; short s = t->audio; fwrite(&s, 2, 1, au); }
		bool nv = B(video__DOT__crtc__DOT__line) >= 256;
		if (B(still)) { }
		else if (nv && !pv && o["skip"]) o["skip"] = 0;
		else if (nv && !pv) {
			fprintf(log, "F %lld %ld %d\n", clk / 8, fr, (int)t->lockout);
			auto w = press.equal_range(fr); for (auto i = w.first; i != w.second && !child; ++i) spawn(i->second);
			if (o["auto"] && fr > 200 && rng() % o["auto"] == 0) spawn({rng() % 2 ? 512 : 1024, (long)(20 + (rng() % 3 ? rng() % 380 : rng() % 1980)), (long)(rng() % 17), (long)(rng() % 4)});
			if (child) continue;
			d.clear(); for (int i = 0; i < 2048; i++) d.push_back(wram[i]); for (int i = 0; i < 2048; i++) d.push_back(aram[i]); for (int i = 0; i < 2048; i++) d.push_back(vram[i]); for (int i = 0; i < 1024; i++) d.push_back(pal[i]);
			fwrite(d.data(), 1, d.size(), ram);
			want = fr % every == 0; fr++;
			auto q = sc.equal_range(o["mame"] ? fr - 1 : fr);   // MAME gives an input to the program one picture later
			 for (auto i = q.first; i != q.second; ++i) o[i->second.first] = i->second.second; apply();
		}
		pv = nv;
		if (!t->ce_pix) continue;
		if (t->hsync && !phs) { hsp = clk - hs0; hs0 = clk; } if (!t->hsync && phs) hsw = clk - hs0;
		if (t->vsync && !pvs) { vsp = clk - vs0; vs0 = clk; } if (!t->vsync && pvs) vsw = clk - vs0; phs = t->hsync; pvs = t->vsync;
		if (!t->hblank && !t->vblank) { unsigned c = t->rgb; u8 q = (c >> 23 & 1) | (c >> 14 & 2) | (c >> 5 & 4); if (!(c & 0x808080)) q = (c >> 16 & 1) | (c >> 7 & 2) | (c << 2 & 4); else q |= 8; img.push_back(q); w++; }
		if (t->hblank && !phb && w) { wd = w; w = 0; lines++; } phb = t->hblank;
		if (t->vblank && !pvb) {
			ht = lines; lines = 0; char g[200]; snprintf(g, 200, "%.3f kHz %.3f Hz, hsync %.2f us, vsync %.1f lines, %ld x %ld", 20000.0 / hsp, 20e6 / vsp, hsw / 20.0, (double)vsw / hsp, wd, ht); if (fr > 3) geo.insert(g);
			if (want) { if (img.size() == 131072) fwrite(img.data(), 1, img.size(), pix); else { lost++; img.assign(131072, 255); fwrite(img.data(), 1, img.size(), pix); } } want = false; img.clear(); w = 0;
		}
		pvb = t->vblank;
	}
	if (!nvs.empty()) { FILE *n = fopen(nvs.c_str(), "wb"); for (int i = 0; i < 2048; i++) { t->nv_addr = i; tick(); tick(); tick(); fputc(t->nv_dout, n); } fclose(n); }
	while (kids-- > 0) wait(nullptr);
	fclose(log); pclose(ram); pclose(pix); fclose(au);
	for (auto &g : geo) printf("%s\n", g.c_str()); printf("%ld frames, %ld pictures of wrong size, picture changed too early %lld times, %d pauses\n", fr, lost, early, pk);
}
