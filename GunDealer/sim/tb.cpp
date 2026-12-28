// Runs the board and writes pictures, memory, sound (s16le, 48 kHz) and writes of
// the program in the same form as mame_frames.lua.
//   tb rom.bin frames out_prefix [key=value ...]
//   keys: dsw0 dsw1 p1 p2 sys, joy joy1 usejoy (MiSTer controls), hadj vadj pause second japan norand, script=<file>
//   pauses=<seed>: random pauses, gap=<n>: at most n frames between them (70), long=<n>: the fifth one lasts n frames
//   lead: clocks between the end of the reset and the first frame start; late: clocks that inputs come after a frame start
//   idle=0: also run the empty loop of the program. Without it (short build only) the processor stands still for whole
//           turns of the loop while nothing can happen, and its refresh counter is moved on by hand. Everything else runs.
//   replay=<prefix>: no program. The memory of every frame of a MAME run is put in and drawn.
//   every=n: only every n-th frame of it, the others are marked -1
#include "Vtop.h"
#include "Vtop___024root.h"
#include "verilated.h"
#include <random>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <map>
#include <string>
#include <vector>
#include <fstream>
#include <sstream>
#define B(x) r->top__DOT__board__DOT__##x
#define DIV (SHORT ? 2 : 8)
const long FRAME = (AS_MAME ? 100000 : 278 * 384) * DIV;
typedef std::vector<unsigned char> bytes;
int main(int argc, char **argv)
{
	if (argc < 4) return 2;
	std::string replay;
	std::map<std::string, long> o = {{"dsw0",0x2f},{"dsw1",0xff},{"p1",0xff},{"p2",0xff},{"sys",0xff},{"lead",2*DIV},{"every",1},{"late",1},{"idle",1}};
	std::multimap<double, std::pair<std::string,long>> script;
	for (int i = 4; i < argc; i++) {
		std::string a = argv[i]; size_t e = a.find('='); std::string k = a.substr(0, e), v = a.substr(e + 1);
		if (k == "script") {
			std::ifstream f(v); if (!f) { fprintf(stderr, "script\n"); return 2; } std::string line;
			while (std::getline(f, line)) { std::istringstream s(line); double fr; std::string n, val;
				if (s >> fr >> n >> val) script.insert({fr, {n, strtol(val.c_str(), 0, 0)}}); }
		} else if (k == "replay") replay = v; else o[k] = strtol(v.c_str(), 0, 0);
	}
	bytes rom(0x40000, 0);
	FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) { fprintf(stderr, "rom\n"); return 2; } fclose(f);
	if (o["norand"]) for (int i = 0; i < 0x7fff; i++) if (rom[i] == 0xed && rom[i + 1] == 0x5f) { rom[i] = 0x7d; rom[i + 1] = 0; }
	long frames = atol(argv[2]); std::string p = argv[3];
	auto *t = new Vtop; auto *r = t->rootp;
	auto apply = [&]() { t->dsw0 = o["dsw0"]; t->dsw1 = o["dsw1"]; t->p1 = o["p1"]; t->p2 = o["p2"]; t->sys = o["sys"]; t->second_board = o["second"]; t->japan = o["japan"];
		t->joy_0 = o["joy"]; t->joy_1 = o["joy1"]; t->use_joy = o["usejoy"]; t->h_adj = o["hadj"] & 15; t->v_adj = o["vadj"] & 15; t->pause = o["pause"]; t->reset = o["reset"]; };
	auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	auto put = [&](const unsigned char *m) { for (int i = 0; i < 0x1c00; i++) { int a = 0xc400 + i, k = a >> 1; unsigned char d = m[i];
		if (a < 0xc800)      (a & 1 ? B(video__DOT__pal_ram1__DOT__mem)[k & 511] : B(video__DOT__pal_ram0__DOT__mem)[k & 511]) = d;
		else if (a < 0xd000) (a & 1 ? B(video__DOT__bg_ram1__DOT__mem)[k & 1023] : B(video__DOT__bg_ram0__DOT__mem)[k & 1023]) = d;
		else                 (a & 1 ? B(video__DOT__fg_ram1__DOT__mem)[k & 2047] : B(video__DOT__fg_ram0__DOT__mem)[k & 2047]) = d; } };
	auto get = [&](unsigned char *m) { for (int i = 0; i < 0x1c00; i++) { int a = 0xc400 + i, k = a >> 1;
		if (a < 0xc800)      m[i] = a & 1 ? B(video__DOT__pal_ram1__DOT__mem)[k & 511] : B(video__DOT__pal_ram0__DOT__mem)[k & 511];
		else if (a < 0xd000) m[i] = a & 1 ? B(video__DOT__bg_ram1__DOT__mem)[k & 1023] : B(video__DOT__bg_ram0__DOT__mem)[k & 1023];
		else                 m[i] = a & 1 ? B(video__DOT__fg_ram1__DOT__mem)[k & 2047] : B(video__DOT__fg_ram0__DOT__mem)[k & 2047]; } };
	apply(); t->reset = 1;
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); }
	t->rom_wr = 0;
	// MAME starts at the vertical blanking. T80 needs some clocks to come out of the reset.
	do { tick(); } while (!t->s_frame);
	for (long i = 0; i < FRAME - o["lead"]; i++) tick();
	t->reset = 0;
	for (long i = 0; i <= o["lead"]; i++) tick();
	B(irq) = 0;
	bytes img, last, early; long pics = 0, epics = 0, ebad = 0; FILE *ix = fopen((p + ".idx").c_str(), "w"), *rw = fopen((p + ".raw").c_str(), "wb");
	auto pix = [&]() { img.push_back(t->rgb); img.push_back(t->rgb >> 8); img.push_back(t->rgb >> 16); img.push_back(0); };
	auto save = [&]() { if (img != last) { fwrite(img.data(), 1, img.size(), rw); last = img; pics++; } img.clear(); };
	if (!replay.empty()) {
		std::ifstream l(replay + ".log"), m(replay + ".ram", std::ios::binary); std::string line; bytes st(0x3c00), regs(0x40), old; long n = 0; bool second = o["second"];
		t->pause = 1; for (int i = 0; i < 64; i++) tick();
		while (std::getline(l, line)) {
			long T; char kind[16]; unsigned a, d; if (sscanf(line.c_str(), "%ld %15s %x %x", &T, kind, &a, &d) != 4) continue;
			if (!strcmp(kind, "reg")) regs[a & 0x3f] = d;
			if (strcmp(kind, "frame")) continue;
			m.read((char *)st.data(), st.size());
			bytes now(st.begin(), st.begin() + 0x1c00); now.insert(now.end(), regs.begin(), regs.end());
			if (++n % o["every"] == 0 && now != old) {
				old = now; put(st.data()); B(flip) = second ? regs[0x14] >> 7 : regs[0x14] & 1;
				B(scroll_x) = second ? regs[0x10] | (regs[0x11] & 3) << 8 : regs[0x21] | (regs[0x20] & 3) << 8;
				B(scroll_y) = second ? regs[0x12] | (regs[0x13] & 3) << 8 : regs[0x23] | (regs[0x22] & 3) << 8;
				do { tick(); } while (!t->s_frame);
				for (long i = 0; i < FRAME; i++) { bool ce = t->ce_pix; tick(); if (ce && !t->hblank && !t->vblank) pix(); }
				if (img.size() != 256 * 224 * 4) fprintf(stderr, "replay %ld: %zu pixels\n", n, img.size() / 4);
				save();
			}
			fprintf(ix, "%ld\n", n % o["every"] ? -1 : pics - 1);
		}
		fclose(rw); fclose(ix); return 0;
	}
	FILE *au = fopen((p + ".s16").c_str(), "wb"), *lg = fopen((p + ".log").c_str(), "w"), *rm = fopen((p + ".ram").c_str(), "wb");
	long fr = 0, clk = 0, start = 0, lhs = 0, lvs = 0, hp = 0, vp = 0; bool phs = 0, pvs = 0, pw = 0, pi = 0; double at = 0; int peak = 0; bytes ram(0x3c00);
	// the empty loop: NOP and JP back, 14 clocks and 2 fetches
	unsigned loop = 0; for (int i = 0; i < 0x7ffb; i++) if (rom[i] == 0xfb && rom[i + 1] == 0 && rom[i + 2] == 0xc3 && (rom[i + 3] | rom[i + 4] << 8) == i + 1) loop = i + 1;
	const std::vector<long> irqs = AS_MAME ? std::vector<long>{6250, 53125, 100000} : std::vector<long>{26112, 80640, 106752};    // after a frame start, processor clocks
	bool pm = 1, idle = SHORT && o["idle"] && loop; long hold = 0, held = 0; auto &hold_v = B(cpu__DOT__hold); auto &refresh = B(cpu__DOT__u__DOT__u0__DOT__r_refresh);
	auto ev = script.lower_bound(1); bool due = 0;    // times in frames, also parts of one
	const long late = o["late"]; const bool frozen = o["pause"];
	// pauses=<seed>: the game is stopped at random moments for random times. What is saved leaves the stops out,
	// so everything must be the same as in a run without them
	auto &stop = B(stop); std::mt19937 rnd(o["pauses"]); const long gap = o["gap"] ? o["gap"] : 70, lng = o["long"]; long next = o["pauses"] ? rnd() % (FRAME * gap) : -1, wait = 0, stops = 0, stopped = 0;
	while (fr < frames) {
		if (fr && next >= 0 && !stop && !next--) { wait = 1 + rnd() % (rnd() & 1 ? FRAME / 4 : FRAME * 9); if (++stops == 5 && lng) wait = lng * FRAME; t->pause = o["pause"] = 1; next = rnd() % (FRAME * gap); }
		if (stop && o["pauses"]) { if (wait && !--wait) t->pause = o["pause"] = 0; tick(); stopped++; continue; }
		if (idle && fr) {
			bool m1 = t->s_m1_n;
			if (hold) { if (!--hold) hold_v = 0; }
			else if (!m1 && pm && t->s_a == loop && !B(irq) && !t->reset && !frozen) {
				long now = clk - start, left = 0; for (long q : irqs) if (q * DIV > now) { left = q * DIV - now; break; }
				long n = (left - 60) / 28;
				if (n > 0) { hold = n * 28; hold_v = 1; held += hold; refresh = (refresh & 0x80) | ((refresh + 2 * n) & 0x7f); }
			}
			pm = m1;
		}
		bool ce = t->ce_pix;
		if (ce && !SHORT && !t->hblank && !t->vblank) { early.push_back(t->rgb); early.push_back(t->rgb >> 8); early.push_back(t->rgb >> 16); early.push_back(0); }    // what the video output takes over
		tick(); clk++;
		bool w = t->s_mem_wr, io = t->s_io_wr;
		if (w && !pw) { unsigned a = t->s_a; if (a >= 0xc010 && a <= 0xc023) fprintf(lg, "%ld reg %04x %02x\n", clk / DIV, a, t->s_dout); }
		if (io && !pi) fprintf(lg, "%ld ym %04x %02x\n", clk / DIV, t->s_a & 0xff, t->s_dout);
		pw = w; pi = io;
		if (clk >= at) { at += 6000.0 / 48 * DIV; short x = (short)t->audio; if (abs(x) > peak) peak = abs(x); fwrite(&x, 2, 1, au); }
		if (ce) {
			if (t->hsync && !phs) { hp = clk - lhs; lhs = clk; }
			if (t->vsync && !pvs) { vp = clk - lvs; lvs = clk; }
			phs = t->hsync; pvs = t->vsync;
			if (!SHORT && !t->hblank && !t->vblank) pix();
		}
		if (fr && clk == start + late) {
			due = 1;
		}
		while (fr && due && ev != script.end() && ev->first * FRAME <= double(fr) * FRAME + (clk - start - late)) {
			{
				auto i = ev++; const std::string &n = i->second.first;
				if (n.size() == 4 && (n[0] == 'e' || n[0] == 'f')) B(ram__DOT__mem)[strtol(n.c_str(), 0, 16) & 0x1fff] = i->second.second;
				else o[n] = i->second.second;
			}
			apply();
		}
		if (t->s_frame) {
			start = clk;
			if (!SHORT) {
				if (fr && img.size() != 256 * 224 * 4) fprintf(stderr, "frame %ld: %zu pixels\n", fr, img.size() / 4);
				if (fr) { epics++; if (early != img) ebad++; } early.clear();
				img.resize(256 * 224 * 4); save(); fprintf(ix, "%ld\n", pics - 1);
			}
			get(ram.data()); memcpy(&ram[0x1c00], &B(ram__DOT__mem)[0], 0x2000);
			fprintf(lg, "%ld frame %04lx 00\n", clk / DIV, fr); fwrite(ram.data(), 1, ram.size(), rm);
			fr++;
		}
	}
	if (epics) printf("%ld pictures taken just before the pixel clock, %ld of them other than just after it\n", epics, ebad);
	if (stops) printf("%ld pauses, together %.1f frames\n", stops, 1.0 * stopped / FRAME);
	if (held) printf("empty loop skipped: %.0f%% of the time\n", 100.0 * held / clk);
	if (hp) printf("line %.4f kHz, picture %.4f Hz, %.2f lines, highest sample %d\n", 6000.0 * DIV / hp, 6e6 * DIV / vp, double(vp) / hp, peak);
	fclose(au); fclose(lg); fclose(ix); fclose(rw); fclose(rm);
}
