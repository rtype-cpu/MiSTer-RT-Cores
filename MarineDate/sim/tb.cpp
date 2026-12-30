// Runs the board and writes pictures and register writes in the same form as mame_frames.lua.
//   tb rom.bin frames out_prefix [key=value ...]
//   keys: mame fast turn dsw1 dsw2 sys p1x p1y p2x p2y joy joy1 ana ana1 usejoy (switches to the MiSTer controls)
//         stick ball hadj vadj pause reset pics=0/1 every=n (pictures of every nth frame) script=<file>
//         pauses=n (n random pauses: the logs only count the time the game runs) hvrand=n (a new H/V Position and Shorter Picture about every n clocks)
//         shorter=0-2 (not 0 needs fast=0)
//         coins=1 (every coin button, many lengths; with pauses=n also through pauses)
// script lines: "frame name value"; the name mouse is one movement packet: dx,dy as (dx & 255) | (dy & 255) << 8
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
#include <random>
#define B(x) r->top__DOT__board__DOT__##x
int main(int argc, char **argv)
{
	if (argc < 4) return 2;
	std::map<std::string, long> o = {{"dsw2",0x18},{"pics",1},{"every",1},{"fast",1}};
	std::multimap<long, std::pair<std::string,long>> script;
	for (int i = 4; i < argc; i++) {
		std::string a = argv[i]; size_t e = a.find('='); std::string k = a.substr(0, e), v = a.substr(e + 1);
		if (k == "script") {
			std::ifstream f(v); if (!f) { fprintf(stderr, "script\n"); return 2; } std::string line;
			while (std::getline(f, line)) { std::istringstream s(line); long fr; std::string n, val;
				if (s >> fr >> n >> val) script.insert({fr, {n, strtol(val.c_str(), 0, 0)}}); }
		} else o[k] = strtol(v.c_str(), 0, 0);
	}
	std::vector<unsigned char> rom(0x8080, 0);
	FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) { fprintf(stderr, "rom\n"); return 2; } fclose(f);
	long frames = atol(argv[2]); std::string p = argv[3]; const bool pc = o["pics"]; const long every = o["every"], cpu = o["fast"] ? 8 : 16;
	auto *t = new Vtop; auto *r = t->rootp;
	auto apply = [&]() { t->mame = o["mame"]; t->turn = o["turn"]; t->round = o["round"]; t->fast = o["fast"]; t->dsw1 = o["dsw1"]; t->dsw2 = o["dsw2"]; t->sys = o["sys"];
		t->ball = (o["p1x"] & 255) | (o["p2x"] & 255) << 8 | (o["p1y"] & 255) << 16 | (unsigned)(o["p2y"] & 255) << 24;
		t->joy_0 = o["joy"]; t->joy_1 = o["joy1"]; t->ana_0 = o["ana"]; t->ana_1 = o["ana1"]; t->use_joy = o["usejoy"]; t->stick_speed = o["stick"]; t->ball_speed = o["ball"];
		t->h_adj = o["hadj"] & 15; t->v_adj = o["vadj"] & 15; t->shorter = o["shorter"]; t->pause = o["pause"]; t->reset = o["reset"]; };
	auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	apply(); t->reset = 1;
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); }
	t->rom_wr = 0;
	do { tick(); } while (!B(frame));       // MAME starts at the vertical blanking
	t->reset = o["reset"];
	FILE *lg = fopen((p + ".log").c_str(), "w"), *ix = fopen((p + ".idx").c_str(), "w"), *rw = fopen((p + ".raw").c_str(), "wb"), *rm = fopen((p + ".ram").c_str(), "wb");
	std::vector<unsigned char> img, last; long fr = 0, clk = 0, pics = 0, lhs = 0, lvs = 0, hp = 0, vp = 0; bool phs = 0, pvs = 0, pio = 0;
	std::map<std::pair<long,long>, long> sync;
	std::mt19937 rnd(o["seed"] + 1); long wall = 0, pdone = 0, pnext = 2000000, hdone = 0, hnext = 1000, moving = 0, badpix = 0, badimg = 0, stood = 0, inpress = 0; const long rate = 2496750L * cpu;
	std::vector<unsigned> ref, refdone, pre, post; bool edge = 0, iv = 1, ov = 1, oh = 1, os = 0, ovs = 0; long outs = 0, t_h = -1, t_s = -1, t_v = -1, t_p = -1; std::map<long, long> wact, whs, wvs, wln; unsigned lrgb = 0; int lsy = 0;
	struct Press { long len, gap; int bit; }; std::vector<Press> pr; size_t pi = 0; long pt = 0; bool down = 0; int cgood = 0, cbad = 0;
	if (o["coins"]) for (int b : {128, 256, 512}) for (double l : {.02, .1, .5, 2.0}) for (int k = 0; k < (l < .05 ? 40 : l < .2 ? 10 : 2); k++) pr.push_back({long(l * rate), long(.2 * rate) + long(rnd() % (rate / 60)), b});
	pt = rate;
	while (fr < frames) {
		tick(); wall++;
		// the picture before each pixel edge (img) and after it (img2) must be the same, and stand still in between
		int sy = t->hblank | t->vblank << 1 | t->hsync << 2 | t->vsync << 3;
		if (!edge && wall > 8 && (t->rgb != lrgb || sy != lsy)) badpix++;
		lrgb = t->rgb; lsy = sy;
		if (edge && !t->hblank && !t->vblank) post.push_back(t->rgb);
		edge = t->ce_pix;
		if (B(ce) && !B(o_hb) && !B(o_vb)) ref.push_back(B(o_rgb));
		if (B(o_vb) && !iv) { refdone = ref; ref.clear(); } iv = B(o_vb);
		if (t->ce_pix && !t->hblank && !t->vblank) pre.push_back(t->rgb);
		if (t->vblank && !ov) { if (outs++ > 0 && (pre != refdone || post != refdone || pre.size() != 256 * 224)) badimg++; pre.clear(); post.clear(); } ov = t->vblank;
		if (!t->hblank && oh) t_h = wall; if (t->hblank && !oh && t_h > 0 && !t->vblank) wact[(wall - t_h) * 16 / (2 * cpu)]++; oh = t->hblank;
		if (t->hsync && !os) { if (t_p > 0 && !o["hvrand"]) wln[wall - t_p]++; t_p = t_s = wall; } if (!t->hsync && os && t_s > 0) whs[wall - t_s]++; os = t->hsync;
		if (t->vsync && !ovs) t_v = wall; if (!t->vsync && ovs && t_v > 0) wvs[wall - t_v]++; ovs = t->vsync;
		if ((t->hsync && !t->hblank) || (t->vsync && !t->vblank)) moving++;
		if (o["pauses"] && wall >= pnext) {
			if (o["pause"]) { o["pause"] = 0; pnext = wall + rnd() % (rate / 4); }
			else if (pdone < o["pauses"]) { o["pause"] = 1; pdone++; inpress += down || (o["joy"] & 0x380) || (o["sys"] & 7); pnext = wall + 1 + rnd() % (rate / 6); }
			else pnext = 1L << 60;
			t->pause = o["pause"]; }
		if (o["hvrand"] && wall >= hnext) { o["hadj"] = rnd() & 15; o["vadj"] = rnd() & 15; o["shorter"] = o["fast"] ? 0 : rnd() & 3; t->shorter = o["shorter"]; t->h_adj = o["hadj"]; t->v_adj = o["vadj"]; hdone++; hnext = wall + 1 + rnd() % (2 * o["hvrand"]); }
		if (o["coins"] && wall >= pt && pi < pr.size()) {
			if (!down) { if (o["pauses"] == 0 || pr[pi].len > rate / 3) { B(ram__DOT__mem)[0x316] = 0; o["joy"] = pr[pi].bit; down = 1; pt = wall + pr[pi].len; } else pi++; }
			else if (o["joy"]) { o["joy"] = 0; pt = wall + pr[pi].gap + (o["pauses"] ? rate / 4 : 0); }
			else { int c = B(ram__DOT__mem)[0x316]; if (c == 1) cgood++; else { cbad++; printf("coin bit %d, %.3f s: %d credits\n", pr[pi].bit, (double)pr[pi].len / rate, c); } down = 0; pi++; }
			t->joy_0 = o["joy"]; }
		if (t->rootp->top__DOT__paused) { stood++; continue; }
		clk++;
		if (B(io_wr) && !pio && (B(a) & 15) != 14) fprintf(lg, "%ld out %x %02x\n", clk / cpu, B(a) & 15, B(dout));
		pio = B(io_wr);
		if (t->ce_pix) {
			if (o["pauses"] || o["hvrand"]) {} else if (t->hsync && !phs) { hp = clk - lhs; lhs = clk; }
			if (t->vsync && !pvs) { vp = clk - lvs; lvs = clk; if (fr > 2) sync[{hp, vp}]++; }
			phs = t->hsync; pvs = t->vsync;
		}
		if (B(ce) && !B(o_hb) && !B(o_vb) && pc && fr % every == 0) { unsigned c = B(o_rgb); img.push_back(c); img.push_back(c >> 8); img.push_back(c >> 16); img.push_back(0); }
		if (B(frame)) {
			if (fr % every == 0) {
				if (pc && img.size() != 256 * 224 * 4) fprintf(stderr, "frame %ld: %zu pixels\n", fr, img.size() / 4);
				if (pc && img != last) { fwrite(img.data(), 1, img.size(), rw); last = img; pics++; }
			}
			img.clear();
			fprintf(ix, "%ld\n", pics - 1); fprintf(lg, "%ld frame %lx 00\n", clk / cpu, fr);
			fwrite(&B(ram__DOT__mem)[0], 1, 1024, rm); fwrite(&B(video__DOT__vram__DOT__mem)[0], 1, 1024, rm);
			if (fr % 60 == 0) { fflush(ix); fflush(rw); fflush(rm); fflush(lg); }
			fr++;
			t->mouse = t->mouse & 0x1000000;
			auto e = script.equal_range(fr); for (auto i = e.first; i != e.second; ++i) {
				if (i->second.first == "mouse") { long m = i->second.second, x = m & 255, y = m >> 8 & 255; t->mouse = (y << 16) | (x << 8) | (y & 128 ? 32 : 0) | (x & 128 ? 16 : 0) | (~t->mouse & 0x1000000); }
				else if (i->second.first.substr(0, 4) == "ram_") B(ram__DOT__mem)[strtol(i->second.first.c_str() + 4, 0, 16)] = i->second.second;
				else o[i->second.first] = i->second.second; }
			apply();
		}
	}
	for (auto &s : sync) printf("line %.4f kHz, picture %.4f Hz, %.3f lines: %ld pictures\n", 2496.75 * cpu / s.first.first, 2496750.0 * cpu / s.first.second, (double)s.first.second / s.first.first, s.second);
	printf("changes between the pixel edges %ld, pictures put out %ld, not the board's picture (before or after the edge) %ld, sync outside the blanking %ld\n", badpix, outs, badimg, moving);
	auto show = [](const char *n, std::map<long, long> &m) { printf("%s:", n); for (auto &e : m) printf(" %ld clocks x %ld", e.first, e.second); printf("\n"); };
	show("picture part of a line", wact); show("line pulse", whs); show("picture pulse", wvs); if (!o["hvrand"]) show("line", wln);
	if (o["pauses"]) printf("%ld pauses, %ld of them during a coin press, game stood %.1f s\n", pdone, inpress, (double)stood / rate);
	if (o["hvrand"]) printf("%ld changes of the H/V Position and size\n", hdone);
	if (o["coins"]) printf("coin presses with one credit %d, others %d\n", cgood, cbad);
	fclose(lg); fclose(ix); fclose(rw); fclose(rm);
}
