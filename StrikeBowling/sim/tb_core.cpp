// Runs top_core.sv, the core at its real 39.936 MHz.
//
//   tb_core rom.bin pictures out_prefix [key=value ...]
//
// Pictures and sync pulses are read just before the clock edge at which ce_pix is high, as arcade_video does.
// Everything of the program is counted in clocks and pictures without the paused ones, so that a run with
// pauses can be compared with one without: prefix.log (clock, address, value of every write), prefix.pic (hash
// of every picture), prefix.pau (pictures that were shown while paused), prefix.s16 (48 kHz), and a hash of the
// sound at every single clock.
//   script=<file>  lines "picture in0|in1|x|y value" at the board's inputs
//   ev=<file>      lines "seconds joy|stick|mouse values" at the core's controls
//   pauses=<file>  lines "clock length", clocks since the start, paused ones included
//   noise=1        while paused somebody moves mouse and stick
//   adj=<file>     lines "clock h v": H and V Position change
//   dsw0 dsw1 flip wide hadj vadj; freeze=n: every n-th picture is drawn with the processor stopped (as tb does)
//   raw=1          writes all pictures: prefix.raw (and prefix.araw from arcade_video)
#include "Vtop_core.h"
#include "Vtop_core___024root.h"
#include <cstdio>
#include <cstdlib>
#include <cstdint>
#include <cstring>
#include <fstream>
#include <map>
#include <sstream>
#include <string>
#include <vector>
#include <sys/wait.h>
#include <unistd.h>
typedef std::vector<unsigned char> Img;
static uint64_t fnv(uint64_t h, uint64_t x) { return (h ^ x) * 1099511628211ull; }
static uint64_t hash(const Img &p) { uint64_t h = 14695981039346656037ull; for (unsigned char c : p) h = fnv(h, c); return h; }
struct Sync {     // lengths and distances of one sync signal, in pixels
	const char *n; bool old = false; long rise = -1; std::map<long, long> len, dist; long count = 0;
	void see(bool s, long t) {
		if (s && !old) { if (rise >= 0) dist[t - rise]++; rise = t; count++; }
		if (!s && old && rise >= 0) len[t - rise]++;
		old = s;
	}
	void say() { printf("%s: %ld pulses, length", n, count); for (auto &i : len) printf(" %ldx%ld", i.first, i.second); printf(", distance"); for (auto &i : dist) printf(" %ldx%ld", i.first, i.second); puts(""); }
};
int main(int argc, char **argv) {
	std::map<std::string, long> o = {{"dsw0",0},{"dsw1",1},{"flip",0},{"wide",0},{"hadj",0},{"vadj",0},{"freeze",0},{"raw",0},{"noise",0}};
	std::multimap<long, std::pair<std::string, long>> script; struct Ev { double t; std::string k; int a, b, c; }; std::vector<Ev> ev; struct Two { long c; int a, b; }; std::vector<Two> pau, adj;
	bool direct = false; std::string line;
	for (int i = 4; i < argc; i++) {
		std::string a = argv[i]; size_t e = a.find('='); std::string k = a.substr(0, e), v = a.substr(e + 1);
		std::ifstream f(v);
		if (k == "script") { direct = true; long n, x; std::string s; while (f >> n >> s >> x) script.insert({n, {s, x}}); }
		else if (k == "ev") while (std::getline(f, line)) { Ev q{0, "", 0, 0, 0}; std::istringstream s(line); if (s >> q.t >> q.k) { s >> q.a >> q.b >> q.c; ev.push_back(q); } }
		else if (k == "pauses") { long c, l; while (f >> c >> l) pau.push_back({c, (int)l, 0}); }
		else if (k == "adj") { Two q; while (f >> q.c >> q.a >> q.b) adj.push_back(q); }
		else o[k] = strtol(v.c_str(), 0, 0);
	}
	std::vector<unsigned char> rom(0x6000, 0); FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != 0x6000) { fprintf(stderr, "no ROM image\n"); return 2; } fclose(f);
	long pictures = atol(argv[2]); std::string p = argv[3]; auto file = [&](const char *e) { return fopen((p + e).c_str(), "wb"); };
	auto *t = new Vtop_core; auto *r = t->rootp; auto tick = [&] { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	t->reset = 1; t->direct = direct; t->dsw0 = o["dsw0"]; t->dsw1 = o["dsw1"]; t->osd_flip = o["flip"]; t->wide = o["wide"]; t->h_adj = o["hadj"] & 15; t->v_adj = o["vadj"] & 15;
	for (int i = 0; i < 0x6000; i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); }
	t->rom_wr = 0; t->reset = 0;
	FILE *log = file(".log"), *pic = file(".pic"), *ppau = file(".pau"), *au = file(".s16"), *raw = o["raw"] ? file(".raw") : nullptr, *araw = o["raw"] ? file(".araw") : nullptr;
	Img img, aimg; long clk = 0, run = 0, n = 0, pix = 0, w = 0, lines = 0, width = 0, paused_clk = 0, resets = 0, npau = 0; bool ovb = t->vblank, ohb = true, ade = false, avs = false, opa = false, touched = false, base_vb = false; uint64_t sh = 14695981039346656037ull;
	long apix = 0, coll = 0, collread = 0, plane_wr = 0, badsize = 0; bool lastcoll = false, frozen = false; size_t ie = 0, ip = 0, ia = 0; int joy = 0, stick = 0, mb = 0; unsigned rnd = 12345; long freeze = o["freeze"];
	std::map<long, long> aw; long awn = 0;
	Sync hs{"hsync"}, vs{"vsync"}, ahs{"arcade_video hsync"}, avsy{"arcade_video vsync"};
	auto &B_a = r->top_core__DOT__board__DOT__a; auto &B_d = r->top_core__DOT__board__DOT__cpu_do; auto &B_io = r->top_core__DOT__board__DOT__io_wr; auto &B_mem = r->top_core__DOT__board__DOT__mem_wr; auto &B_ay = r->top_core__DOT__board__DOT__ay_sel; auto &B_vs = r->top_core__DOT__board__DOT__vram_sel;
	auto &B_h = r->top_core__DOT__board__DOT__h; auto &B_vf = r->top_core__DOT__board__DOT__vf; auto &B_hf = r->top_core__DOT__board__DOT__hf; auto &B_rs = r->top_core__DOT__board__DOT__cpu_reset;
	auto mouse = [&](int a, int b, int m) { t->mouse = (~t->mouse & (1 << 24)) | (b & 255) << 16 | (a & 255) << 8 | (b < 0) << 5 | (a < 0) << 4 | m; };
	while (n < pictures) {
		// what the next clock edge will see
		if (t->ce_pix) {
			if (!frozen) { hs.see(t->hsync, pix); vs.see(t->vsync, pix); pix++; }
			if (!t->hblank && !t->vblank) { img.push_back(t->rgb >> 16); img.push_back(t->rgb >> 8); img.push_back(t->rgb); w++; }
			if (t->hblank && !ohb && !t->vblank) { if (lines && w != width) badsize++; width = w; w = 0; lines++; }
			if (t->vblank && !ovb) {
				if (n >= 0 && lines == 224 && (width == 240 || width == 256)) {
					if (freeze && !frozen) ; else if (raw) fwrite(img.data(), 1, img.size(), raw);
					fprintf(touched ? ppau : pic, "%ld %016lx\n", n, hash(img));
				} else if (n > 0) badsize++;
				if (frozen) { fflush(raw); _exit(0); }
				if (touched) npau++; else n++;
				img.clear(); w = lines = 0; touched = t->paused;
				auto q = script.equal_range(n); for (auto i = q.first; i != q.second; ++i) { auto &s = i->second.first; int x = i->second.second; if (s == "in0") t->in0_d = x; else if (s == "in1") t->in1_d = x; else if (s == "x") t->x_d = x; else if (s == "y") t->y_d = x; }
				if (freeze && n < pictures && n % freeze == 0) { fflush(nullptr); int c = fork(); if (!c) { frozen = true; t->freeze = 1; } else waitpid(c, nullptr, 0); }
			}
			ovb = t->vblank; ohb = t->hblank;
		}
		if (t->a_ce && !frozen) {
			ahs.see(t->a_hs, apix); avsy.see(t->a_vs, apix); apix++;
			if (t->a_de) { aimg.push_back(t->a_rgb >> 16); aimg.push_back(t->a_rgb >> 8); aimg.push_back(t->a_rgb); awn++; }
			if (!t->a_de && ade) { aw[awn]++; awn = 0; }
			if (t->a_vs && !avs) { if (araw) { long s = aimg.size(); fwrite(&s, sizeof s, 1, araw); fwrite(aimg.data(), 1, s, araw); } aimg.clear(); }
			ade = t->a_de; avs = t->a_vs;
		}
		if (t->paused) { touched = true; paused_clk++; if (!opa && lines == 0 && w == 0) ; }
		opa = t->paused;
		// inputs for this edge
		if (!frozen) {
			while (ia < adj.size() && clk >= adj[ia].c) { t->h_adj = adj[ia].a & 15; t->v_adj = adj[ia].b & 15; ia++; }
			while (ip < pau.size() && clk >= pau[ip].c + pau[ip].a) ip++;
			bool ask = ip < pau.size() && clk >= pau[ip].c; t->pause_ask = ask;
			if (!t->paused) while (ie < ev.size() && run >= ev[ie].t * 39936000.0) { Ev &q = ev[ie++]; if (q.k == "joy") joy = q.a; else if (q.k == "stick") stick = (q.b & 255) << 8 | (q.a & 255); else if (q.k == "mouse") { mouse(q.a, q.b, q.c); mb = q.c; } }
			t->joy = joy; t->stick = stick;
			if (o["noise"] && t->paused && ask) { t->stick = 0x607f; t->joy = joy ^ 9; if (clk % 200000 == 0) { rnd = rnd * 1103515245 + 12345; mouse((rnd >> 16) % 200 - 100, (rnd >> 8) % 200 - 100, 0); } }
			if (!t->paused) { run++; sh = fnv(sh, t->audio); if (run % 832 == 0) { short s = t->audio * 32; fwrite(&s, 2, 1, au); } }
		}
		if (!frozen) {      // memory for the picture: written and read at the same place in the same clock?
			bool c = false; if (B_mem && B_vs) { plane_wr++; c = (B_a & 0x1fff) == (B_vf << 5 | B_hf); }
			coll += c; if (lastcoll && t->ce_pix && (B_h & 7) == 7) collread++; lastcoll = c;
			if (B_io && (B_a & 255)) fprintf(log, "%ld %04x %02x\n", run, B_a & 255, B_d);
			if (B_mem) fprintf(log, "%ld %04x %02x\n", run, B_a, B_d);
			static bool ors = false; if (B_rs && !ors) resets++; ors = B_rs;
		}
		tick(); clk++;
	}
	printf("%s: pictures %ld, while paused %ld, clocks %ld, paused %ld, program resets %ld, wrong picture sizes %ld, sound hash %016lx\n", p.c_str(), n, npau, clk, paused_clk, resets, badsize, sh);
	hs.say(); vs.say(); if (apix) { ahs.say(); avsy.say(); printf("arcade_video line widths"); for (auto &i : aw) printf(" %ldx%ld", i.first, i.second); puts(""); }
	printf("screen memory: %ld writes, %ld in the clock of a read at the same address, %ld of these reads were shown\n", plane_wr, coll, collread);
	for (FILE *q : {log, pic, ppau, au, raw, araw}) if (q) fclose(q);
	return 0;
}
