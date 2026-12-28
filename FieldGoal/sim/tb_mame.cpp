// Runs the board with MAME's interrupt times and processor clock and compares memory and picture with a recording of mame.lua
// tb rom.bin frames prefix [every=n] [in0=hex] [in1=hex] [script=file] [stop=1]
#include "Vfgoal_board.h"
#include "Vfgoal_board___024root.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>
#include <map>
#include <vector>
#include <algorithm>
typedef uint8_t u8; typedef uint32_t u32;
static Vfgoal_board *t; static Vfgoal_board___024root *r;
static void ck() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); }
static long cyc = 0; static long steps[4];
static FILE *lg; static long seen[256]; static int where[256]; static long at[65536]; // instructions at each address
// MAME takes an interrupt before the next instruction, also right after CLI; the real processor looks one cycle earlier
static void now_irq() { if (r->fgoal_board__DOT__cpu__DOT__st == 0 && (r->fgoal_board__DOT__cpu__DOT__nmi_p || (r->fgoal_board__DOT__irq && !r->fgoal_board__DOT__cpu__DOT__i))) r->fgoal_board__DOT__cpu__DOT__intr = 1; }
static void cpu() { t->sim_ce = 0; ck(); ck(); if (lg) { int a = r->fgoal_board__DOT__cpu__DOT__addr; if (r->fgoal_board__DOT__cpu__DOT__vma) { if (r->fgoal_board__DOT__cpu__DOT__rw) { if (a >= 0xf8 && a < 0x100) fprintf(lg, "%ld A %04x 00\n", cyc, a); }
	else if (a >= 0xf8 && a < 0x100) fprintf(lg, "%ld W %04x %02x\n", cyc, a, r->fgoal_board__DOT__cpu__DOT__dout);
	else if (a >= 0x8000 && a < 0x8003) fprintf(lg, "%ld W %04x %02x\n", cyc, a, r->fgoal_board__DOT__cpu__DOT__dout); } }
	if (r->fgoal_board__DOT__cpu__DOT__st == 0 && !r->fgoal_board__DOT__cpu__DOT__intr) seen[r->fgoal_board__DOT__cpu__DOT__din]++, at[r->fgoal_board__DOT__cpu__DOT__pc]++, where[r->fgoal_board__DOT__cpu__DOT__din] = r->fgoal_board__DOT__cpu__DOT__pc;
	t->sim_ce = 1; ck(); t->sim_ce = 0; cyc++; now_irq(); }
int main(int c, char **v) {
	std::string cnt; int skip = 9; FILE *bl = nullptr;
	int frames = atoi(v[2]), every = 4, stop = 0; std::string pre = v[3], sc; int in0 = 0x5d, in1 = 0x3f;
	for (int i = 4; i < c; i++) { std::string s = v[i]; auto e = s.find('='); std::string k = s.substr(0, e), x = s.substr(e + 1);
		if (k == "every") every = stoi(x); if (k == "in0") in0 = stoi(x, 0, 16); if (k == "in1") in1 = stoi(x, 0, 16); if (k == "script") sc = x; if (k == "stop") stop = stoi(x); if (k == "skip") skip = stoi(x); if (k == "ball") bl = fopen(x.c_str(), "w"); if (k == "count") cnt = x; if (k == "log") lg = fopen(x.c_str(), "w"); }
	in0 |= 0x80; in1 |= 0x0e;
	struct S { std::string k; int x; }; std::multimap<int, S> script;
	if (sc.size()) { FILE *f = fopen(sc.c_str(), "r"); int a, x; char k[32], l[200]; while (fgets(l, 200, f)) if (sscanf(l, "%d %31s %d", &a, k, &x) == 3) script.insert({a, {k, x}}); fclose(f); }
	t = new Vfgoal_board; r = t->rootp;
	t->reset = 1; t->in0 = in0; t->in1 = in1 & 0x7f; t->pad1 = t->pad2 = 128;
	FILE *f = fopen(v[1], "rb"); int ch, a = 0; while ((ch = fgetc(f)) != EOF) { t->rom_wr = 1; t->rom_addr = a++; t->rom_data = ch; ck(); } fclose(f); t->rom_wr = 0;
	for (int i = 0; i < 20; i++) ck();
	FILE *raw = popen(("gzip -dc " + pre + ".raw.gz").c_str(), "r"), *ram = popen(("gzip -dc " + pre + ".ram.gz").c_str(), "r"), *idx = fopen((pre + ".idx").c_str(), "r");
	std::vector<u32> mp(256 * 240), pic(256 * 240); std::vector<u8> mr(0xf0 + 0x300 + 0x2000); int have = -1; std::vector<int> ids; { int i; while (fscanf(idx, "%d", &i) == 1) ids.push_back(i); }   // the script gets each picture one frame late
	// MAME starts at line 256; the interrupt comes at lines 0, 128 and 256
	t->reset = 0; cpu(); cpu(); cpu();   // MAME fetches the reset vector in no time
	cyc = 0; int coin_old = 0, coin_now = 0; long badp = 0, badr = 0, nf = 0, np = 0, badpics = 0, badrams = 0; int lastcoin = 0; long edge = 0;
	int bxmin = 255, bxmax = 0, bymin = 255, bymax = 0; long hid = 0; std::map<int, long> cmap;
	auto level = [&](int i) { t->sim_irq = i; };
	for (int fr = 0; fr < frames; fr++) {
		long base = fr * 16775L;
		for (int k = 0; k < 3; k++) {
			long at = k == 2 ? base + 16775 : base + (k ? 135 : 7) * 16775L / 263;
			while (cyc < at) cpu();
			while (r->fgoal_board__DOT__cpu__DOT__st != 0) cpu();
			if (k < 2) { t->sim_v128 = k; }
			else t->sim_v128 = 0;
			if (k < 2 || 1) {
				// picture and memory belong to line 256, before its interrupt
				if (k == 2) {
					int id = fr + 1 < (int)ids.size() ? ids[fr + 1] : -1; if (id < 0) { printf("recording ends at %d\n", fr); goto end; }
					while (every < 100000 && have < id) { if (fread(mp.data(), 4, mp.size(), raw) != mp.size()) { printf("no picture\n"); goto end; } have++; }
					if (every < 100000 && fr % every == 0) {
						fread(mr.data(), 1, mr.size(), ram);
						int b = 0, first = -1; auto &w = r->fgoal_board__DOT__work__DOT__mem; auto &tv = r->fgoal_board__DOT__tvram__DOT__mem;
						for (int i = 0; i < 0x3f0; i++) { int ad = i < 0xf0 ? i : i + 0x10; if (w[ad] != mr[i]) { b++; if (first < 0) first = ad; if (badrams < 3 && b < 9) printf("   %04x: %02x MAME %02x\n", ad, w[ad], mr[i]); } }
						for (int i = 0; i < 0x2000; i++) if (tv[i] != mr[0x3f0 + i]) { b++; if (first < 0) first = 0x4000 + i; }
						nf++; badr += b; if (b) badrams++;
						if (b && badrams <= 12) printf("frame %d: %d bytes differ, first %04x, pc %04x\n", fr, b, first, r->fgoal_board__DOT__cpu__DOT__pc);
						// one picture with the processor stopped
						int x = 0, y = -1, on = 0; bool hb = true; std::fill(pic.begin(), pic.end(), 0);
						while (!(r->fgoal_board__DOT__v == 5 && r->fgoal_board__DOT__h == 0)) ck();
						for (long n = 0; n < 320L * 262 * 4; n++) { ck(); if (t->ce_pix) {
							if (t->hblank || t->vblank) { if (!hb) hb = true; }
							else { if (hb) { hb = false; y++; x = 0; } if (y < 240 && x < 256) pic[y * 256 + x] = t->rgb; x++; } } }
						int bp = 0, fx = -1, fy = -1;
						auto conv = [&](u32 m) -> u32 { m &= 0xffffff; if (m == 0x2e802e) return 0x007900; u32 o = 0; for (int s = 16; s >= 0; s -= 8) { int q = m >> s & 255; o |= (q == 0xff ? 0xff : q == 0xd8 ? 0x9e : q == 0x55 ? 1 : q == 0x2e ? 0 : 2) << s; } return o; };
						for (int j = 0; j < 240; j++) for (int i = 0; i < 248; i++) if (pic[j * 256 + i + 8] != conv(mp[j * 256 + i])) { bp++; if (fx < 0) { fx = i; fy = j + 16; } }
						for (int j = 0; j < 240; j++) for (int i = 248; i < 256; i++) if (mp[j * 256 + i] % 0x1000000 != 0x2e2e2e && mp[j * 256 + i] % 0x1000000 != 0x2e802e) hid++;
						np++; badp += bp; if (bp) badpics++;
						if (bp && badpics <= 12) printf("frame %d: %d dots differ, first x %d y %d: %06x MAME %06x ball %d %d\n", fr, bp, fx, fy, pic[(fy - 16) * 256 + fx + 8], mp[(fy - 16) * 256 + fx] & 0xffffff, r->fgoal_board__DOT__ball_x, r->fgoal_board__DOT__ball_y);
						int bx = r->fgoal_board__DOT__ball_x, by = r->fgoal_board__DOT__ball_y; if (by) { bxmin = std::min(bxmin, bx); bxmax = std::max(bxmax, bx); bymin = std::min(bymin, by); bymax = std::max(bymax, by); }
						if (stop && bp && fr == stop) for (int j = 0; j < 240; j++) { bool any = 0; for (int i = 0; i < 248; i++) any |= pic[j * 256 + i + 8] != conv(mp[j * 256 + i]); if (any) { printf("%3d ", j + 16); for (int i = 0; i < 248; i++) { u32 a = pic[j * 256 + i + 8], b = conv(mp[j * 256 + i]); putchar(a == b ? (a == 0x7900 || a == 0 ? '.' : '#') : (a == 0x7900 || a == 0) ? 'M' : 'C'); } printf("\n"); } }
						if (stop && b) { goto end; }
					}
				}
				if (k == 2) {
		auto g = script.equal_range(fr + 1);
		for (auto i = g.first; i != g.second; ++i) { auto &s = i->second; auto b = [&](int &p, int m) { p = s.x ? p & ~m : p | m; };
			if (s.k == "coin") b(in1, 2); if (s.k == "start1") b(in1, 4); if (s.k == "start2") b(in1, 8); if (s.k == "tilt") b(in0, 0x80);
			if (s.k == "pad1") t->pad1 = s.x; if (s.k == "pad2") t->pad2 = s.x; }
		t->in0 = in0; t->in1 = (in1 & 0x7d) | (t->in1 & 2);   // the coin only at the next interrupt
				}
				if (k == 2 && bl) fprintf(bl, "%d %d %d\n", fr, r->fgoal_board__DOT__ball_y, r->fgoal_board__DOT__ball_x);
				if (k != skip) level(1);
				ck(); level(0); ck();
				coin_now = (in1 >> 1 & 1);
				// the coin counts at an interrupt in MAME
				t->in1 = in1 & 0x7f; ck(); ck(); ck(); now_irq();
			}
		}
	}
end:
	for (size_t p = 0; p < cnt.size(); p += 5) { int a = std::stoi(cnt.substr(p, 4), 0, 16); printf("%04x: %ld times\n", a, at[a]); }
	for (int i : {0,2,3,4,5,0x12,0x13,0x14,0x15,0x18,0x1a,0x1c,0x1d,0x1e,0x1f,0x21,0x38,0x3a,0x3c,0x3d,0x41,0x42,0x45,0x4b,0x4e,0x51,0x52,0x55,0x5b,0x5e,0x61,0x62,0x65,0x6b,0x71,0x72,0x75,0x7b,0x83,0x87,0x8f,0x93,0x9d,0xa3,0xb3,0xc3,0xc7,0xcc,0xcd,0xcf,0xd3,0xdc,0xdd,0xe3,0xec,0xed,0xf3,0xfc,0xfd})
		if (seen[i]) printf("code %02x that the 6800 doesn't have: %ld times, last at %04x\n", i, seen[i], where[i]);
	printf("RESULT %d frames: memory %ld checks, %ld differ (%ld bytes); picture %ld checks, %ld differ (%ld dots); ball x %d-%d y %d-%d; dots in the 8 hidden columns %ld\n", frames, nf, badrams, badr, np, badpics, badp, bxmin, bxmax, bymin, bymax, hid);
	return 0;
}
