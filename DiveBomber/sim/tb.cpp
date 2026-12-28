// Simulation of the whole board.
//
//   tb load <rom image>
//      sends the ROM image the way MiSTer does and checks every byte
//   tb run <rom image> <frames> <folder> [key=value ...]
//      runs the game from power-on. Writes pictures (256x224 RGB), sound.txt (writes
//      to the sound chips), msg.txt (latches) and, with wav=1, sound (u16le, 48 kHz).
//      start=N (pixel of the first line at which the CPUs leave reset, 1: in step with MAME)
//      keys: play=1 (coin, start, moves as in cap.lua)  every=N  sync60=1 (gives the
//      CPUs MAME's 100000 clocks per picture)  flip=1  cocktail=1  hadj= vadj=  wav=1
//   tb script <rom image> <frames> <folder> <script> [every=N]
//      a run in step with MAME, driven by a script (see cmd_script). Writes every port
//      write of the three CPUs and a checksum of every Nth picture. If the folder's
//      want.txt has MAME's checksums, the first pictures that differ are saved.
//   tb cap <rom image> <folder> [flip=1]
//      draws the video memory captured from MAME (c*.bin) and compares the result
//      with MAME's picture (p*.rgb), pixel by pixel; flip=1 expects it turned by 180
//
// SPDX-License-Identifier: GPL-3.0-or-later
#include "Vsim_top.h"
#include "Vsim_top___024root.h"
#include "verilated.h"
#include <algorithm>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <filesystem>
#include <fstream>
#include <map>
#include <sstream>
#include <string>
#include <vector>
typedef std::vector<unsigned char> Bytes;
static Vsim_top *t;
#define B(x) (t->rootp->sim_top__DOT__board__DOT__##x)
#define SD (t->rootp->sim_top__DOT__ram__DOT__mem)
static const int W = 256, H = 224;

static void tick()
{
	t->clk = t->clk_cpu = 0; t->eval();
	t->clk_cpu = B(ph) == 7;        // the CPUs' clock enable; pause is still checked inside
	t->clk = 1; t->eval();
}
static Bytes load(const std::string &name)
{
	std::ifstream f(name, std::ios::binary);
	return Bytes((std::istreambuf_iterator<char>(f)), std::istreambuf_iterator<char>());
}
static void save(const std::string &name, const Bytes &b)
{
	std::ofstream f(name, std::ios::binary); f.write((const char *)b.data(), b.size());
}
static int sd_index(int a)          // byte address in the image -> word in the model
{
	int bank = a < 0x40000 ? 0 : a < 0x80000 ? 1 : a < 0x100000 ? 2 : 3;
	int off = a - (bank == 0 ? 0 : bank == 1 ? 0x40000 : bank == 2 ? 0x80000 : 0x100000);
	return bank << 18 | off >> 1;
}
static void init()
{
	t = new Vsim_top;
	t->reset = 1; t->hold = 0; t->pause = t->flip = t->rom_wr = t->rom_loading = 0; t->h_adj = t->v_adj = 0;
	t->in0 = t->in1 = t->in_sys = t->dsw1 = 0xff; t->dsw2 = 0x02; t->dsw3 = t->dsw4 = 0xff;
}
static void poke(const Bytes &rom)  // fills the memories directly
{
	for (int a = 0; a < 0x140000; a += 2) SD[sd_index(a)] = rom[a] | rom[a + 1] << 8;
	for (int i = 0; i < 0x8000; i++) {
		B(rom_f__DOT__mem)[i] = rom[0x140000 + i]; B(rom_s__DOT__mem)[i] = rom[0x148000 + i]; B(rom_r__DOT__mem)[i] = rom[0x150000 + i];
	}
	for (int i = 0; i < 0x2000; i++) { B(rom_t0__DOT__mem)[i] = rom[0x158000 + 2 * i]; B(rom_t1__DOT__mem)[i] = rom[0x158001 + 2 * i]; }
#define PROM(n) for (int i = 0; i < 0x400; i++) { \
		B(prom__BRA__##n##__KET____DOT__prom_l1__DOT__mem)[i] = rom[0x168000 + n * 0x400 + i] & 15; \
		B(prom__BRA__##n##__KET____DOT__prom_l2__DOT__mem)[i] = rom[0x168C00 + n * 0x400 + i] & 15; \
		B(prom__BRA__##n##__KET____DOT__prom_tx__DOT__mem)[i] = rom[0x169800 + n * 0x400 + i] & 15; \
		if (i < 0x100) B(prom__BRA__##n##__KET____DOT__prom_sp__DOT__mem)[i] = rom[0x16A400 + n * 0x100 + i] & 15; }
	PROM(0) PROM(1) PROM(2)
}
static Bytes dump()                 // the image as it lies in the memories
{
	Bytes r(0x16A700);
	for (int a = 0; a < 0x140000; a += 2) { int w = SD[sd_index(a)]; r[a] = w; r[a + 1] = w >> 8; }
	for (int i = 0; i < 0x8000; i++) {
		r[0x140000 + i] = B(rom_f__DOT__mem)[i]; r[0x148000 + i] = B(rom_s__DOT__mem)[i]; r[0x150000 + i] = B(rom_r__DOT__mem)[i];
	}
	for (int i = 0; i < 0x2000; i++) { r[0x158000 + 2 * i] = B(rom_t0__DOT__mem)[i]; r[0x158001 + 2 * i] = B(rom_t1__DOT__mem)[i]; }
#define PROMR(n) for (int i = 0; i < 0x400; i++) { \
		r[0x168000 + n * 0x400 + i] = B(prom__BRA__##n##__KET____DOT__prom_l1__DOT__mem)[i]; \
		r[0x168C00 + n * 0x400 + i] = B(prom__BRA__##n##__KET____DOT__prom_l2__DOT__mem)[i]; \
		r[0x169800 + n * 0x400 + i] = B(prom__BRA__##n##__KET____DOT__prom_tx__DOT__mem)[i]; \
		if (i < 0x100) r[0x16A400 + n * 0x100 + i] = B(prom__BRA__##n##__KET____DOT__prom_sp__DOT__mem)[i]; }
	PROMR(0) PROMR(1) PROMR(2)
	return r;
}

// collects the picture from the board's outputs
struct Screen {
	Bytes pic = Bytes(W * H * 3); int x = 0, y = 0, frames = 0, bad = 0; bool vb = true, hb = true;
	bool step()                 // after every clock; true when a picture is complete
	{
		if (!t->ce_pix) return false;
		bool done = false;
		if (!t->vblank && vb) { x = 0; y = 0; }              // before the first pixel is stored
		if (!t->hblank && !t->vblank) {
			if (x < W && y < H) { unsigned c = t->rgb; unsigned char *p = &pic[(y * W + x) * 3]; p[0] = c >> 16; p[1] = c >> 8; p[2] = c; } else bad++;
			x++;
		}
		if (t->hblank && !hb) { if (!t->vblank && x != W) bad++; if (!t->vblank) y++; x = 0; }
		if (t->vblank && !vb) { if (y != H && frames) bad++; done = true; frames++; }
		hb = t->hblank; vb = t->vblank;
		return done;
	}
};

static int cmd_load(const Bytes &rom)
{
	t->rom_loading = 1;
	for (int i = 0; i < 40000; i++) tick();
	long n = 0; unsigned r0 = t->refreshes;
	for (size_t i = 0; i < rom.size(); i++) {
		t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i];
		int w = 0; do { tick(); n++; } while (!t->rom_ack && ++w < 1000);
		if (w >= 1000) { printf("no answer at %zx\n", i); return 1; }
		t->rom_wr = 0; tick(); n++;
	}
	t->rom_loading = 0; for (int i = 0; i < 100; i++) tick();
	Bytes d = dump(); long bad = 0, tested = 0;
	for (size_t i = 0; i < d.size(); i++) {
		if (i >= 0x15C000 && i < 0x168000) continue;     // the text ROMs' unused part
		int want = i >= 0x168000 ? rom[i] & 15 : rom[i];
		tested++; if (d[i] != want && bad++ < 5) printf("  %zx is %02x, not %02x\n", i, d[i], want);
	}
	printf("load: %ld bytes compared, %ld wrong, %.1f clocks per byte, %u refreshes in %.1f ms, %u SDRAM errors\n",
		tested, bad, (double)n / rom.size(), t->refreshes - r0, n / 48000.0, t->errors);
	return bad || t->errors;
}

static int cmd_run(const Bytes &rom, int frames, const std::string &out, std::map<std::string, int> k)
{
	std::filesystem::create_directories(out);
	poke(rom);
	bool play = k["play"], sync60 = k["sync60"], wav = k["wav"]; int every = k.count("every") ? k["every"] : 60;
	t->flip = k["flip"]; t->h_adj = k["hadj"] & 15; t->v_adj = k["vadj"] & 15; if (k["cocktail"]) t->dsw2 = 0x06;
	FILE *snd = fopen((out + "/sound.txt").c_str(), "w"), *msg = fopen((out + "/msg.txt").c_str(), "w"), *nmi = fopen((out + "/nmi.txt").c_str(), "w"), *rnd = fopen((out + "/rng.txt").c_str(), "w"), *pcm = wav ? fopen((out + "/sound.pcm").c_str(), "wb") : nullptr;
	for (int i = 0; i < 40000; i++) tick();
	while (!(B(v) == 224 && B(h) == (k.count("start") ? k["start"] : 1))) tick();         // MAME starts at the beginning of a vertical blank, after the NMI
	t->reset = 0;
	Screen s; long n = 0, late = 0, late_lines = 0; int f = 0, hold = 0, oldh = -1; unsigned r0 = t->refreshes;
	long hs = 0, vs = 0, first_vs = 0, last_vs = 0; bool ohs = false, ovs = false; int amin = 65535, amax = 0; double acc = 0; long cyc = 0, cyc0 = 0, cmin = 1 << 30, cmax = 0; std::map<int, int> late_at;
	while (f < frames) {
		bool step = B(ph) == 7 && !t->pause && !t->hold;
		tick(); n++; cyc += step;
		int h = B(h), v = B(v);
		if (h != oldh) {
			oldh = h;
			if (sync60 && v == 219 && h == 0) hold = 1377;   // 384 x 264 - 100000, and one that is counted at once
			if (hold) hold--; t->hold = hold > 0;
			if (h == 265 && t->late) { late_lines++; late_at[f]++; }
			if (v == 224 && h == 0) {
				if (f) { cmin = std::min(cmin, cyc - cyc0); cmax = std::max(cmax, cyc - cyc0); }
				f++; cyc0 = cyc;
				if (play) {
					auto in = [&](bool on, unsigned char &p, int bit) { if (on) p &= ~(1 << bit); };
					unsigned char a = 0xff, c = 0xff;
					in(f >= 600 && f < 606, c, 3); in(f >= 700 && f < 706, a, 6);
					if (f > 800) {
						in(f % 12 < 6, a, 4); in(f % 90 < 8, a, 5); in(f % 400 < 150, a, 7);
						for (int i = 1; i <= 4; i++) in(f / 55 % 7 == i || f / 130 % 5 == i, a, i - 1);
					}
					t->in0 = a; t->in_sys = c;
				}
			}
		}
		if (B(f_iwe)) { int a = B(fa) & 255, d = B(fdo); if (a < 6) fprintf(snd, "%d %d %02x\n", f, a, d); else fprintf(msg, "%d fg>%02x %02x\n", f, a, d); }
		if (B(s_iwe) && (B(sa) & 255) == 0x80) fprintf(msg, "%d spr>fg %02x\n", f, B(sdo));
		if (B(s_mwe) && B(sa) == 0xe137) fprintf(rnd, "%d %ld %02x\n", f, cyc - cyc0, B(sdo));  // the random number
		if (B(s_mwe) && B(sa) == 0xe000) fprintf(nmi, "%d %ld %02x R=%02x\n", f, cyc - cyc0, B(sdo), B(sprcpu__DOT__r_reg));  // sprite CPU: work for this frame begins or ends
		if (B(r_iwe)) { int a = B(ra) & 255, d = B(rdo); if (a == 0x40) fprintf(msg, "%d roz>fg %02x\n", f, d); else if (a >= 0x10 && a < 0x15) fprintf(msg, "%d roz%02x %02x\n", f, a, d); }
		if (t->hsync && !ohs) hs++;
		if (t->vsync && !ovs) { if (!vs++) first_vs = n; last_vs = n; }
		ohs = t->hsync; ovs = t->vsync;
		amin = std::min(amin, (int)t->audio); amax = std::max(amax, (int)t->audio);
		if (pcm && (acc += 0.001) >= 1) { acc -= 1; unsigned short a = t->audio; fwrite(&a, 2, 1, pcm); }
		if (s.step() && f % every == 0) { char b[32]; snprintf(b, 32, "/f%05d.rgb", f); save(out + b, s.pic); }
	}
	fclose(snd); fclose(msg); fclose(rnd); fclose(nmi); if (pcm) fclose(pcm);
	double period = vs > 1 ? (last_vs - first_vs) / double(vs - 1) / 48e6 : 0;
	printf("run %s: %d frames, %.3f Hz, %.3f kHz, picture errors %d, late sprite lines %ld, audio %d-%d, refreshes per 64 ms %.0f, SDRAM errors %u\n",
		out.c_str(), f, period ? 1 / period : 0, hs / (n / 48e6) / 1000, s.bad, late_lines, amin, amax, (t->refreshes - r0) / (n / 48e6) * 0.064, t->errors);
	printf("  CPU clocks per frame %ld-%ld\n", cmin, cmax);
	if (late_lines) { printf("  late sprite lines by frame:"); for (auto &e : late_at) printf(" %d:%d", e.first, e.second); puts(""); }
	return s.bad || t->errors;
}

static int cmd_cap(const Bytes &rom, const std::string &dir, std::map<std::string, int> k)
{
	poke(rom);
	bool flip = k["flip"]; t->flip = flip; int files = 0, wrong = 0, late = 0;
	std::vector<std::string> names;
	for (auto &e : std::filesystem::directory_iterator(dir)) { std::string n = e.path().filename(); if (n[0] == 'c' && n.find(".bin") != n.npos) names.push_back(n.substr(1, 5)); }
	std::sort(names.begin(), names.end());
	for (int i = 0; i < 40000; i++) tick();
	t->hold = 1; t->reset = 0; for (int i = 0; i < 50; i++) tick();
	int part = 0, parts = k.count("parts") ? k["parts"] : 1;
	for (auto &n : names) {
		if (part++ % parts != k["part"]) continue;
		Bytes c = load(dir + "/c" + n + ".bin"), p = load(dir + "/p" + n + ".rgb");
		if (c.size() != 8192 + 33 || p.size() != size_t(W * H * 3)) { printf("  %s: missing or wrong size\n", n.c_str()); wrong++; continue; }
		while (B(v) != 230) tick();
		const unsigned char *q = c.data();
		for (int i = 0; i < 1024; i++) { B(ram_code__DOT__mem)[i] = q[i]; B(ram_attr__DOT__mem)[i] = q[1024 + i]; } q += 2048;
		for (int i = 0; i < 512; i++) {
			B(sprites__DOT__list__BRA__0__KET____DOT__ram__DOT__mem)[i] = q[4 * i]; B(sprites__DOT__list__BRA__1__KET____DOT__ram__DOT__mem)[i] = q[4 * i + 1];
			B(sprites__DOT__list__BRA__2__KET____DOT__ram__DOT__mem)[i] = q[4 * i + 2]; B(sprites__DOT__list__BRA__3__KET____DOT__ram__DOT__mem)[i] = q[4 * i + 3];
		} q += 2048;
		for (int i = 0; i < 1024; i++) { B(psac1__DOT__ram_code__DOT__mem)[i] = q[i]; B(psac1__DOT__ram_color__DOT__mem)[i] = q[1024 + i]; } q += 2048;
		for (int i = 0; i < 1024; i++) { B(psac2__DOT__ram_code__DOT__mem)[i] = q[i]; B(psac2__DOT__ram_color__DOT__mem)[i] = q[1024 + i]; } q += 2048;
		for (int i = 0; i < 14; i++) { B(psac1__DOT__r)[i] = q[i]; B(psac2__DOT__r)[i] = q[14 + i]; } q += 28;
		B(wrap) = (q[0] ? 1 : 0) | (q[1] ? 2 : 0); B(enable) = (q[2] ? 1 : 0) | (q[3] ? 2 : 0); B(pal1) = q[4] >> 4 & 3; B(pal2) = q[4] & 3;
		Screen s; s.vb = true; while (!s.step()) { tick(); if (B(h) == 265 && t->late) late++; }
		long bad = 0; int fx = -1, fy = -1;
		for (int y = 0; y < H; y++) for (int x = 0; x < W; x++) {
			int o = flip ? (H - 1 - y) * W + W - 1 - x : y * W + x;
			if (memcmp(&s.pic[(y * W + x) * 3], &p[o * 3], 3)) { if (!bad++) { fx = x; fy = y; } }
		}
		files++;
		if (bad) { wrong++; printf("  %s: %ld pixels differ, first at %d,%d\n", n.c_str(), bad, fx, fy); if (wrong <= 3) save(dir + "/x" + n + ".rgb", s.pic); }
	}
	printf("cap %s%s: %d pictures, %d differ, late %d, SDRAM errors %u\n", dir.c_str(), flip ? " flipped" : "", files, wrong, late, t->errors);
	return wrong;
}

static unsigned crc(const Bytes &b)
{
	static unsigned tab[256]; if (!tab[1]) for (unsigned i = 0; i < 256; i++) { unsigned c = i; for (int k = 0; k < 8; k++) c = c & 1 ? 0xEDB88320u ^ c >> 1 : c >> 1; tab[i] = c; }
	unsigned c = ~0u; for (unsigned char x : b) c = tab[(c ^ x) & 255] ^ c >> 8; return ~c;
}

// Script lines, "FRAME KEY VALUE [VALUE]", values in hex:
//   in0 in1 sys dsw1 dsw2 dsw3 dsw4   the ports' bits
//   pf ps pr ADDR VALUE   writes a byte into the RAM of the fg, spr or roz CPU
//   hf hs hr ADDR VALUE   the same in every frame from here on; VALUE xx ends it
//   xs ADDR VALUE        changes a byte of the sprite CPU's program
//   btn 0|1              the coin button, through coin_pulse
//   pause FRAMES [LINES [START]]  (decimal) presses pause at line START (100) and lets go that much later;
//                         frames in which the CPUs stand still are not counted
//   flip 0|1              the picture is turned back before it is compared
static int cmd_script(const Bytes &rom, int frames, const std::string &out, const std::string &script, std::map<std::string, int> k)
{
	std::filesystem::create_directories(out); poke(rom);
	int every = k.count("every") ? k["every"] : 5;
	std::map<int, std::vector<std::vector<std::string>>> todo;
	{ std::ifstream f(script); std::string l; while (std::getline(f, l)) { std::istringstream s(l); std::vector<std::string> a; std::string w; while (s >> w) a.push_back(w); if (a.size() >= 3 && a[0][0] != '#') todo[atoi(a[0].c_str())].push_back(a); } }
	std::map<int, unsigned> want; { std::ifstream f(out + "/../mame/want.txt"); int n; std::string h; while (f >> n >> h) want[n] = strtoul(h.c_str(), nullptr, 16); }
	auto hex = [](const std::string &s) { return (int)strtoul(s.c_str(), nullptr, 16); };
	auto write = [&](char c, int a, int d) { a &= 0x1fff; if (c == 'f') B(ram_f__DOT__mem)[a] = d; else if (c == 's') B(ram_s__DOT__mem)[a] = d; else B(ram_r__DOT__mem)[a] = d; };
	std::map<std::string, int> holds; long pause_from = -1, pause_len = 0, pause_line = 100; bool flip = false;
	auto apply = [&](int f) {
		if (todo.count(f)) for (auto &a : todo[f]) {
			const std::string &key = a[1];
			if (key == "in0") t->in0 = hex(a[2]); else if (key == "in1") t->in1 = hex(a[2]); else if (key == "sys") t->in_sys = hex(a[2]);
			else if (key == "dsw1") t->dsw1 = hex(a[2]); else if (key == "dsw2") t->dsw2 = hex(a[2]); else if (key == "dsw3") t->dsw3 = hex(a[2]); else if (key == "dsw4") t->dsw4 = hex(a[2]);
			else if (key == "xs") B(rom_s__DOT__mem)[hex(a[2]) & 0x7fff] = hex(a[3]);
			else if (key[0] == 'p' && key.size() == 2) write(key[1], hex(a[2]), hex(a[3]));
			else if (key[0] == 'h' && key.size() == 2) { std::string n = key.substr(1) + a[2]; if (a[3] == "xx") holds.erase(n); else holds[n] = hex(a[3]); }
			else if (key == "pause") { pause_from = 1; pause_len = (atol(a[2].c_str()) * 264 + (a.size() > 3 ? atol(a[3].c_str()) : 0)); pause_line = a.size() > 4 ? atol(a[4].c_str()) : 100; }
			else if (key == "btn") t->coin_button = hex(a[2]);
			else if (key == "flip") flip = hex(a[2]);
			else { printf("unknown key %s\n", key.c_str()); exit(2); }
		}
		for (auto &h : holds) write(h.first[0], hex(h.first.substr(1)), h.second);
	};
	FILE *fo = fopen((out + "/fg_out.txt").c_str(), "w"), *so = fopen((out + "/spr_out.txt").c_str(), "w"), *ro = fopen((out + "/roz_out.txt").c_str(), "w"), *po = fopen((out + "/pics.txt").c_str(), "w");
	for (int i = 0; i < 40000; i++) tick();
	while (!(B(v) == 224 && B(h) == 1)) tick();
	apply(0); t->flip = flip; t->reset = 0;
	// every read of an input port; with replay=1 the n-th read of a port gets the n-th value that MAME's program read
	FILE *io = fopen((out + "/in.txt").c_str(), "w"); std::map<int, std::vector<int>> rep; std::map<int, size_t> cnt;
	if (k.count("replay")) { std::ifstream r(out + "/../mame/in.txt"); int fr, cl; std::string p, v; while (r >> fr >> cl >> p >> v) rep[hex(p)].push_back(hex(v)); }
	auto now = [&](int p) { return (int)(p == 0x30 ? t->in0 : p == 0x31 ? t->in1 : p == 0x32 ? t->dsw1 : p == 0x33 ? t->dsw2 : t->in_sys); };
	auto feed = [&](int p) { if (!rep.count(p)) return; auto &q = rep[p]; int v = q[std::min(cnt[p], q.size() - 1)]; if (p == 0x30) t->in0 = v; else if (p == 0x31) t->in1 = v; else if (p == 0x32) t->dsw1 = v; else if (p == 0x33) t->dsw2 = v; else t->in_sys = v; };
	auto feedall = [&]() { for (int p : {0x30, 0x31, 0x32, 0x33, 0x36}) feed(p); }; feedall();
	Screen s; int f = 0, hold = 0, oldh = -1, saved = 0, still = 0, moved = 0; long late = 0, wrong = 0, compared = 0, held = 0, lines = 0; Bytes last; bool pic_flip = flip;
	FILE *lo = fopen((out + "/lat.txt").c_str(), "w"); long cyc = 0, cyc0 = 0; bool end = false;      // lat: every write and read of the latches with its CPU clock
	while (!end) {
		bool step = B(ph) == 7 && !t->hold && !t->paused;
		tick(); cyc += step; int h = B(h), v = B(v);
		if (h != oldh) {
			oldh = h;
			if (v == 219 && h == 0) hold = 1377;
			if (hold) hold--; t->hold = hold > 0;
			if (h == 265 && t->late && f > 7) late++;
			if (h == 0) {
				lines++;
				if (pause_from > 0 && v == pause_line) { t->pause = 1; pause_from = -1; }
				else if (t->pause && --pause_len <= 0) t->pause = 0;
			}
			if (v == 224 && h == 0) { if (t->paused) held++; else { apply(++f); feedall(); cyc0 = cyc; } t->flip = flip; }
		}
		if (f < frames) {
		auto lat = [&](const char *n, int d) { fprintf(lo, "%d %ld %s %02x\n", f, cyc - cyc0, n, d); };
		if (B(f_iwe) && (B(fa) & 255) == 0x10) lat("fg>roz", B(fdo)); if (B(f_iwe) && (B(fa) & 255) == 0x20) lat("fg>spr", B(fdo));
		if (B(s_iwe) && (B(sa) & 255) == 0x80) lat("spr>fg", B(sdo)); if (B(r_iwe) && (B(ra) & 255) == 0x40) lat("roz>fg", B(rdo));
		if (B(f_ird) && B(f_rp) == 0x10) lat("roz>fg.read", B(roz2fg)); if (B(f_ird) && B(f_rp) == 0x20) lat("spr>fg.read", B(spr2fg));
		if (B(s_ird) && B(s_rp) == 0x80) lat("fg>spr.read", B(fg2spr)); if (B(r_ird) && B(r_rp) == 0x40) lat("fg>roz.read", B(fg2roz));
		if (B(s_mwe) && B(sa) == 0xe137) lat("random", B(sdo));
		if (B(f_ird)) { int p = B(f_rp); if (p == 0x30 || p == 0x31 || p == 0x32 || p == 0x33 || p == 0x36) { fprintf(io, "%d %ld %02x %02x\n", f, cyc - cyc0, p, now(p)); cnt[p]++; feed(p); } }
		if (B(f_iwe)) fprintf(fo, "%d %02x %02x\n", f, B(fa) & 255, B(fdo));
		if (B(s_iwe)) fprintf(so, "%d %02x %02x\n", f, B(sa) & 255, B(sdo));
		if (B(r_iwe)) fprintf(ro, "%d %02x %02x\n", f, B(ra) & 255, B(rdo));
		}
		if (s.step()) {
			end = f >= frames;
			Bytes p = s.pic; bool turned = pic_flip; pic_flip = t->flip;
			if (turned) { Bytes q(p.size()); for (int i = 0; i < W * H; i++) memcpy(&q[i * 3], &p[(W * H - 1 - i) * 3], 3); p = q; }
			if (t->paused) { if (!last.empty()) { if (p == last) still++; else moved++; } last = p; continue; }
			last.clear();
			if (f % every || !f) continue;
			unsigned c = crc(p); fprintf(po, "%d %08x%s\n", f, c, turned ? " turned" : "");
			if (want.count(f)) { compared++; if (want[f] != c) { wrong++; if (saved < 12) { saved++; char b[32]; snprintf(b, 32, "/f%05d.rgb", f); save(out + b, p); } } }
		}
	}
	for (FILE *x : {fo, so, ro, po, lo, io}) fclose(x);
	Bytes ram; auto add = [&](auto &m, int n) { for (int i = 0; i < n; i++) ram.push_back(m[i]); };
	add(B(ram_f__DOT__mem), 8192); add(B(ram_s__DOT__mem), 8192); add(B(ram_r__DOT__mem), 8192); add(B(ram_code__DOT__mem), 1024); add(B(ram_attr__DOT__mem), 1024);
	add(B(psac1__DOT__ram_code__DOT__mem), 1024); add(B(psac1__DOT__ram_color__DOT__mem), 1024); add(B(psac2__DOT__ram_code__DOT__mem), 1024); add(B(psac2__DOT__ram_color__DOT__mem), 1024);
	add(B(sprites__DOT__list__BRA__0__KET____DOT__ram__DOT__mem), 512); add(B(sprites__DOT__list__BRA__1__KET____DOT__ram__DOT__mem), 512); add(B(sprites__DOT__list__BRA__2__KET____DOT__ram__DOT__mem), 512); add(B(sprites__DOT__list__BRA__3__KET____DOT__ram__DOT__mem), 512);
	save(out + "/mem.bin", ram); printf("memory at the end: %zu bytes, checksum %08x, credits %02x\n", ram.size(), crc(ram), B(ram_f__DOT__mem)[0x35]);
	printf("script %s: %d frames, %ld pictures compared, %ld differ, picture format errors %d, late sprite lines after frame 7 %ld, SDRAM errors %u, frames paused %ld (pictures still %d, moved %d)\n",
		script.c_str(), f, compared, wrong, s.bad, late, t->errors, held, still, moved);
	printf("NMIs fg %u spr %u roz %u; with the interrupt left on %u %u %u\n", B(fgcpu__DOT__nmis), B(sprcpu__DOT__nmis), B(rozcpu__DOT__nmis), B(fgcpu__DOT__nmis_ei), B(sprcpu__DOT__nmis_ei), B(rozcpu__DOT__nmis_ei));
	return wrong || s.bad || t->errors;
}

// sync <rom> <first> <last>: every CRT position (h 0-15, v 0-15) with flip off and on, 512 combinations. Each one is set at a
// random moment and stays for two whole pictures. Every line must have one hsync of 32 pixels, every picture one vsync of 8 lines.
static int cmd_sync(const Bytes &rom, int from, int to)
{
	poke(rom); srand(from + 1);
	for (int i = 0; i < 40000; i++) tick();
	t->reset = 0; Screen s;
	bool oh = 0, ov = 0; int oldh = -1; long now = 0, h0 = 0, v0 = 0; int nh = 0, nv = 0; long lines = 0, pics = 0, bad = 0, badlen = 0, hpos = -1, vpos = -1, line = 0, pic = 0; bool first = true;
	auto one = [&]() {                       // true at the start of a picture
		tick(); now++; s.step(); bool top = false; int h = B(h), v = B(v);
		if (t->hsync && !oh) { nh++; h0 = now; hpos = now - line; } if (!t->hsync && oh && now - h0 != 32 * 8) badlen++;
		if (t->vsync && !ov) { nv++; v0 = now; vpos = now - pic; } if (!t->vsync && ov && now - v0 != 8L * 384 * 8) badlen++;
		oh = t->hsync; ov = t->vsync;
		if (h != oldh) { oldh = h; if (h == 0) {
			if (!first) { lines++; if (nh != 1 || now - line != 3072) bad++; } nh = 0; line = now;
			if (v == 0) { if (!first) { pics++; if (nv != 1 || now - pic != 3072L * 264) bad++; } nv = 0; pic = now; first = false; top = true; }
			else if (first) nh = 0; } }
		return top;
	};
	while (!one()) ;
	s.bad = 0;                               // the first picture began in the middle
	int combos = 0, wrongpos = 0; long hz = -1, vz = -1;
	for (int i = from; i < to; i++) {
		for (int n = rand() % 700000; n > 0; n--) one();
		int ha = i & 15, va = i >> 4 & 15; t->h_adj = ha; t->v_adj = va; t->flip = i >> 8 & 1;
		for (int k = 0; k < 3; k++) while (!one()) ;
		int hs = ha > 7 ? ha - 16 : ha, vs = va > 7 ? va - 16 : va; long hn = hpos / 8 + 2 * hs, vn = vpos / 3072 + vs;   // back to the middle position
		if (hz < 0) { hz = hn; vz = vn; } if (hn != hz || vn != vz) wrongpos++;
		combos++;
	}
	printf("sync %d-%d: %d combinations, %ld lines, %ld pictures, lines or pictures without exactly one sync %ld, syncs of a wrong length %ld, wrong positions %d, middle position h %ld v %ld, picture format errors %d\n", from, to, combos, lines, pics, bad, badlen, wrongpos, hz, vz, s.bad);
	return bad || badlen || wrongpos || s.bad;
}

int main(int argc, char **argv)
{
	setvbuf(stdout, nullptr, _IOLBF, 0);
	if (argc < 3) { puts("see tb.cpp"); return 2; }
	std::string c = argv[1]; Bytes rom = load(argv[2]);
	if (rom.size() != 0x16A700) { printf("ROM image has %zu bytes\n", rom.size()); return 2; }
	init(); std::map<std::string, int> k;
	for (int i = 3; i < argc; i++) { std::string s = argv[i]; auto p = s.find('='); if (p != s.npos) k[s.substr(0, p)] = atoi(s.c_str() + p + 1); }
	if (c == "load") return cmd_load(rom);
	if (c == "run") return cmd_run(rom, atoi(argv[3]), argv[4], k);
	if (c == "script") return cmd_script(rom, atoi(argv[3]), argv[4], argv[5], k);
	if (c == "sync") return cmd_sync(rom, atoi(argv[3]), atoi(argv[4]));
	if (c == "cap") return cmd_cap(rom, argv[3], k);
	return 2;
}
