// Runs the board and writes pictures, sound (s16le, 48 kHz), memory and register
// writes in the same form as mame_frames.lua.
//   tb rom.bin frames out_prefix [key=value ...]
//   keys: dsw in0 in1 in2, mame (1 = MAME's timing), joy joy1 usejoy (MiSTer controls),
//         hadj vadj pause reset, rpause=<seed> (pauses at random clocks; the script then counts the game's pictures), trace=<first frame>, script=<file>
// script lines: "frame name value"
#include "Vtop.h"
#include "Vtop___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <map>
#include <string>
#include <vector>
#include <fstream>
#include <sstream>
#define B(x) r->top__DOT__board__DOT__##x
#define LANE(i) B(video__DOT__vram__BRA__##i##__KET____DOT__lane__DOT__mem)
int main(int argc, char **argv)
{
	if (argc < 4) return 2;
	std::map<std::string, long> o = {{"dsw",0xDF},{"in0",0xff},{"in1",0xff},{"in2",0xff},{"mame",1},{"lead",32}};
	std::multimap<long, std::pair<std::string,long>> script;
	for (int i = 4; i < argc; i++) {
		std::string a = argv[i]; size_t e = a.find('='); std::string k = a.substr(0, e), v = a.substr(e + 1);
		if (k == "script") {
			std::ifstream f(v); if (!f) { fprintf(stderr, "script\n"); return 2; } std::string line;
			while (std::getline(f, line)) { std::istringstream s(line); long fr; std::string n, val;
				if (s >> fr >> n >> val) script.insert({fr, {n, strtol(val.c_str(), 0, 0)}}); }
		} else o[k] = strtol(v.c_str(), 0, 0);
	}
	std::vector<unsigned char> rom(0xC0000, 0);
	FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) { fprintf(stderr, "rom\n"); return 2; } fclose(f);
	long frames = atol(argv[2]); std::string p = argv[3];
	auto *t = new Vtop; auto *r = t->rootp;
	auto apply = [&]() { t->dsw = o["dsw"]; t->p0 = o["in0"]; t->p1 = o["in1"]; t->p2 = o["in2"]; t->as_mame = o["mame"];
		t->joy_0 = o["joy"]; t->joy_1 = o["joy1"]; t->use_joy = o["usejoy"]; t->h_adj = o["hadj"] & 15; t->v_adj = o["vadj"] & 15; if (!o["rpause"]) t->pause = o["pause"]; t->reset = o["reset"]; };
	auto tick = [&]() { t->ck_cpu ^= t->en_cpu; t->ck_snd ^= t->en_snd; t->clk ^= 1; t->eval(); };
	apply(); t->reset = 1; t->clk = t->ck_cpu = t->ck_snd = 0; t->eval();    // every change of a clock is a tick, see build.sh
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); }
	t->rom_wr = 0;
	// MAME starts at the vertical blanking. T80 needs some clocks to come out of the reset, so it is let go "lead" clocks before.
	do { tick(); } while (!t->d_vbl_tick);
	long n = 0; do { tick(); n++; } while (!t->d_vbl_tick);
	for (long i = 0; i < n - o["lead"]; i++) tick();
	t->reset = 0; for (long i = 0; i < o["lead"]; i++) tick();
	apply();
	FILE *au = fopen((p + ".s16").c_str(), "wb"), *lg = fopen((p + ".log").c_str(), "w"), *ix = fopen((p + ".idx").c_str(), "w"),
		*rw = fopen((p + ".raw").c_str(), "wb"), *rm = fopen((p + ".ram").c_str(), "wb");
	std::vector<unsigned char> img, last, mem(0xC000 + 0x200 + 0x2000);
	long fr = 0, clk = 0, pics = 0, lhs = 0, lvs = 0, hp = 0, vp = 0, acc = 0, late = 0, slate = 0, lock = 0, in_old = -1; bool pm = 0, phs = 0, pvs = 0, pw = 0; unsigned ctl = 0;
	int cred = -1; std::string creds;
	const long trace = o["trace"]; const bool joy = o["usejoy"];
	unsigned long rs = o["rpause"]; auto rnd = [&]() { rs = rs * 6364136223846793005UL + 1442695040888963407UL; return rs >> 33; };
	long nextp = rs ? 934816L * 100 : -1, irqs = 0, npause = 0, gf = 0; bool pin = 0, oirq = 0, opz = 0, pzf = 0;
	while (fr < frames) {
		if (clk == nextp) { pin = !pin; t->pause = pin; nextp = clk + 1 + rnd() % (934816L * (pin ? 9 : 27)); }
		bool ce = t->ce_pix, le = t->d_line_end;
		if (le) { late += t->d_busy; slate += t->d_sbusy; }
		tick(); clk++;
		if (B(irq) && !oirq) irqs++; oirq = B(irq); if (B(pause) && !opz) npause++; opz = B(pause);
		long T = clk / 8;
		unsigned a = t->d_a;
		if (trace && fr >= trace && t->d_m1 && !pm) printf("%ld %04x\n", T, a);
		pm = t->d_m1;
		if (t->d_wr && !pw) {
			if ((a >= 0xfe00 && a <= 0xfe04) || (a >= 0xff00 && a <= 0xff03)) fprintf(lg, "%ld reg %04x %02x\n", T, a, t->d_dout);
			if (a == 0xa004 || a == 0xa005) fprintf(lg, "%ld snd %04x %02x\n", T, a, t->d_dout);
		}
		pw = t->d_wr;
		if (joy && t->d_in0 != in_old) { in_old = t->d_in0; fprintf(lg, "%ld in0 %04x %02lx\n", T, 0, in_old); }
		if (t->lockout != lock) { lock = t->lockout; fprintf(lg, "%ld lock 0000 %02lx\n", T, lock); }
		acc += 48000; if (acc >= 56000000) { acc -= 56000000; short x = (short)t->audio; fwrite(&x, 2, 1, au); }
		if (ce) {
			if (t->hsync && !phs) { hp = clk - lhs; lhs = clk; }
			if (t->vsync && !pvs) { vp = clk - lvs; lvs = clk; }
			phs = t->hsync; pvs = t->vsync;
			if (!t->hblank && !t->vblank) { img.push_back(t->rgb); img.push_back(t->rgb >> 8); img.push_back(t->rgb >> 16); img.push_back(0); }
		}
		if (t->d_vbl_tick) {
			if (joy && B(ram__DOT__mem)[0x5a2] != cred) { cred = B(ram__DOT__mem)[0x5a2]; creds += " " + std::to_string(fr) + ":" + std::to_string(cred); }
			if (fr && img.size() != 320 * 224 * 4) fprintf(stderr, "frame %ld: %zu pixels\n", fr, img.size() / 4);
			img.resize(320 * 224 * 4);
			if (img != last) { fwrite(img.data(), 1, img.size(), rw); last = img; pics++; }
			img.clear(); ctl |= t->d_ctrl;
			if (rs) fprintf(lg, "%ld paused %ld %d\n", T, fr, (int)pzf); pzf = opz; fprintf(ix, "%ld\n", pics - 1); fprintf(lg, "%ld frame %04lx 00\n", T, fr);
			const auto &l0 = LANE(0), &l1 = LANE(1), &l2 = LANE(2), &l3 = LANE(3);
			for (int i = 0; i < 0x3000; i++) { unsigned char *q = &mem[4 * i]; q[0] = l0[i + 0x1000]; q[1] = l1[i + 0x1000]; q[2] = l2[i + 0x1000]; q[3] = l3[i + 0x1000]; }
			for (int i = 0; i < 256; i++) { mem[0xC000 + 2 * i] = B(pal_l__DOT__mem)[i]; mem[0xC001 + 2 * i] = B(pal_h__DOT__mem)[i]; }
			memcpy(&mem[0xC200], &B(ram__DOT__mem)[0], 0x2000);
			fwrite(mem.data(), 1, mem.size(), rm);
			fr++;
			if (!rs) gf = fr; else gf += !opz; auto e = script.equal_range(gf); if (rs && opz) e.first = e.second; for (auto i = e.first; i != e.second; ++i) o[i->second.first] = i->second.second;
			apply();
		}
	}
	printf("interrupts %ld, pauses %ld\n", irqs, npause);
	if (joy) printf("credits: %s\n", creds.c_str());
	printf("line %.4f kHz, picture %.4f Hz, %.2f lines; lines not ready in time: tiles %ld, sprites %ld; fe04 bits used %02x\n", 56000.0 / hp, 56000000.0 / vp, double(vp) / hp, late, slate, ctl);
	fclose(au); fclose(lg); fclose(ix); fclose(rw); fclose(rm);
}
