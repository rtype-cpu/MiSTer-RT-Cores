// Runs the board and writes pictures (colour PROM bytes), memory, sound (s16le, 48 kHz) and the writes of
// the program in the same form as mame_frames.lua.
//   tb rom.bin frames out_prefix [key=value ...]
//   keys: in0..in4, joy btn usejoy (MiSTer controls, or-ed), hadj vadj turn pause, script=<file>, nvin=<file>, nvout=<file>, nopic, noram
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
const long FRAME = (AS_MAME ? 102400 : 264 * 384) * DOTS;
typedef std::vector<unsigned char> bytes;
int main(int argc, char **argv)
{
	if (argc < 4) return 2;
	std::map<std::string, long> o = {{"in0",0xff},{"in1",0xff},{"in2",0xff},{"in3",0xff},{"in4",0xff}};
	std::map<std::string, std::string> s; std::multimap<long, std::pair<std::string,long>> script; std::multimap<double, std::pair<std::string,long>> fine;
	for (int i = 4; i < argc; i++) { std::string a = argv[i]; size_t e = a.find('='); std::string k = a.substr(0, e), v = e == std::string::npos ? "1" : a.substr(e + 1); s[k] = v; o[k] = strtol(v.c_str(), 0, 0); }
	if (s.count("script")) { std::ifstream f(s["script"]); if (!f) { fprintf(stderr, "script\n"); return 2; } std::string line;
		while (std::getline(f, line)) { std::istringstream q(line); double fr; std::string n, val; if (q >> fr >> n >> val) { if (fr == (long)fr) script.insert({(long)fr, {n, strtol(val.c_str(), 0, 0)}}); else fine.insert({fr, {n, strtol(val.c_str(), 0, 0)}}); } } }
	bytes rom(0x8220, 0);
	FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) { fprintf(stderr, "rom\n"); return 2; } fclose(f);
	long frames = atol(argv[2]); std::string p = argv[3];
	auto *t = new Vtop; auto *r = t->rootp;
	// pauses=<seed>: pause goes on and off at random moments. Frames in which the machine stood still are left
	// out of every file and of the script, so that the run can be laid on one without pauses.
	unsigned rnd = o["pauses"]; long flip_at = rnd ? 60 * FRAME : -1, stops = 0, stood = 0, incoin = 0;
	auto dice = [&](long a, long b) { rnd = rnd * 1103515245u + 12345u; return a + (long)((rnd >> 8) % (unsigned long)(b - a)); };
	auto apply = [&]() { t->in0 = o["in0"]; t->in1 = o["in1"]; t->in2 = o["in2"]; t->in3 = o["in3"]; t->in4 = o["in4"]; t->joy = o["joy"] | o["btn"]; t->use_joy = o["usejoy"];
		t->h_adj = o["hadj"] & 15; t->v_adj = o["vadj"] & 15; t->turn = o["turn"]; t->pause = o["pause"]; t->reset = o["reset"]; };
	auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	apply(); t->reset = 1;
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); }
	t->rom_wr = 0;
	if (s.count("nvin")) { bytes n(2048); FILE *g = fopen(s["nvin"].c_str(), "rb"); if (!g || fread(n.data(), 1, 2048, g) != 2048) return 2; fclose(g);
		for (int i = 0; i < 2048; i++) { t->nv_addr = i; t->nv_din = n[i]; t->nv_we = 1; tick(); } t->nv_we = 0; tick(); }
	do { tick(); } while (!t->s_frame);          // MAME starts at the vertical blanking
	t->reset = 0; for (int i = 0; i < 8 * DOTS; i++) tick();
	B(irq) = 0;
	// the same path finder as in mame_frames.lua: script line "frame solve 1" lets it play
	auto step = [&]() -> int {
		auto *m = &B(oram__DOT__mem)[0]; static const int mv[4][4] = {{0,-1,1,0xdf},{0,1,4,0xf7},{1,0,2,0xbf},{-1,0,8,0x7f}};
		int c0 = m[0x6df], r0 = m[0x6e0]; if (!m[0x6c2] || (c0 == 0x15 && r0 == 0x1a)) return 0xff;
		std::vector<int> seen(32 * 32, 0), q{0x15 + 0x1a * 32}; seen[q[0]] = 0xff;
		for (size_t i = 0; i < q.size(); i++) { int c = q[i] & 31, w = q[i] >> 5; if (c == c0 && w == r0) return seen[q[i]];
			for (auto &k : mv) { int a = c - k[0], b = w - k[1]; if (a >= 0 && a < 22 && b >= 0 && b < 27 && !seen[a + b * 32] && !(m[(0x3a3 + b - a * 32) & 0x7ff] & k[2])) { seen[a + b * 32] = k[3]; q.push_back(a + b * 32); } } }
		return 0xff; };
	int last_dir = 0xff; FILE *rec = nullptr;
	const int SZ = 0x1800; bytes img, last, ram(SZ); long pics = 0; bool pic = !o["nopic"];
	FILE *ix = fopen((p + ".idx").c_str(), "w"), *rw = fopen((p + ".raw").c_str(), "wb"), *au = fopen((p + ".s16").c_str(), "wb"), *lg = fopen((p + ".log").c_str(), "w"), *rm = fopen((p + ".ram").c_str(), "wb");
	long fr = 0, clk = 0, start = 0, lhs = -1, lvs = -1, hw = 0, vw = 0; bool phs = 0, pvs = 0, pw = 0; double at = 0; int peak = 0, op = -1, py = -1;
	auto nf = fine.begin(); long on = 0, mv = o["moves"] ? 1000 : 0, moved = 0, early = 0, loose = 0, dots = 0; uint32_t held = 0; unsigned rnd2 = o["moves"];
	auto dice2 = [&](long a, long b) { rnd2 = rnd2 * 1103515245u + 12345u; return a + (long)((rnd2 >> 8) % (unsigned long)(b - a)); };
	std::map<long,long> hp, vp, hl, vl;          // how often: line length, frame length, width of the sync
	while (fr < frames) {
		// "frame.part" in the script: inside of a picture, counted in the time the machine runs
		if (B(run) || !rnd) on++;
		while (nf != fine.end() && fr + (double)on / FRAME >= nf->first) { o[nf->second.first] = nf->second.second; apply(); ++nf; }
		if (o["moves"] && !--mv) { t->h_adj = dice2(0, 16); t->v_adj = dice2(0, 16); moved++; mv = dice2(1, 2 * FRAME); }
		bool ce = t->ce_pix; uint32_t before = t->prom_q | t->hblank << 8 | t->vblank << 9 | t->hsync << 10 | t->vsync << 11; tick(); clk++;
		uint32_t after = t->prom_q | t->hblank << 8 | t->vblank << 9 | t->hsync << 10 | t->vsync << 11;
		if (ce) { if (before != held) early++; dots++; held = after; } else if (after != before) loose++;
		if (clk == flip_at) { bool on = !o["pause"]; o["pause"] = on; t->pause = on; stops += on; incoin += on && ((o["btn"] | o["joy"]) & 0x1e0); flip_at = clk + (on ? dice(FRAME / 9, 40 * FRAME) : dice(FRAME / 7, (o["pgap"] ? o["pgap"] : 90) * FRAME)); }
		if (rnd && t->s_frame && !B(run)) { stood++; continue; }
		if (t->s_wr && !pw) { unsigned a = t->s_a; if (a == 0xa400) fprintf(lg, "%ld psg %04x %02x\n", clk / DOTS / 2, a, t->s_dout); }
		pw = t->s_wr;
		if (t->coin_open != op || t->pay != py) { op = t->coin_open; py = t->pay; fprintf(lg, "%ld out %02x %02x\n", clk / DOTS / 2, op, py); }
		if (clk >= at) { at += 6144.0 / 48 * DOTS; short x = (short)t->audio; if (abs(x) > peak) peak = abs(x); fwrite(&x, 2, 1, au); }
		if (ce) {
			if (t->hsync && !phs) { if (lhs >= 0) hp[(clk - lhs) / DOTS]++; lhs = clk; }
			if (!t->hsync && phs && lhs >= 0) hl[(clk - lhs) / DOTS]++;
			if (t->vsync && !pvs) { if (lvs >= 0) vp[(clk - lvs) / DOTS]++; lvs = clk; }
			if (!t->vsync && pvs && lvs >= 0) vl[(clk - lvs) / DOTS]++;
			phs = t->hsync; pvs = t->vsync;
			if (pic && !t->hblank && !t->vblank) img.push_back(t->prom_q);
		}
		if (clk == start + 1) { auto e = script.equal_range(fr);
			for (auto i = e.first; i != e.second; ++i) { const std::string &n = i->second.first;
				if (n.size() == 4 && n[0] == '5') B(nv_ram__DOT__mem)[strtol(n.c_str(), 0, 16) & 0x7ff] = i->second.second;
				else if (n.size() == 4 && n[0] == '9') B(oram__DOT__mem)[strtol(n.c_str(), 0, 16) & 0x7ff] = i->second.second;
				else o[n] = i->second.second; }
			if (o["solve"] || last_dir != 0xff) { int d = o["solve"] ? step() : 0xff;
				if (d != last_dir) { last_dir = d; if (!rec) rec = fopen((p + ".rec").c_str(), "w"); fprintf(rec, "%ld joy %d\n", fr, d == 0xbf ? 1 : d == 0x7f ? 2 : d == 0xf7 ? 4 : d == 0xdf ? 8 : 0); fflush(rec); if (o["usejoy"]) o["joy"] = (o["joy"] & ~15) | (d == 0xbf ? 1 : d == 0x7f ? 2 : d == 0xf7 ? 4 : d == 0xdf ? 8 : 0); else o["in1"] = d; } }
			apply(); }
		if (t->s_frame) {
			start = clk; on = 0;
			if (pic) { if (fr && img.size() != 256 * 224) fprintf(stderr, "frame %ld: %zu pixels\n", fr, img.size());
				img.resize(256 * 224); if (img != last) { fwrite(img.data(), 1, img.size(), rw); last = img; pics++; } img.clear(); fprintf(ix, "%ld\n", pics - 1); }
			if (!o["noram"]) { memcpy(&ram[0], &B(nv_ram__DOT__mem)[0], 0x800); memcpy(&ram[0x800], &B(vram__DOT__mem)[0], 0x800); memcpy(&ram[0x1000], &B(oram__DOT__mem)[0], 0x800); fwrite(ram.data(), 1, SZ, rm); }
			fprintf(lg, "%ld frame %04lx 00\n", clk / DOTS / 2, fr);
			fr++;
		}
	}
	auto show = [&](const char *n, std::map<long,long> &m) { printf(" %s", n); for (auto &i : m) printf(" %ld (%ldx)", i.first, i.second); };
	if (!hp.empty() && !vp.empty()) { printf("line %.4f kHz, picture %.4f Hz, highest sample %d; dots:", 6144.0 / hp.rbegin()->first, 6.144e6 / vp.rbegin()->first, peak); show("line", hp); show("sync", hl); show("picture", vp); show("picture sync", vl); printf("\n"); }
	printf("dot clock: %ld dots, %ld not the same just before the next edge as just after the last one, %ld changes between edges\n", dots, early, loose);
	if (o["moves"]) printf("%ld position changes\n", moved);
	if (rnd) printf("%ld pauses, %ld of them during a coin press, %ld frames stood still\n", stops, incoin, stood);
	if (s.count("nvout")) { FILE *g = fopen(s["nvout"].c_str(), "wb"); fwrite(&B(nv_ram__DOT__mem)[0], 1, 2048, g); fclose(g); }
	fclose(au); fclose(lg); fclose(ix); fclose(rw); fclose(rm);
}
