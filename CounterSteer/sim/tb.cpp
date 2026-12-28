// Runs the board and writes pictures, memory, sound (s16le, 48 kHz) and writes of
// the programs in the same form as mame_frames.lua.
//   tb rom.bin frames out_prefix [key=value ...]
//   keys: dsw p1 steer coin flip speed, joy joy1 sx sy direct usejoy (MiSTer controls), hadj vadj trace=n (from frame n on), pause phase (clocks after the frame start at which a pause begins or ends), script=<file>
//   wait: frames before the start, lead: clocks between the end of the reset and the first frame start; late: clocks that inputs come after a frame start (or before it)
//   replay=<prefix>: no program. The memory of every frame of a MAME run is put in and drawn.
//   every=n: only every n-th frame of it, first=n: from this one on, the others are marked -1
//   ram=0, pix=n: no memory file, only every n-th picture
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
const double CLK = SHORT ? 6e6 : 48e6;
const long FRAME = SHORT == 1 ? 100000 : 272 * 384 * (SHORT ? 1 : 8);
const int RAM = 0x2a00, W = 256, H = 240;
typedef std::vector<unsigned char> bytes;
int main(int argc, char **argv)
{
	if (argc < 4) return 2;
	std::string replay;
	std::map<std::string, long> o = {{"dsw",0xff},{"coin",0xff},{"p1",0xff},{"steer",0xff},{"wait",0},{"lead",SHORT == 1 ? -2 : 0},{"every",1},{"late",SHORT == 1 ? -1 : 1},{"ram",1},{"pix",1}};
	std::multimap<long, std::pair<std::string,long>> script;
	for (int i = 4; i < argc; i++) {
		std::string a = argv[i]; size_t e = a.find('='); std::string k = a.substr(0, e), v = a.substr(e + 1);
		if (k == "script") {
			std::ifstream f(v); if (!f) { fprintf(stderr, "script\n"); return 2; } std::string line;
			while (std::getline(f, line)) { std::istringstream s(line); long fr; std::string n, val;
				if (s >> fr >> n >> val) script.insert({fr, {n, strtol(val.c_str(), 0, 0)}}); }
		} else if (k == "replay") replay = v; else o[k] = strtol(v.c_str(), 0, 0);
	}
	bytes rom(0x48300, 0);
	FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) { fprintf(stderr, "rom\n"); return 2; } fclose(f);
	long frames = atol(argv[2]); std::string p = argv[3];
	auto *t = new Vtop; auto *r = t->rootp;
	auto apply = [&]() { t->dsw = o["dsw"]; t->coin = o["coin"]; t->p1 = o["p1"]; t->steer = o["steer"]; t->flip = o["flip"]; t->speed = o["speed"]; t->direct = o["direct"];
		t->joy_0 = o["joy"]; t->joy_1 = o["joy1"]; t->stick_x = o["sx"]; t->stick_y = o["sy"]; t->use_joy = o["usejoy"]; t->h_adj = o["hadj"] & 15; t->v_adj = o["vadj"] & 15; t->reset = o["reset"]; };
	auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	auto cell = [&](int i) -> unsigned char & {          // of the memory as it is in the .ram file
		if (i < 0x1000) return B(share__DOT__mem)[i];
		if (i < 0x1200) switch (i & 3) { case 0: return B(video__DOT__spr_rams__BRA__0__KET____DOT__spr_ram__DOT__mem)[(i & 0x1ff) >> 2]; case 1: return B(video__DOT__spr_rams__BRA__1__KET____DOT__spr_ram__DOT__mem)[(i & 0x1ff) >> 2];
			case 2: return B(video__DOT__spr_rams__BRA__2__KET____DOT__spr_ram__DOT__mem)[(i & 0x1ff) >> 2]; default: return B(video__DOT__spr_rams__BRA__3__KET____DOT__spr_ram__DOT__mem)[(i & 0x1ff) >> 2]; }
		if (i < 0x1600) return B(video__DOT__fg_ram__DOT__mem)[i - 0x1200];
		if (i < 0x1a00) return B(video__DOT__attr_ram__DOT__mem)[i - 0x1600];
		return B(video__DOT__map_ram__DOT__mem)[i - 0x1a00]; };
	apply(); t->reset = 1;
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); }
	t->rom_wr = 0;
	for (long i = 0; i <= o["wait"]; i++) do { tick(); } while (!t->s_frame);    // MAME starts at the vertical blanking. A frame is no whole number of processor cycles: wait sets the phase
	for (long i = 0; i < FRAME - o["lead"] - 2; i++) tick();
	t->reset = 0;
	while (!t->s_frame) tick();
	tick();                                             // the first frame is the one that starts now
	bytes img, last; long pics = 0; FILE *ix = fopen((p + ".idx").c_str(), "w"), *rw = fopen((p + ".raw").c_str(), "wb");
	auto pix = [&]() { img.push_back(t->rgb); img.push_back(t->rgb >> 8); img.push_back(t->rgb >> 16); img.push_back(0); };
	auto save = [&]() { if (img != last) { fwrite(img.data(), 1, img.size(), rw); last = img; pics++; } img.clear(); };
	if (!replay.empty()) {
		std::ifstream l(replay + ".log"), m(replay + ".ram", std::ios::binary); std::string line; bytes regs(8), old; long n = 0;
		t->pause = 1; do { tick(); } while (!t->s_frame); for (int i = 0; i < 64; i++) tick();
		while (std::getline(l, line)) {
			long T; char kind[16]; unsigned a, d; if (sscanf(line.c_str(), "%ld %15s %x %x", &T, kind, &a, &d) != 4) continue;
			if (!strcmp(kind, "sub")) regs[a & 7] = d;
			if (strcmp(kind, "frame")) continue;
			bool now_ = n % o["every"] == 0 && n >= o["first"];
			if (now_) {
				bytes now(RAM); m.seekg((std::streamoff)n * RAM); m.read((char *)now.data(), RAM);
				std::fill(now.begin(), now.begin() + 0x1000, 0); for (int i = 0; i < 5; i++) now.push_back(regs[i]);
				if (now != old) {
					old = now; for (int i = 0x1000; i < RAM; i++) cell(i) = now[i];
					B(scroll_y) = regs[0] | (regs[3] & 0x30) << 4; B(scroll_x) = regs[1] | (regs[3] & 0xc0) << 2; B(bg_color) = regs[2] & 7; B(turn) = regs[3] & 7; B(slope) = regs[4];
					do { tick(); } while (!t->s_frame);
					for (long i = 0; i < FRAME; i++) { bool ce = t->ce_pix; tick(); if (ce && !t->hblank && !t->vblank) pix(); }
					if (img.size() != W * H * 4) fprintf(stderr, "replay %ld: %zu pixels\n", n, img.size() / 4);
					save();
				}
			}
			n++; fprintf(ix, "%ld\n", now_ ? pics - 1 : -1L);
			if (frames && n >= frames) break;
		}
		fclose(rw); fclose(ix); return 0;
	}
	FILE *au = fopen((p + ".s16").c_str(), "wb"), *lg = fopen((p + ".log").c_str(), "w"), *rm = fopen((p + ".ram").c_str(), "wb");
	const long X = SHORT ? 1 : 8; const double L = 384 * X; const long late = o["late"]; long fr = 0, clk = 0, start = -1, lhs = 0, lvs = 0, hp = 0, vp = 0, hw = 0, vw = 0, hmin = 1 << 30, hmax = 0, hn = 0, wmin = 1 << 30, wmax = 0, vmin = 1 << 30, vmax = 0, pmin = 1 << 30, pmax = 0; bool phs = 0, pvs = 0; double at = 0; int peak = 0; bytes ram(RAM);
	auto T = [&]() { return (long)(clk * (2e6 / CLK)); };
	while (fr < frames) {
		bool ce = t->ce_pix;
		if (t->s_mw) { unsigned a = t->s_ma; if (a >= 0x3000 && a <= 0x3001) fprintf(lg, "%ld main %04x %02x\n", T(), a, t->s_md); }
		if (t->s_sw) { unsigned a = t->s_sa; if (a >= 0x3000 && a <= 0x3007) fprintf(lg, "%ld sub %04x %02x\n", T(), a, t->s_sd); }
		if (o["trace"] && fr >= o["trace"] && t->s_cen) {      // reads that show where the processors are
			unsigned a = t->s_ma, e = t->s_sa; if (!t->s_mw && (a == 0xfff8 || a == 0x416 || a == 0xfffc)) fprintf(lg, "%ld mrd %04x 00\n", T(), a);
			if (!t->s_sw && (e == 0xfff8 || e == 0x416 || e == 0xfffc)) fprintf(lg, "%ld srd %04x 00\n", T(), e); }
		if (o["bus"] && t->s_cen && T() >= o["bus"] && T() < o["bus"] + 60) fprintf(lg, "%ld bus%c %04x %04x%c\n", T(), t->s_mw ? 'w' : 'r', (unsigned)t->s_ma, (unsigned)t->s_sa, t->s_sw ? 'w' : 'r');   // everything, for 60 cycles
		if (t->s_yw) { unsigned a = t->s_ya; if (a == 0x2000 || a == 0x4000 || a == 0x6000 || a == 0x8000) fprintf(lg, "%ld snd %04x %02x\n", T(), a, t->s_yd); }
		if (t->s_frame) {
			start = clk;
			if (!SHORT) {
				if (fr && !img.empty() && img.size() != W * H * 4) fprintf(stderr, "frame %ld: %zu pixels\n", fr, img.size() / 4);
				bool have = fr && !img.empty(); if (have) save(); fprintf(ix, "%ld\n", have ? pics - 1 : -1L);
			}
			fprintf(lg, "%ld frame %04lx 00\n", T(), fr);
			if (o["ram"]) { for (int i = 0; i < RAM; i++) ram[i] = cell(i); fwrite(ram.data(), 1, ram.size(), rm); }
			fr++;
		}
		tick(); clk++;
		if (clk >= at) { at += CLK / 48000; short x = (short)t->audio; if (abs(x) > peak) peak = abs(x);
			short s[3] = {x, (short)B(sound__DOT__psg), (short)B(sound__DOT__port_a)}; fwrite(s, 2, 3, au); }
		if (ce && SHORT != 1) {
			if (t->hsync && !phs) { hp = clk - lhs; if (lhs) { hn++; if (hp < hmin) hmin = hp; if (hp > hmax) hmax = hp; } lhs = clk; }
			if (!t->hsync && phs && lhs) { hw = clk - lhs; if (hw < wmin) wmin = hw; if (hw > wmax) wmax = hw; }
			if (t->vsync && !pvs) { vp = clk - lvs; if (lvs) { if (vp < pmin) pmin = vp; if (vp > pmax) pmax = vp; } lvs = clk; }
			if (!t->vsync && pvs && lvs) { vw = clk - lvs; if (vw < vmin) vmin = vw; if (vw > vmax) vmax = vw; }
			if ((t->hsync && !t->hblank) || (t->vsync && !t->vblank)) { fprintf(stderr, "sync in the picture\n"); return 1; }
			phs = t->hsync; pvs = t->vsync;
			if (!SHORT && !t->hblank && !t->vblank && fr % o["pix"] == 0) pix();
		}
		if (o["pause"] != t->pause && clk >= start + o["phase"]) t->pause = o["pause"];   // a pause may begin and end anywhere in a picture
		if (late > 0 ? fr && clk == start + late : start >= 0 && clk == start + FRAME + late) {
			auto e = script.equal_range(fr + (late <= 0));
			for (auto i = e.first; i != e.second; ++i) {
				const std::string &n = i->second.first; char *q; long a = strtol(n.c_str(), &q, 16);
				if (n.size() == 4 && !*q && a < 0x1000) cell(a) = i->second.second; else o[n] = i->second.second;
			}
			apply();
		}
	}
	if (hp) printf("line %.4f kHz, picture %.4f Hz, %.2f lines, line sync every %ld-%ld pixels, %ld-%ld long, picture sync every %.3f-%.3f lines, %.3f-%.3f long, highest sample %d\n", CLK / 1000 / hp, CLK / vp, double(vp) / hp,
		hmin / X, hmax / X, wmin / X, wmax / X, pmin / L, pmax / L, vmin / L, vmax / L, peak);
	fclose(au); fclose(lg); fclose(ix); fclose(rw); fclose(rm);
}
