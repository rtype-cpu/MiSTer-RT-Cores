// Checks of what the player can do at any moment.
//
//   tb_checks rom.bin game position <pictures> <moves> [seed]
//      moves the picture at random clocks and measures every sync pulse. Also
//      compares the picture read before and after the clock edge of ce_pix.
//   tb_checks rom.bin game run <pictures> <pauses> <script> <log> [seed]
//      plays a script with that many random pauses. Times in the script and in the
//      log are the game's own: without the time spent in a pause. So the log
//      of a run with pauses has to be the same as that of a run without, byte for byte.
//      It holds every sound write and a checksum of all memories 60 times per second.
//   tb_checks rom.bin game coins <credit address, hex> <from ms> [seed]
//      holds each coin button, through rtl/controls.sv, for 20, 100, 500 and 2000 ms and reads the credits.
//
// script: lines "milliseconds name value", names sys p1 p2 dsw1 dsw2
#include "Vtop.h"
#include "Vtop___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <map>
#include <random>
#include <string>
#include <vector>
#define B(x) t->rootp->top__DOT__board__DOT__##x

static Vtop *t;
static void tick()
{
	int c = t->count_o; bool rst = !B(rst_n);
	t->clk = 0; t->cpu_clk = 0; t->bus_clk = 0; t->eval();
	t->clk = 1; t->cpu_clk = rst || (c & 7) == 7; t->bus_clk = rst || (c & 7) == 4 || (c & 7) == 5; t->eval();
}
static void set(const std::string &n, int v)
{
	if (n == "sys") t->in_system = v; else if (n == "p1") t->in_p1 = v; else if (n == "p2") t->in_p2 = v;
	else if (n == "dsw1") t->dsw1 = v; else if (n == "dsw2") t->dsw2 = v; else { fprintf(stderr, "unknown name %s\n", n.c_str()); exit(2); }
}
template <class M> static unsigned hash(const M &m, size_t n, unsigned x) { for (size_t i = 0; i < n; i++) x = (x ^ m[i]) * 16777619u; return x; }

int main(int argc, char **argv)
{
	if (argc < 6) { fprintf(stderr, "see the head of tb_checks.cpp\n"); return 2; }
	t = new Vtop; int game = strtol(argv[2], 0, 0); std::string mode = argv[3];
	std::vector<unsigned char> rom(0x46000, 0);
	FILE *f = fopen(argv[1], "rb"); if (!f) { perror(argv[1]); return 2; }
	if (fread(rom.data(), 1, rom.size(), f) == 0) return 2;
	fclose(f);
	t->dsw1 = 0; t->dsw2 = 0xfc; t->game = game; t->reset = 1;
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); }
	t->rom_wr = 0; for (int i = 0; i < 200; i++) tick();
	t->reset = 0;
	const long PICTURE = 384 * 264 * 8;

	if (mode == "position") {
		long pics = atol(argv[4]), moves = atol(argv[5]); std::mt19937 rnd(argc > 6 ? atoi(argv[6]) : 1);
		long clk = 0, end = pics * PICTURE, hs_up = -1, vs_up = -1, next = rnd() % (2 * end / moves), n = 0, in_hs = 0, in_vs = 0;
		std::map<long, long> hw, vw, hp, vp; bool phs = t->hsync, pvs = t->vsync, first = true;
		long dots = 0, other = 0; std::vector<unsigned> before, after; bool pvb = true; long shots = 0, badshots = 0;
		while (clk < end) {
			if (clk == next) { t->h_adj = rnd() & 15; t->v_adj = rnd() & 15; n++; in_hs += t->hsync; in_vs += t->vsync; next += 1 + rnd() % (2 * end / moves); }
			bool ce = t->ce_pix; unsigned r0 = t->rgb; bool de0 = !t->hblank && !t->vblank, vb0 = t->vblank;
			unsigned rgb = t->rgb, sig = t->hblank | t->vblank << 1 | t->hsync << 2 | t->vsync << 3;
			tick(); clk++;
			if (!ce && (rgb != t->rgb || sig != (t->hblank | t->vblank << 1 | t->hsync << 2 | t->vsync << 3u))) other++;       // may change at ce_pix only
			if (ce) {
				dots++;
				if (de0) before.push_back(r0);
				if (!t->hblank && !t->vblank) after.push_back(t->rgb);
				if (vb0 && !pvb) { if (shots) badshots += before != after || before.size() != 256 * 224; shots++; before.clear(); after.clear(); }
				pvb = vb0;
			}
			if (t->hsync != phs) { if (t->hsync) { if (hs_up >= 0) hp[clk - hs_up]++; hs_up = clk; } else if (hs_up >= 0) hw[clk - hs_up]++; phs = t->hsync; }
			if (t->vsync != pvs) { if (t->vsync) { if (vs_up >= 0) vp[clk - vs_up]++; vs_up = clk; } else if (vs_up >= 0) vw[clk - vs_up]++; pvs = t->vsync; }
		}
		printf("%ld moves in %ld pictures, %ld inside a line pulse, %ld inside a picture pulse\n", n, pics, in_hs, in_vs);
		printf("line pulse, clocks:"); for (auto &i : hw) printf(" %ld (%ld times)", i.first, i.second);
		printf("\npicture pulse, clocks:"); for (auto &i : vw) printf(" %ld (%ld times)", i.first, i.second);
		printf("\nfrom line pulse to line pulse: %ld to %ld clocks, %ld pulses\n", hp.begin()->first, hp.rbegin()->first, [&] { long s = 0; for (auto &i : hp) s += i.second; return s; }());
		printf("from picture pulse to picture pulse: %ld to %ld lines, %ld pulses\n", vp.begin()->first / 3072, vp.rbegin()->first / 3072, [&] { long s = 0; for (auto &i : vp) s += i.second; return s; }());
		printf("outputs changing outside ce_pix: %ld of %ld clocks. Pictures read before and after the edge: %ld different of %ld\n", other, clk, badshots, shots - 1);
		return hw.size() != 1 || vw.size() != 1 || other || badshots;
	}
	if (mode == "run") {
		if (argc < 8) return 2;
		long pics = atol(argv[4]), pauses = atol(argv[5]); std::mt19937 rnd(argc > 8 ? atoi(argv[8]) : 1);
		std::multimap<long, std::pair<std::string, int>> ev; char ln[200], nm[20], val[20]; double ms;
		f = fopen(argv[6], "r"); if (!f) { perror(argv[6]); return 2; }
		while (fgets(ln, sizeof ln, f)) if (ln[0] != '#' && sscanf(ln, "%lf %19s %19s", &ms, nm, val) == 3) ev.insert({long(ms * 48000), {nm, (int)strtol(val, 0, 0)}});
		fclose(f); f = fopen(argv[7], "w");
		std::map<long, long> pa; long end = pics * PICTURE, clk = 0, real = 0, held = 0, during = 0;      // start -> length
		std::vector<long> presses; for (auto &e : ev) if (e.second.first == "sys" && (e.second.second & 7)) presses.push_back(e.first);
		for (long i = 0; i < pauses; i++) {
			long at = i % 3 == 0 && presses.size() ? presses[rnd() % presses.size()] + rnd() % 4000000 : 1000000 + (long)(rnd() / 4294967296.0 * (end - 2000000));
			pa[at] = 1 + rnd() % (3 * PICTURE);
		}
		int reg = 0, d1 = 0, d2 = 0; bool pay = false; auto e = ev.begin(); auto p = pa.begin(); long left = 0;
		while (clk < end) {
			while (e != ev.end() && e->first <= clk) { set(e->second.first, e->second.second); ++e; }
			if (left) { if (--left == 0) t->pause = 0; }
			else if (p != pa.end() && clk >= p->first && B(run)) { t->pause = 1; left = p->second; ++p; during += (t->in_system & 7) != 0; }
			bool run = B(run); if (B(mwr) && !run) held++;
			if (run) {
				double s = clk / 48e6;
				if (B(cmd_a)) fprintf(f, "%.8f cmda %02X\n", s, (int)B(mdo));
				if (B(cmd_b)) fprintf(f, "%.8f cmdb %02X\n", s, (int)B(mdo));
				if (B(cmd_c)) fprintf(f, "%.8f cmdc %02X\n", s, (int)B(mdo));
				if (B(cmd_gong)) fprintf(f, "%.8f cmdg %02X\n", s, (int)B(mdo));
				if (d1 != B(dac1)) fprintf(f, "%.8f dac1 %02X\n", s, d1 = B(dac1));
				if (d2 != B(dac2)) fprintf(f, "%.8f dac2 %02X\n", s, d2 = B(dac2));
				bool ay = B(ay_on); if (ay && !pay) { if (B(ay_reg)) reg = B(ay_d) & 15; else fprintf(f, "%.8f ay%X %02X\n", s, reg, (int)B(ay_d)); } pay = ay;
				if (clk % 800000 == 0) {
					unsigned x = 2166136261u;
					x = hash(B(work_ram__DOT__mem), 4096, x); x = hash(B(chr_ram__DOT__mem), 1024, x); x = hash(B(col_ram__DOT__mem), 1024, x);
					x = hash(B(bg_ram__DOT__mem), 2048, x); x = hash(B(obj_ram__DOT__mem), 1024, x);
					fprintf(f, "%.8f memory %08X scroll %02X %02X sound level %09lX program at %04X\n", s, x, (int)B(scroll_x), (int)B(scroll_y), (unsigned long)B(level), (int)B(ma));
				}
			}
			tick(); real++; if (run) clk++;
		}
		fclose(f); printf("%zu pauses, %ld of them during a coin press, %.2f s of play, %.2f s with the pauses, writes with the game stopped: %ld\n", pa.size() - std::distance(p, pa.end()), during, clk / 48e6, real / 48e6, held);
		return 0;
	}
	if (mode == "coins") {
		int cr = strtol(argv[4], 0, 16); long clk = 0, at = atol(argv[5]) * 48000L; std::mt19937 rnd(argc > 6 ? atoi(argv[6]) : 1); int bad = 0;
		auto to = [&](long c) { while (clk < c) { tick(); clk++; } };
		to(at); int now = B(work_ram__DOT__mem)[cr]; printf("credits at start %02X\n", now);
		for (int bit : {1, 2, 4}) for (int ms : {20, 100, 500, 2000}) for (int k = 0; k < (ms == 20 ? 5 : 1); k++) {
			to(clk + rnd() % PICTURE); t->joy = bit == 1 ? 1 << 8 : bit == 2 ? 1 << 11 : 1 << 9; to(clk + ms * 48000L); t->joy = 0; to(clk + 250 * 48000L);
			int c = B(work_ram__DOT__mem)[cr], d = (c >> 4) * 10 + (c & 15) - (now >> 4) * 10 - (now & 15);
			printf("%s %4d ms: %02X -> %02X %s\n", bit == 1 ? "coin 1" : bit == 2 ? "coin 2" : "service", ms, now, c, d == 1 ? "ok" : "NOT ONE"); bad += d != 1; now = c;
		}
		printf("%s\n", bad ? "FAILED" : "all ok"); return bad != 0;
	}
	return 2;
}
