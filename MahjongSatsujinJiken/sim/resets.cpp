// Resets at random moments: does the game come up each time, and is every byte right?
//   resets rom.bin tel=0|1 trials=n seed=n rlat=n load=0|1 fault=0|1
// A trial: a reset at a random moment of the running title. In every second trial another one follows at a random moment
// of the start-up. Then the game must start: all writes to the blitter as in the first, undisturbed start, and after the
// last of them the same frame buffer. All the time every byte the processor reads from ROM and every word of the SDRAM is
// compared with the ROM image.
#include "Vtop.h"
#include "Vtop___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <map>
#include <string>
#include <vector>
#define B(x) r->top__DOT__board__DOT__##x
int main(int argc, char **argv)
{
	if (argc < 2) return 2;
	std::map<std::string, long> o = {{"trials", 1}, {"seed", 1}, {"frames", 280}};
	for (int i = 2; i < argc; i++) { std::string a = argv[i]; size_t e = a.find('='); if (e != a.npos) o[a.substr(0, e)] = atol(a.c_str() + e + 1); }
	std::vector<unsigned char> rom; FILE *f = fopen(argv[1], "rb"); if (!f) return 2; for (int c; (c = fgetc(f)) != EOF;) rom.push_back(c); fclose(f);
	unsigned long long sd = o["seed"] * 0x9E3779B97F4A7C15ull + 12345; auto rnd = [&]() { sd ^= sd << 13; sd ^= sd >> 7; sd ^= sd << 17; return (long)(sd >> 20 & 0x7fffffff); };
	auto *t = new Vtop; auto *r = t->rootp;
	t->dsw = 0x9f; t->telephone = o["tel"]; t->sys = t->jam1 = t->jam2 = 255; t->p1 = t->p2 = 0x3fffffff; t->reset = 1; t->rlat = 0;
	auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	while (!t->ram_ready) tick();
	if (o["load"]) for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); t->rom_wr = 0; do tick(); while (t->rom_wait); }
	else {
		for (int i = 0; i < 65536; i++) B(main_rom__DOT__mem)[i] = rom[i];
		for (int i = 0; i < 131072; i++) B(voice_rom__DOT__mem)[i] = rom[65536 + i];
		for (size_t i = 196608; i < rom.size(); i += 2) r->top__DOT__chip__DOT__mem[(i - 196608) / 2] = rom[i] | rom[i + 1] << 8;
	}
	long bad = 0;
	for (int i = 0; i < 65536; i++) bad += B(main_rom__DOT__mem)[i] != rom[i];
	for (int i = 0; i < 131072; i++) bad += B(voice_rom__DOT__mem)[i] != rom[65536 + i];
	for (size_t i = 196608; i < rom.size(); i += 2) bad += r->top__DOT__chip__DOT__mem[(i - 196608) / 2] != (rom[i] | rom[i + 1] << 8);
	printf("image %zu bytes, %s, %ld wrong after it\n", rom.size(), o["load"] ? "loaded through the loading port" : "put into the memories", bad);

	// fault=1: one wrong bit in each memory, to see that the bench finds it
	if (o["fault"]) { B(main_rom__DOT__mem)[0x1a29 + 2] ^= 1; for (int i = 0; i < (1 << 20); i += 64) r->top__DOT__chip__DOT__mem[i] ^= 256; }
	long clk = 0, nprog = 0, wprog = 0, nvoice = 0, wvoice = 0, nprot = 0, wprot = 0, nword = 0, wword = 0, started = 0, maxlate = 0, req = 0, rqa = 0;
	bool rd_old = false, io_old = false; unsigned a_old = 0, q_old = 0, exp_old = 0; int kind = 0;
	std::vector<unsigned> now;                              // blitter writes since the reset
	long waits = 0; bool pl = false;
	auto step = [&]() {
		if (B(prot_late) && !(B(div) & 7)) waits++;
		if (B(out) && !t->reset) { unsigned a = B(a) & 255; if ((a >> 4) == (o["tel"] ? 2u : 5u)) { now.push_back((a & 7) << 8 | B(dout)); if ((a & 7) == 5) started++; } }
		int st = B(blitter__DOT__st);
		t->leap = !(B(div) & 3) && (st == 0 || (st == 2 && !B(blitter__DOT__due))) && !B(hold) && !B(active) && !B(cpu_want) && B(prot_rd) == B(prot_old);
		// a read ends: what the processor had on its data lines
		bool rd = !B(mreq_n) && !B(rd_n) && !t->reset, io = !B(iorq_n) && !B(rd_n) && B(m1_n) && !t->reset; unsigned a = B(a);
		if (rd_old && !rd && !t->reset && a_old < 0xf000) { nprog++; if (q_old != rom[a_old]) { if (wprog++ < 5) printf("program %04x: %02x, ROM %02x at %ld\n", a_old, q_old, rom[a_old], clk); } }
		if (io_old && !io && !t->reset && kind) { bool p = kind == 2; (p ? nprot : nvoice)++; if (q_old != exp_old) { if ((p ? wprot : wvoice)++ < 5) printf("%s port %04x: %02x, ROM %02x at %ld\n", p ? "protection" : "sample", a_old, q_old, exp_old, clk); } }
		if (io) {
			unsigned v = (B(ctrl) >> 6) << 15 | (a & 127) << 8 | a >> 8; kind = a & 128 ? 0 : B(at_prot) ? 2 : 1;
			if (kind == 1) exp_old = rom[65536 + v];
			if (kind == 2) { unsigned b = rom[0x130000 + v], y = 0; static const int from[8] = {3, 6, 2, 5, 1, 4, 0, 7}; for (int i = 0; i < 8; i++) y |= (b >> from[i] & 1) << i; exp_old = y; }
		}
		rd_old = rd; io_old = io; a_old = a; q_old = B(din);
		if (r->top__DOT__mem_rd_ok) { nword++; size_t i = 196608 + 2 * (size_t)(req ? rqa : (long)r->top__DOT__mem_rd_addr);   // the word asked for; a reset may change the address meanwhile
			 unsigned w = rom[i] | rom[i + 1] << 8; if (r->top__DOT__mem_q != w) { if (wword++ < 5) printf("word %zx: %04x, ROM %04x at %ld\n", i, (unsigned)r->top__DOT__mem_q, w, clk); } if (req) maxlate = std::max(maxlate, clk - req); req = 0; }
		else if (B(active) && !req) { req = clk; rqa = r->top__DOT__mem_rd_addr; }
		int d = t->leap ? 4 : 1; t->clk = 0; t->eval(); t->clk = 1; t->eval(); clk += d;
	};
	const long FR = 675840;
	auto boot = [&](long clocks, long blits) { long e = clk + clocks; while (clk < e && (blits < 0 || started < blits || B(blit_busy))) step(); };
	auto reset = [&]() { long n = 1 + rnd() % 3000; t->reset = 1; for (long i = 0; i < n; i++) step(); t->reset = 0; now.clear(); started = 0; };
	auto fb = [&]() { return std::vector<unsigned short>(&B(frame_buffer__DOT__mem)[0], &B(frame_buffer__DOT__mem)[0] + 65536); };
	// the first start, without delays
	for (int i = 0; i < 1000; i++) step(); t->reset = 0; now.clear(); started = 0;
	boot(o["frames"] * FR, -1); long N = started; while (B(blit_busy)) step();
	std::vector<unsigned> ref = now; auto pic = fb(); long dots = 0; for (auto w : pic) dots += w != pic[0];
	printf("first start: %ld copies, %zu blitter writes in %ld pictures, %ld words of the frame buffer unlike the first\n", N, ref.size(), o["frames"], dots);
	t->rlat = o["rlat"];
	long up = 0, same = 0, during = 0, resets = 0, cut_ok = 0;
	for (long k = 0; k < o["trials"]; k++) {
		boot(1 + (rnd() % (60 * FR)), -1); reset(); resets++;
		bool good = true;
		if (k & 1) {
			boot(1 + (rnd() % (o["frames"] * FR * 9 / 10)), -1); during++; resets++;
			bool g = now.size() <= ref.size() && std::equal(now.begin(), now.end(), ref.begin()); cut_ok += g; good &= g; reset();
		}
		long from = clk; boot(2 * o["frames"] * FR, N);
		bool w = started == N && now.size() == ref.size() && now == ref, p = fb() == pic; up += w && good; same += p;
		if (!w || !p || !good) { size_t i = 0; while (i < now.size() && i < ref.size() && now[i] == ref[i]) i++; printf("writes from %zu, now:", i < 6 ? 0 : i - 6); for (size_t q = i < 6 ? 0 : i - 6; q < i + 14 && q < now.size(); q++) printf(" %03x", now[q]); printf("\n        first start:"); for (size_t q = i < 6 ? 0 : i - 6; q < i + 14 && q < ref.size(); q++) printf(" %03x", ref[q]); printf("\n"); printf("trial %ld: %ld of %ld copies, first other write %zu of %zu, frame buffer %s, after %.2f s\n", k, started, N, i, ref.size(), p ? "same" : "OTHER", (clk - from) / 40e6); }
	}
	printf("resets %ld, %ld of them during the start; trials %ld, came up %ld, same frame buffer %ld; starts cut short that were right so far %ld of %ld\n", resets, during, o["trials"], up, same, cut_ok, during);
	printf("program bytes read %ld, wrong %ld; sample bytes %ld, wrong %ld; protection bytes %ld, wrong %ld; SDRAM words %ld, wrong %ld, longest wait %ld clocks; the processor waited %ld times; %.1f s\n", nprog, wprog, nvoice, wvoice, nprot, wprot, nword, wword, maxlate, waits, clk / 40e6);
}
