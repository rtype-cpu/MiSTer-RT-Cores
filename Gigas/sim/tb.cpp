// Simulation of the whole board.
//
//   tb run <rom image> <mod> <frames> <prefix> [key=value ...]
//      runs a game. Writes pictures (PPM), sound (s16le, 48 kHz), a list of
//      writes to the sound chips and the output latch, and prints the rates.
//      keys: in0 in1 dial dsw1 dsw2 dsw3 irq120 pause hadj vadj pauses first every near dump script
//      irq120=1 interrupts at 120 Hz as MAME does, not every 8.19 ms
//      script is a text file with lines "frame key value"
//      pauses=seed stops and restarts the game at random times
//      dump=n,m,... writes the picture memories of these frames, to compare with cap.lua's
//      near=a:b:c only writes pictures up to c frames away from a, a+b, a+2b ...
//   tb cap <rom image> <mod> <folder>
//      draws the memory contents captured from MAME (cap.lua) and compares the
//      result with MAME's picture, pixel by pixel
//   tb rand <count> [seed]
//      random graphics and sprites against a separate model of the picture
#include "Vgigas_board.h"
#include "Vgigas_board___024root.h"
#include "verilated.h"
#include <algorithm>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <filesystem>
#include <fstream>
#include <map>
#include <random>
#include <set>
#include <sstream>
#include <string>
#include <vector>
typedef std::vector<unsigned char> Bytes;
static Vgigas_board *t;
#define R(x) (t->rootp->gigas_board__DOT__##x)

static void tick() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); }
static Bytes load(const std::string &name)
{
	std::ifstream f(name, std::ios::binary);
	return Bytes((std::istreambuf_iterator<char>(f)), std::istreambuf_iterator<char>());
}
static void set_mod(int m)
{
	t->layout = m & 3; t->encrypted = m >> 2 & 1; t->split_code = m >> 3 & 1; t->oigas = m >> 4 & 1; t->two_chips = m >> 6 & 1;
}
static void load_rom(const Bytes &rom)
{
	t->reset = 1;
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); }
	t->rom_wr = 0;
	for (int i = 0; i < 100; i++) tick();
}
static void defaults()
{
	t->in0 = t->in1 = t->dsw1 = t->dsw2 = t->dsw3 = 0xff; t->dial_0 = t->dial_1 = 0; t->h_adj = t->v_adj = 0;
	t->pause = 0; t->irq_test = 0; t->rom_wr = 0;
}
// MiSTer's video stage takes colour and blanking at the clock edge where ce_pix is high, so read them just before it
static void sample(Bytes &img)
{
	if (t->ce_pix && !t->hblank && !t->vblank) { img.push_back(t->rgb >> 16); img.push_back(t->rgb >> 8); img.push_back(t->rgb); }
}
// next complete picture, 256 x 224 x 3
static Bytes picture()
{
	Bytes img; bool started = false, old = t->vblank;
	while (true) {
		bool ce = t->ce_pix; sample(img); tick();
		if (!ce) continue;
		if (old && !t->vblank) { started = true; img.clear(); }
		if (!old && t->vblank && started) return img;
		old = t->vblank;
	}
}
static void ppm(const std::string &name, const Bytes &img)
{
	FILE *o = fopen(name.c_str(), "wb"); fprintf(o, "P6 256 %d 255\n", int(img.size() / 768)); fwrite(img.data(), 1, img.size(), o); fclose(o);
}

// ---------------------------------------------------------------- the picture, written from the description of the board
static int dac(int c) { return (c & 1 ? 0x0e : 0) + (c & 2 ? 0x1f : 0) + (c & 4 ? 0x43 : 0) + (c & 8 ? 0x8f : 0); }
static Bytes model(const Bytes &rom, const Bytes &vram, const Bytes &spr, int layout, bool fx, bool fy)
{
	const unsigned char *tl = &rom[0x20000], *sp = &rom[0x2c000], *pr = &rom[0x42000];
	std::vector<int> pen(65536);
	for (int y = 0; y < 256; y++) for (int x = 0; x < 256; x++) {
		int i = y / 8 * 32 + x / 8, code = vram[i] | (vram[i + 1024] & 0xe0) << 3, a = code * 8 + y % 8, b = 7 - x % 8, p = 0;
		for (int k = 0; k < 3; k++) p |= (tl[k * 0x4000 + a] >> b & 1) << k;
		pen[y * 256 + x] = (vram[i + 1024] & 31) * 8 + p;
	}
	static const int plane[3] = {1, 2, 0};     // ROM for pixel bit 0, 1, 2
	for (int n = 0; n < 64; n++) {
		const unsigned char *s = &spr[n * 4];
		int y = layout == 2 ? 248 - s[0] : 240 - s[2], at = layout == 2 ? s[2] : s[1], code = layout == 2 ? s[1] : s[0];
		if (layout != 1) code |= (at & 0x20) << 3;
		int col = at & (layout == 1 ? 15 : 31); bool sx = layout == 2 && at & 0x80, sy = layout == 2 && at & 0x40;
		for (int j = 0; j < 16; j++) for (int i = 0; i < 16; i++) {
			int px = s[3] + i, py = y + j, u = sx ? 15 - i : i, v = sy ? 15 - j : j, p = 0;
			if (px > 255 || py < 0 || py > 255) continue;
			for (int k = 0; k < 3; k++) p |= (sp[plane[k] * 0x4000 + code * 32 + (u & 8) * 2 + v] >> (7 - u % 8) & 1) << k;
			if (p) pen[py * 256 + px] = 256 + col * 8 + p;
		}
	}
	Bytes out;
	for (int y = 16; y < 240; y++) for (int x = 0; x < 256; x++) {
		int p = pen[(fy ? 255 - y : y) * 256 + (fx ? 255 - x : x)];
		for (int k = 0; k < 3; k++) out.push_back(dac(pr[k * 512 + p]));
	}
	return out;
}
static void put(const Bytes &vram, const Bytes &spr, int latch)
{
	for (int i = 0; i < 2048; i++) R(vram__DOT__mem)[i] = vram[i];
	for (int i = 0; i < 256; i++) R(sram__DOT__mem)[i] = spr[i];
	R(latch) = latch;
}

static int do_rand(int argc, char **argv)
{
	std::mt19937 g(argc > 3 ? atoi(argv[3]) : 1); int n = atoi(argv[2]), bad = 0;
	for (int c = 0; c < n; c++) {
		if (c % 8 == 0) { Bytes rom(0x42600); for (auto &b : rom) b = g(); load_rom(rom); t->reset = 0; t->pause = 1; while (!R(paused)) tick(); }
		Bytes rom(0x42600);
		for (int k = 0; k < 3; k++) for (int i = 0; i < 0x4000; i++) {
			rom[0x20000 + k * 0x4000 + i] = k == 0 ? R(gfx__BRA__0__KET____DOT__tiles__DOT__mem)[i] : k == 1 ? R(gfx__BRA__1__KET____DOT__tiles__DOT__mem)[i] : R(gfx__BRA__2__KET____DOT__tiles__DOT__mem)[i];
			rom[0x2c000 + k * 0x4000 + i] = k == 0 ? R(gfx__BRA__0__KET____DOT__sprites__DOT__mem)[i] : k == 1 ? R(gfx__BRA__1__KET____DOT__sprites__DOT__mem)[i] : R(gfx__BRA__2__KET____DOT__sprites__DOT__mem)[i];
			if (i < 512) rom[0x42000 + k * 512 + i] = k == 0 ? R(gfx__BRA__0__KET____DOT__proms__DOT__mem)[i] : k == 1 ? R(gfx__BRA__1__KET____DOT__proms__DOT__mem)[i] : R(gfx__BRA__2__KET____DOT__proms__DOT__mem)[i];
		}
		Bytes vram(2048), spr(256); for (auto &b : vram) b = g(); for (auto &b : spr) b = g();
		if (c % 3 == 1) for (int i = 0; i < 64; i++) spr[i * 4 + (c % 3 == 1 && c % 2 ? 0 : 2)] = 100 + i % 5;      // crowded lines
		int layout = c % 3, latch = g() & 3; t->layout = layout; put(vram, spr, latch);
		Bytes got = picture();
		bool fx = !(latch & 1), fy = layout == 1 ? !(latch & 2) : fx;
		Bytes want = model(rom, vram, spr, layout, fx, fy);
		if (got != want) {
			bad++; size_t d = 0, k = got.size(); for (size_t i = 0; i < got.size() && i < want.size(); i++) if (got[i] != want[i]) { d++; k = std::min(k, i); }
			printf("FAIL case %d layout %d flip %d %d: %zu bytes differ, first at x %zu y %zu (size %zu)\n", c, layout, fx, fy, d, k / 3 % 256, k / 768, got.size());
		}
	}
	printf("picture: %d of %d random cases exact\n", n - bad, n); return bad != 0;
}

static int do_cap(int argc, char **argv)
{
	Bytes rom = load(argv[2]); int mod = strtol(argv[3], 0, 0); set_mod(mod); load_rom(rom); t->reset = 0; t->pause = 1; while (!R(paused)) tick();
	std::vector<std::string> names;
	for (auto &e : std::filesystem::directory_iterator(argv[4])) { std::string s = e.path().string(); if (s.size() > 9 && s.substr(s.size() - 9) == "_vram.bin") names.push_back(s.substr(0, s.size() - 9)); }
	std::sort(names.begin(), names.end()); int bad = 0, shifted = 0;
	for (auto &n : names) {
		Bytes vram = load(n + "_vram.bin"), spr = load(n + "_spr.bin"), pix = load(n + "_pix.bin"), lat = load(n + "_latch.bin");
		put(vram, spr, lat[0]); Bytes got = picture(), want;
		for (size_t i = 0; i + 3 < pix.size(); i += 4) { want.push_back(pix[i + 2]); want.push_back(pix[i + 1]); want.push_back(pix[i]); }
		// MAME puts the sprites 16 lines off when Gigas or Perfect Billiard turns the picture; its source lists this as unfinished
		bool turned = (mod & 3) == 0 ? !(lat[0] & 1) : (mod & 3) == 1 && !(lat[0] & 2);
		if (turned && got != want) {
			for (size_t i = 2; i < spr.size(); i += 4) spr[i] -= 16;
			put(vram, spr, lat[0]); Bytes g2 = picture(); if (g2 == want) { shifted++; continue; }
		}
		long d = 0; if (got.size() != want.size()) d = -1; else for (size_t i = 0; i < got.size(); i += 3) d += memcmp(&got[i], &want[i], 3) != 0;
		if (d) { bad++; printf("%s: %ld pixels differ (latch %02x)\n", n.c_str(), d, lat[0]); ppm(n + "_core.ppm", got); ppm(n + "_mame.ppm", want); }
	}
	printf("%s: %zu of %zu pictures exact, %d more are exact with MAME's 16 line sprite offset\n", argv[4], names.size() - bad - shifted, names.size(), shifted); return bad != 0;
}

static int do_run(int argc, char **argv)
{
	std::map<std::string, long> o = {{"in0",255},{"in1",255},{"dial",0},{"dsw1",255},{"dsw2",255},{"dsw3",255},{"irq120",0},{"pause",0},{"hadj",0},{"vadj",0},{"pauses",0},{"first",0},{"every",1}};
	std::multimap<long, std::pair<std::string, long>> script; long na = 0, nb = 0, nc = 0; std::set<long> dump;
	for (int i = 6; i < argc; i++) {
		std::string a = argv[i]; size_t e = a.find('='); std::string k = a.substr(0, e), v = a.substr(e + 1);
		if (k == "script") { std::ifstream f(v); long fr; std::string n, val; while (f >> fr >> n >> val) script.insert({fr, {n, strtol(val.c_str(), 0, 0)}}); }
		else if (k == "dump") { std::stringstream f(v); std::string n; while (std::getline(f, n, ',')) dump.insert(atol(n.c_str())); }
		else if (k == "near") sscanf(v.c_str(), "%ld:%ld:%ld", &na, &nb, &nc);
		else o[k] = strtol(v.c_str(), 0, 0);
	}
	int mod = strtol(argv[3], 0, 0);
	auto apply = [&]() {
		int stick = mod & 3 ? 0 : 0x3C;   // nothing is connected there on Gigas and Omega; the core keeps the bits high too
		t->in0 = o["in0"] | stick; t->in1 = o["in1"] | stick; t->dial_0 = t->dial_1 = o["dial"]; t->dsw1 = o["dsw1"]; t->dsw2 = o["dsw2"]; t->dsw3 = o["dsw3"];
		t->irq_test = !o["irq120"] ? 0 : mod & 0x20 ? 25599 : 24999; t->pause = o["pause"]; t->h_adj = o["hadj"] & 15; t->v_adj = o["vadj"] & 15;
	};
	long frames = atol(argv[4]); std::string prefix = argv[5];
	apply(); set_mod(mod); load_rom(load(argv[2]));
	// start at the end of the visible picture, as MAME does, so that both machines are in step
	while (!(R(v) == 240 && R(h) == 0 && R(div) == 0)) tick();
	t->reset = 0;
	FILE *au = fopen((prefix + ".s16").c_str(), "wb"), *lg = fopen((prefix + "_writes.txt").c_str(), "w");
	Bytes img; long clk = 0, hc = 0, fr = 0, gf = 0, hs = 0, vs = 0, hp = 0, vp = 0; bool pv = true, ph = t->hsync, ps = t->vsync, pw = false; int latch = -1;
	double rate = mod & 0x20 ? 49152000.0 : 48000000.0; double au_t = 0;
	std::mt19937 dice(o["pauses"]); long flip_at = o["pauses"] ? 3000000 : -1; int pauses = 0;
	while (fr < frames) {
		// random pauses: the times in the list leave the paused clocks out, so the list has to stay the same
		if (flip_at-- == 0) { t->pause = !t->pause; pauses += t->pause; flip_at = dice() % 3000000; o["pause"] = t->pause; }
		bool ce = t->ce_pix, stopped = R(paused); sample(img); tick(); if (!stopped) clk++; hc++;
		if ((au_t += 48000) >= rate) { au_t -= rate; short s = t->audio; fwrite(&s, 2, 1, au); }
		bool w = R(mem_we) && R(cs_sn);
		if (w && !pw) fprintf(lg, "%.6f sn%d %02X\n", clk / rate, (R(a) & 3) + 1, R(cpu_do));
		pw = w;
		if (R(latch) != latch) { latch = R(latch); fprintf(lg, "%.6f latch %02X\n", clk / rate, latch); }
		if (!ce) continue;
		if (t->hsync && !ph) { hp = hc - hs; hs = hc; }
		if (t->vsync && !ps) { vp = hc - vs; vs = hc; }
		if (t->vblank && !pv) {
			fr++;
			if (fr >= o["first"] && (fr - o["first"]) % o["every"] == 0 && (!nb || (fr >= na - nc && (fr - na + nc) % nb <= 2 * nc)) && img.size() == 256 * 224 * 3) { char n[32]; snprintf(n, 32, "_%05ld.ppm", fr); ppm(prefix + n, img); }
			img.clear();
			if (dump.count(fr)) {   // at line 240, when MAME draws the picture
				char n[32]; snprintf(n, 32, "_%05ld", fr);
				std::ofstream v(prefix + n + "_vram.bin", std::ios::binary), s(prefix + n + "_spr.bin", std::ios::binary);
				for (int i = 0; i < 2048; i++) v.put(R(vram__DOT__mem)[i]);
				for (int i = 0; i < 256; i++) s.put(R(sram__DOT__mem)[i]);
			}
			if (!R(paused)) gf++;     // inputs follow the game's own pictures, not the paused ones
			auto r = script.equal_range(gf); for (auto i = r.first; i != r.second; ++i) o[i->second.first] = i->second.second;
			apply();
		}
		ph = t->hsync; ps = t->vsync; pv = t->vblank;
	}
	fclose(au); fclose(lg);
	{ FILE *f = fopen((prefix + "_ram.bin").c_str(), "wb"); for (int i = 0; i < 4096; i++) fputc(R(ram__DOT__mem)[i], f); fclose(f); }
	if (pauses) printf("%d pauses, %ld clocks stopped\n", pauses, hc - clk);
	printf("%ld pictures, line %.3f kHz, picture %.3f Hz\n", frames, rate / hp / 1000, rate / vp); return 0;
}

int main(int argc, char **argv)
{
	t = new Vgigas_board; defaults(); std::string m = argc > 2 ? argv[1] : "";
	if (m == "rand") return do_rand(argc, argv);
	if (m == "cap" && argc > 4) return do_cap(argc, argv);
	if (m == "run" && argc > 5) return do_run(argc, argv);
	fprintf(stderr, "see the top of tb.cpp\n"); return 2;
}
