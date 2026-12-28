// Plays a script without and with random pauses, or inserts coins of random length.
//   test_pause rom frames pauses [key=value ...]     keys: t9000 dsw sys a b nv script seed coins long
// The script runs on the game's own frames. Port accesses with their CPU cycle, sound samples and live
// pictures (as they stand just before ce_pix) must be the same with pauses. The first pause lasts 11 s.
// coins=<n>: n coins of 0.02 to 2 s with pauses at random moments, prints the memory that counts them.
#include "Vtristar_board.h"
#include "Vtristar_board___024root.h"
#include "verilated.h"
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <map>
#include <random>
#include <string>
#include <vector>
#include <fstream>
#include <sstream>
typedef std::vector<unsigned char> bytes;
static bytes load(const char *n, size_t size) { bytes d(size); FILE *f = fopen(n, "rb"); if (!f) { perror(n); exit(2); } size_t g = fread(d.data(), 1, size, f); (void)g; fclose(f); return d; }
struct Out { std::vector<unsigned long long> io, pic, snd; bytes ram; long real = 0, paused = 0, longest = 0, mixed = 0, stoppedw = 0; };
std::map<std::string, long> o0 = {{"t9000",0},{"dsw",0},{"sys",0xfc},{"a",0xff},{"b",0xff},{"flip",0},{"seed",1},{"coins",0},{"port",0},{"mask",1},{"high",1}};
std::multimap<long, std::pair<std::string,long>> script; std::string nv;

static Out play(const bytes &rom, long frames, int pauses)
{
	Out o; auto opt = o0; auto *t = new Vtristar_board; auto *r = t->rootp; std::mt19937 rnd(opt["seed"]);
	auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	bool coin = false;
	auto apply = [&]() { long s[3] = {opt["sys"], opt["a"], opt["b"]}; if (opt["coins"]) { if (coin == (bool)opt["high"]) s[opt["port"]] |= opt["mask"]; else s[opt["port"]] &= ~opt["mask"]; }
		t->dsw = opt["dsw"]; t->in_system = s[0]; t->in_a = s[1]; t->in_b = s[2]; t->osd_flip = opt["flip"]; t->t9000 = opt["t9000"]; };
	apply(); t->reset = 1; t->pause = 0;
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); } t->rom_wr = 0;
	if (nv.size()) { auto d = load(nv.c_str(), 4096); for (int i = 0; i < 4096; i++) { t->nv_we = 1; t->nv_addr = i; t->nv_din = d[i]; tick(); } t->nv_we = 0; }
	for (int i = 0; i < 2000; i++) tick();
	t->reset = 0;
	const long FC = 352L * 258 * 8 / STEPS; long clk = 0, cyc = 0, fr = 0, gap = frames * FC / (pauses + 1);
	long on = pauses ? (opt["coins"] ? 540 : 200) * FC + rnd() % FC : -1, off = -1, n = 0;
	long con = 520 * FC, coff = -1, cn = 0; unsigned long long h = 14695981039346656037ULL; bool live = false, pvb = true, pio = false, prun = true, seen = false; unsigned long long lw = 0;
	while (fr < frames) {
		if (clk == on) { t->pause = 1; long len = n == 0 ? 666 * FC : 1 + rnd() % (n % 4 == 0 ? FC / 4 : 90 * FC); off = clk + len; if (len > o.longest) o.longest = len; n++; }
		if (clk == off) { t->pause = 0; on = n < pauses ? clk + 1 + rnd() % (opt["coins"] ? 60 * FC : 2 * gap) : -1; }
		if (opt["coins"] && clk == con && cn < opt["coins"]) { coin = true; cn++; double s = 0.02 * pow(100.0, (rnd() % 1000) / 999.0); coff = clk + (long)(s * 60.56 * FC); apply(); }
		if (opt["coins"] && clk == coff) { coin = false; con = clk + 25 * FC + rnd() % (20 * FC); apply(); }
		// what the video output takes at this edge
		if (t->ce_pix) {
			if (!t->hblank && !t->vblank) h = (h ^ t->rgb) * 1099511628211ULL;
			if (pvb && !t->vblank) { live = true; h = 14695981039346656037ULL; }
			if (!t->vblank && t->stopped) live = false;
			if (!pvb && t->vblank && live) o.pic.push_back(h);
			pvb = t->vblank;
		}
		bool cen = r->tristar_board__DOT__cpu_cen_p, ay = r->tristar_board__DOT__ay_cen, was = !t->stopped;
		tick(); clk++; o.paused += !was;
		if (cen) cyc++;
		if (ay) o.snd.push_back((unsigned short)t->audio);
		if (!was && !t->stopped) o.stoppedw++;
		bool io = !r->tristar_board__DOT__iorq_n && r->tristar_board__DOT__m1_n && (!r->tristar_board__DOT__rd_n || !r->tristar_board__DOT__wr_n);
		if (io) { bool w = !r->tristar_board__DOT__wr_n; lw = (r->tristar_board__DOT__a & 255) | (unsigned long long)((w ? r->tristar_board__DOT__cpu_do : r->tristar_board__DOT__cpu_di)) << 8 | (unsigned long long)w << 16; }
		if (!io && pio) o.io.push_back(lw | (unsigned long long)cyc << 17);
		pio = io;
		bool v = r->tristar_board__DOT__v256;
		if (v && !seen && !t->stopped) { fr++; auto q = script.equal_range(fr); for (auto i = q.first; i != q.second; ++i) opt[i->second.first] = i->second.second; apply(); }
		seen = v;
	}
	o.real = clk; if (opt["coins"]) printf("%ld coins put in, %ld pauses\n", cn, n);
	auto &ram = r->tristar_board__DOT__ram__DOT__mem; (void)prun;
	for (size_t i = 0; i < sizeof(ram) / sizeof(ram[0]); i++) o.ram.push_back(ram[i]);
	return o;
}
template <class T> static bool same(const char *n, const T &a, const T &b) { size_t i = 0; while (i < a.size() && i < b.size() && a[i] == b[i]) i++; bool ok = i == a.size() && i == b.size(); printf("  %zu of %zu %s equal%s\n", i, a.size(), n, ok ? "" : "  <-- DIFFERENT"); return ok; }

int main(int argc, char **argv)
{
	long frames = atol(argv[2]); int pauses = atoi(argv[3]);
	for (int i = 4; i < argc; i++) { std::string a = argv[i]; size_t e = a.find('='); std::string k = a.substr(0, e), v = a.substr(e + 1);
		if (k == "nv") nv = v; else if (k == "script") { std::ifstream f(v); long fr; std::string n, x; while (f >> fr >> n >> x) script.insert({fr, {n, strtol(x.c_str(), 0, 0)}}); } else o0[k] = strtol(v.c_str(), 0, 0); }
	auto rom = load(argv[1], 0x8020);
	if (o0["coins"]) { auto b = play(rom, frames, pauses); for (auto x : b.ram) printf("%02x", x); puts(""); return 0; }
	auto a = play(rom, frames, 0), b = play(rom, frames, pauses);
	double hz = (o0["t9000"] ? 44236800. : 44000000.) / STEPS;
	printf("%d pauses, %.1f s in all, longest %.1f s\n", pauses, b.paused / hz, b.longest / hz);
	bool ok = same("port accesses with their CPU cycle", a.io, b.io) & same("sound samples", a.snd, b.snd) & same("live pictures", a.pic, b.pic) & same("bytes of memory", a.ram, b.ram);
	puts(ok ? "pauses leave no trace" : "PAUSES CHANGE THE GAME"); return !ok;
}
