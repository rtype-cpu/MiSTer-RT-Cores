// Runs the board like MAME does (sim/mame_frames.lua) and saves the same files.
//   tb rom.bin frames out_prefix [key=value ...]
//   script=<file>  "frame port value", the same file as for MAME     dsw=<n>
//   as=<0|1>       time of each instruction as in MAME (1)            turn=1 hadj= vadj=
//   press=<ms>     coin presses of this length at random moments, every gap=<frames>; the credits are counted
//   coin=<1-3>     the presses go to coin 1, coin 2 or service through coins.sv (script: service), else straight to the board
//   edge=1         the outputs before and after each dot clock
//   nopic=1        no pictures                                        sync=1 check the sync pulses
#include "Vspclforc_board.h"
#include "Vspclforc_board___024root.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <fstream>
#include <map>
#include <random>
#include <sstream>
#include <string>
#include <vector>
#define B(x) r->spclforc_board__DOT__##x
typedef unsigned char u8; typedef long long ll;
int main(int c, char **a) {
	std::map<std::string, std::string> o; for (int i = 4; i < c; i++) { std::string s = a[i]; size_t e = s.find('='); o[s.substr(0, e)] = s.substr(e + 1); }
	auto num = [&](const char *k, int d) { return o.count(k) ? (int)strtol(o[k].c_str(), 0, 0) : d; };
	std::vector<u8> rom(0x9300); FILE *f = fopen(a[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) { printf("no rom\n"); return 1; } fclose(f);
	int frames = atoi(a[2]); std::string out = a[3];
	std::map<int, std::vector<std::pair<std::string, int>>> script;
	if (o.count("script")) { std::ifstream s(o["script"]); std::string l; while (std::getline(s, l)) { std::istringstream q(l); int fr; std::string n, v; if (q >> fr >> n >> v) script[fr].push_back({n, (int)strtol(v.c_str(), 0, 0)}); } }
	auto *t = new Vspclforc_board; auto *r = t->rootp;
	std::map<std::string, int> in{{"in0", 0}, {"in1", 0}, {"in2", 0}, {"svc", 0}, {"dsw", num("dsw", 0)}};
	bool down = 0; const int via = num("coin", 0); auto ports = [&] { t->in0 = in["in0"]; t->in1 = in["in1"]; t->in2 = 0x40 | in["in2"] | (via ? 0 : in["svc"] << 7 | down << 7); if (via) { t->in2 &= 0x7f; t->coin = down << (via - 1) | (in["svc"] | in["in2"] >> 7 & 1) << 2; } t->dsw = in["dsw"]; };
	ports(); t->as_mame = num("as", 1); t->turn = num("turn", 0); t->h_adj = num("hadj", 0) & 15; t->v_adj = num("vadj", 0) & 15; t->pause = 0;
	auto clk = [&] { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	t->reset = 1; for (int i = 0; i < 0x9300; i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; clk(); } t->rom_wr = 0;
	for (int i = 0; i < 5000; i++) clk();
	while (!(B(line_start) && B(v) == 239)) clk();             // MAME starts with the blanking
	clk(); B(irq) = 0;
	const int LATE = t->as_mame ? 21 * 2 * DOT : 0;            // MAME's processor starts a little later
	const int LINE = 384 * DOT; const ll FRAME = 264ll * LINE; const double TICK = 2 * DOT;   // clocks of 3.072 MHz
	bool nopic = num("nopic", 0), chk = num("sync", 0);
	FILE *raw = fopen((out + ".raw").c_str(), "wb"), *idx = fopen((out + ".idx").c_str(), "w"), *lg = fopen((out + ".log").c_str(), "w"), *ram = fopen((out + ".ram").c_str(), "wb"), *snd = fopen((out + ".s16").c_str(), "wb");
	std::vector<unsigned> pic(256 * 224), last; int px = 0, py = 0, pics = 0; ll n = 0, sn = 0; double acc = 0; bool ohb = 1, ovb = 1, ohs = 0, ovs = 0;
	ll hs0 = -1, vs0 = -1; std::map<ll, int> hw, hp, vw, vp;
	std::vector<double> window; double sum = 0; int cnt = 0;
	auto beam = [&](int fr) {                                        // one shown dot
		if (!t->hblank && !t->vblank) { if (px < 256 && py < 224) pic[py * 256 + px] = nopic ? 0 : t->pen << 24 | t->rgb; px++; }
		if (t->hblank && !ohb && !t->vblank) { if (px != 256) printf("line of %d dots\n", px); py++; px = 0; }
		if (t->vblank && !ovb) { if (py != 224) printf("frame %d: %d lines\n", fr, py); py = 0; }
		ohb = t->hblank; ovb = t->vblank;
	};
	// pauses=<seed>: the pause input goes on and off at random moments. The held pictures are left out of all files,
	// so that every file must be the same as without pauses.
	srand(num("pauses", 0)); const bool rp = num("pauses", 0); long np = 0, held = 0;
	auto flip_at = [&]() -> ll { return rp ? rand() % (t->pause ? 15 : 40) ? -1 : rand() % FRAME : -1; };
	// edge=1: the picture put together from what is read just before the clock of ce_pix (as sys/arcade_video.v does)
	// must be the picture read after it, and nothing may change between two dots
	const bool ed = num("edge", 0); std::vector<unsigned> pb(256 * 224), pa; int bx = 0, by = 0; bool bhb = 1, bvb = 1; long dots = 0, wrong = 0, moved = 0, same = 0, differ = 0; ll was = -1;
	auto outs = [&]() -> ll { return (ll)(t->pen) << 32 | (ll)t->rgb << 4 | t->hblank << 3 | t->vblank << 2 | t->hsync << 1 | t->vsync; };
	auto before = [&] {
		if (was >= 0 && outs() != was) { if (B(ce_pix)) wrong++; else moved++; }
		if (!B(ce_pix)) return; dots++;
		if (!t->hblank && !t->vblank) { if (bx < 256 && by < 224) pb[by * 256 + bx] = t->pen << 24 | t->rgb; bx++; }
		if (t->hblank && !bhb && !t->vblank) { if (bx != 256) differ++; by++; bx = 0; }
		if (t->vblank && !bvb) { if (by != 224 && dots > 384 * 270) differ++; by = 0; if (dots > 384 * 270) { if (pb == pic) same++; else differ++; } }
		bhb = t->hblank; bvb = t->vblank; };
	// press=<ms>
	const int ms = num("press", 0), gap = num("gap", 41); std::mt19937 rnd(5); const ll LEN = (ll)(ms * 6144.0 * DOT); ll on = ms ? 400 * FRAME + rnd() % FRAME : -1; long npress = 0, ncoin = 0, cut = 0; int before_cr = 0; std::string lost; ll rd2 = 0;
	auto cr = [&] { int q = B(ram__DOT__mem)[0xc74]; return (q >> 4) * 10 + (q & 15); };
	ll n0 = 0, &nn = n0; auto coins = [&] { 
			if (on >= 0) {
				if (nn == on) { before_cr = cr(); down = 1; ports(); npress++; } if (nn == on + LEN) { down = 0; ports(); }
				if (nn == on + gap * FRAME - 1 - on % FRAME) { int g = cr() - before_cr; if (g != 1) printf("press at %.2f to %.2f: %d credits\n", (double)on / FRAME, (double)(on + LEN) / FRAME, g); ncoin += g; if (g != 1) lost += " " + std::to_string(on / FRAME) + ":" + std::to_string(g); on = nn + 1 + rnd() % FRAME; if (n / FRAME + gap + 2 > frames) on = -1; } }
			nn++; };
	for (int fr = 0; fr < frames; fr++) {
		for (; B(hold); held++) { ll q = flip_at(); if (t->in2 & 0x80) cut++; for (ll k = 0; k < FRAME; k++) { if (k == q) t->pause = !t->pause; if (ms) coins(); t->clk = 0; t->eval(); bool ce = B(ce_pix); if (ed) before(); t->clk = 1; t->eval(); if (ed && ce) was = outs();
			if (B(pdiv) == 1) { beam(fr); ohs = t->hsync; ovs = t->vsync; } } }
		ll q = flip_at();
		for (auto &s : script[fr]) if (s.first[0] == '@') B(ram__DOT__mem)[strtol(s.first.c_str() + 1, 0, 16) & 4095] = s.second; else in[s.first] = s.second; ports();
		for (ll k = 0; k < FRAME; k++, n++) {
			if (n == LATE) t->reset = 0;
			if (k == q) { t->pause = !t->pause; np += t->pause; }
			coins();
			t->clk = 0; t->eval(); bool ce = B(ce_pix); if (ed) before();
			if (B(ce_cpu)) {
				if (B(wr) && ms && o.count("watch")) { int x = B(ca) & 0x1fff; if (x == 0x1c74 || x == 0x1c85 && B(cdo) != B(ram__DOT__mem)[0xc85] || x == 0x1c01 || x == 0x1c59 && B(cdo) != B(ram__DOT__mem)[0xc59]) printf("%.3f %04x <= %02x (was %02x)\n", (double)n / FRAME, x, B(cdo), B(ram__DOT__mem)[x & 4095]); }
				if (B(wr)) { int ad = B(ca), d = B(cdo); const char *kind = 0;
					if (B(io)) { kind = B(io_ext) ? "iow" : "sn"; ad = B(io_ext) ? ad & 255 : ad >> 14; }
					else if ((ad & 0x1e00) == 0x1400) kind = "reg"; else if ((ad & 0x1f80) == 0x1f80) kind = "dma";
					if (kind) fprintf(lg, "%lld %s %04x %02x\n", (ll)(n / TICK), kind, ad, d); }
				else if (B(rd) && !B(io) && (B(ca) & 0x1fff) == 0x1500) { if (ms && n - rd2 > FRAME * 5 / 4) printf("coin switch not read from %.2f to %.2f\n", (double)rd2 / FRAME, (double)n / FRAME); rd2 = n; }
				else if (B(rd) && B(io) && num("reads", 0)) fprintf(lg, "%lld %s %04x %02x\n", (ll)(n / TICK), B(io_ext) ? "ior" : "dr", B(io_ext) ? B(ca) & 255 : B(ca) >> 14, B(cdi)); }
			t->clk = 1; t->eval(); if (ed && ce) was = outs();
			sum += t->audio; cnt++; acc += 48000.0; const double F = 6144000.0 * DOT;
			if (acc >= F) { acc -= F; short s = (short)(sum / cnt); fwrite(&s, 2, 1, snd); sum = 0; cnt = 0; sn++; }
			if (B(pdiv) == 1) {                                         // the dot that ce_pix has just put out
				beam(fr);
				if (chk) {
					if (t->hsync && !ohs) { if (hs0 >= 0) hp[n - hs0]++; hs0 = n; } if (!t->hsync && ohs) hw[n - hs0]++;
					if (t->vsync && !ovs) { if (vs0 >= 0) vp[n - vs0]++; vs0 = n; } if (!t->vsync && ovs) vw[n - vs0]++;
					if ((t->hsync && !t->hblank)) printf("sync in the picture\n");
				}
				ohs = t->hsync; ovs = t->vsync;
			}
		}
		if (pic != last) { if (!nopic) fwrite(pic.data(), 4, pic.size(), raw); last = pic; pics++; }
		fprintf(idx, "%d\n", pics - 1); fprintf(lg, "%lld frame %04x 00\n", (ll)(n / TICK), fr);
		for (int i = 0; i < 4096; i++) fputc((i >= 0x400 && i < 0x600) || i >= 0xf80 ? 0 : B(ram__DOT__mem)[i], ram);
	}
	printf("%d frames, %d pictures\n", frames, pics); if (rp) printf("%ld pauses, %ld pictures held\n", np, held); if (rp) printf("%ld pictures held with a coin switch closed\n", cut);
	if (ed) printf("edge: %ld dots, %ld wrong at ce_pix, %ld changes between dots, pictures before = after %ld, not %ld\n", dots, wrong, moved, same, differ);
	if (ms) printf("press %d ms: %ld presses, %d credits at the end, %ld in time, not one:%s\n", ms, npress, cr(), ncoin, lost.c_str());
	auto show = [&](const char *q, std::map<ll, int> &m) { printf("%s:", q); for (auto &x : m) printf(" %.3f x %d", x.first / (6.144 * DOT), x.second); printf(" us\n"); };
	if (chk) { show("line", hp); show("hsync", hw); show("frame", vp); show("vsync", vw); }
	for (FILE *q : {raw, idx, lg, ram, snd}) fclose(q);
}
