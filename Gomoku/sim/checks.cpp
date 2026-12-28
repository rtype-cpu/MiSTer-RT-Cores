// checks rom pause frames pauses seed script     random pauses against the same run without: memory, writes and sound must be the same
// checks rom coins <coin1|coin2|service> <title|play> presses     each press must give one credit
#include "Vtop.h"
#include "Vtop___024root.h"
#include "verilated.h"
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <fstream>
#include <map>
#include <memory>
#include <random>
#include <sstream>
#include <string>
#include <thread>
#include <vector>
#define B(x) r->top__DOT__board__DOT__##x
#define MEM(m) B(m##__DOT__mem)
static std::vector<unsigned char> rom(0x7340);
struct Machine {
	VerilatedContext c; std::unique_ptr<Vtop> t; Vtop___024root *r;
	Machine() { t.reset(new Vtop(&c)); r = t->rootp; t->sw = 0x1000; t->reset = 1; for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); } t->rom_wr = 0; t->clk = 0; t->eval(); while (!B(vbl_start)) tick(); tick(); t->reset = 0; }
	void tick() { bool m = t->m_step_o; t->clk = 0; t->m_clk = 0; t->eval(); t->clk = 1; t->m_clk = m; t->eval(); }
	void run(double s) { for (long n = lround(s * 12288000); n > 0; n--) tick(); }
};
static void mix(unsigned long &h, unsigned v) { h = (h ^ v) * 1099511628211ul; }
typedef std::vector<unsigned long> Trace;
static void trace(Trace &o, int frames, int pauses, int seed, const char *script, long *paused, long *inside)
{
	Machine m; auto *t = m.t.get(); auto *r = m.r; std::mt19937 g(seed); std::multimap<int, std::pair<std::string, int>> in;
	std::ifstream f(script); std::string l; while (std::getline(f, l)) { std::istringstream s(l); int fr; std::string n, x; if (s >> fr >> n >> x) in.insert({fr, {n, (int)strtol(x.c_str(), 0, 0)}}); }
	const long F = 384 * 264 * 2; unsigned long h = 1469598103934665603ul; int fr = 0; long T = 0, next = pauses ? F : -1, stop = -1; int left = pauses; bool prun = true;
	auto apply = [&]() { auto q = in.equal_range(fr); for (auto i = q.first; i != q.second; ++i) { auto &p = i->second; if (p.first == "dsw") t->sw = p.second; else if (p.first == "joy1") t->joy1 = p.second; else t->joy2 = p.second; } };
	apply();
	while (fr < frames) {
		if (T == next && left) { t->pause = 1; left--; stop = T + 1 + g() % (12 * F); }
		if (T == stop) { t->pause = 0; next = T + 1 + g() % (2 * (frames - 60) / pauses * F); }
		bool run = B(run); if (run != prun) { if (!run) (*inside)++; prun = run; }
		if (!run) (*paused)++; else { mix(h, t->audio); if (B(wr)) { mix(h, B(a)); mix(h, B(dout)); } }
		if (run && B(vbl_start)) {
			for (int i = 0; i < 0x800; i++) mix(h, MEM(main_ram)[i]); for (int i = 0; i < 0x400; i++) { mix(h, MEM(tile_ram)[i]); mix(h, MEM(attr_ram)[i]); } for (int i = 0; i < 0x100; i++) mix(h, MEM(cell_ram)[i]);
			o.push_back(h); fr++; apply();
		}
		m.tick(); T++;
	}
}
int main(int argc, char **argv)
{
	FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) return 2; fclose(f);
	if (!strcmp(argv[2], "pause")) {
		int n = atoi(argv[3]), p = atoi(argv[4]), seed = atoi(argv[5]); Trace a, b; long pa = 0, pb = 0, ia = 0, ib = 0;
		std::thread x([&] { trace(a, n, 0, seed, argv[6], &pa, &ia); }); trace(b, n, p, seed, argv[6], &pb, &ib); x.join();
		size_t i = 0; while (i < a.size() && a[i] == b[i]) i++;
		printf("%s seed %d: %d pauses asked, %ld taken, %.1f s paused; %zu of %zu pictures with the same memory, writes and sound\n", argv[6], seed, p, ib, pb / 12288000., i, a.size()); return i != a.size();
	}
	int key = !strcmp(argv[3], "coin1") ? 128 : !strcmp(argv[3], "coin2") ? 256 : 512, n = atoi(argv[5]), bad = 0; bool play = !strcmp(argv[4], "play");
	Machine m; auto *t = m.t.get(); auto *r = m.r; std::mt19937 g(key + play); auto bcd = [&]() { int v = MEM(main_ram)[0x132]; return (v >> 4) * 10 + (v & 15); };
	auto press = [&](int k, double s) { t->joy1 = k; m.run(s); t->joy1 = 0; };
	m.run(9);
	if (play) { press(key, .1); m.run(.3); press(32, .1); m.run(6); }
	int start = bcd();
	for (int i = 0; i < n; i++) {
		double s = .02 * pow(100., double(i) / (n - 1)); m.run((g() % 100000) / 1e6); int b = bcd(); press(key, s); m.run(.08); int e = bcd();
		if (e != b + 1) { bad++; printf("press of %.3f s: credits %d to %d\n", s, b, e); }
	}
	printf("%s %s: %d presses of 0.02 to 2 s, credits %d to %d, %d wrong\n", argv[3], argv[4], n, start, bcd(), bad); return bad;
}
