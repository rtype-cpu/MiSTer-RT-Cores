// main_tb rom.bin frames out script dsw1 dsw2 phase busy [trace first last] (busy: 8 MHz ticks for which d401 says that the sound processor has not taken the command) : OUT.log and OUT.ram as tb writes them
#include "Vmain_top.h"
#include "Vmain_top___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <fstream>
#include <map>
#include <sstream>
#include <string>
int main(int c, char **v) {
	auto *t = new Vmain_top; auto *r = t->rootp; long frames = atol(v[2]); std::string p = v[3]; long ph = atol(v[7]), busy = atol(v[8]), cmd = -1, t0 = c > 9 ? atol(v[9]) : -1, t1 = c > 10 ? atol(v[10]) : -1;
	FILE *f = fopen(v[1], "rb"); if (!f || fread(&r->main_top__DOT__rom[0], 1, 49152, f) != 49152) return 2; fclose(f);
	std::multimap<long, std::pair<std::string, long>> sc; std::ifstream in(v[4]); std::string line;
	while (std::getline(in, line)) { std::istringstream s(line); long fr; std::string n, x; if (s >> fr >> n >> x) sc.insert({fr, {n, strtol(x.c_str(), 0, 0)}}); }
	t->dsw1 = strtol(v[5], 0, 0); t->dsw2 = strtol(v[6], 0, 0); t->p1 = t->sys = 255;
	long s = 0; auto step = [&] { t->cen_p = (s ^ ph) & 1; t->cen_n = !t->cen_p; t->clk = 0; t->eval(); t->clk = 1; t->eval(); s++; };
	t->reset = 0; step(); step(); t->reset = 1; for (int i = 0; i < 100; i++) step(); t->reset = 0; s = -8;
	FILE *lg = fopen((p + ".log").c_str(), "w"), *rm = fopen((p + ".ram").c_str(), "wb"), *tr = t0 >= 0 ? fopen((p + ".trace").c_str(), "w") : 0;
	const long F = 262 * 510; bool pw = 0, pm = 0; long fr = 0;
	auto frame = [&] { fprintf(lg, "%ld frame %04lx 00\n", s + 8, fr); fwrite(&r->main_top__DOT__vram[0], 1, 2048, rm); fwrite(&r->main_top__DOT__vram[0], 1, 128, rm); fwrite(&r->main_top__DOT__obj[0], 1, 256, rm); fwrite(&r->main_top__DOT__ram[0], 1, 8192, rm);
		fr++; auto e = sc.equal_range(fr); for (auto i = e.first; i != e.second; ++i) { auto &n = i->second.first; long x = i->second.second; if (n == "p1") t->p1 = x; else if (n == "sys") t->sys = x; else if (n == "dsw1") t->dsw1 = x; else t->dsw2 = x; } };
	while (fr < frames) {
		if (s > 0 && (s + 8) % F == 0) t->irq = 1;
		step(); if (t->ack) t->irq = 0;
		if (tr && t->m1 && !pm && fr >= t0 && fr <= t1) fprintf(tr, "%ld %04x\n", s, t->a);
		pm = t->m1;
		if (t->mem_wr && !pw && ((t->a >= 0xd000 && t->a <= 0xd403) || (t->a & 0xff00) == 0xdf00)) fprintf(lg, "%ld reg %04x %02x\n", s, t->a, t->dout);
		if (t->mem_wr && t->a == 0xd400) cmd = s;
		t->snd_busy = cmd >= 0 && s < cmd + busy;
		pw = t->mem_wr; if (s > 0 && s % F == 0) frame();
	}
	fclose(lg); fclose(rm); if (tr) fclose(tr);
}
