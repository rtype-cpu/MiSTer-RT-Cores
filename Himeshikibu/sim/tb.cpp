// Runs the board and writes pictures (PPM), sound (s16le at 48 kHz), memory and
// a log of the program's writes to the sound chips.
//
//   tb rom.bin frames out_prefix [key=value ...]
//   keys: p1 p2 sys dsw1 dsw2 (input ports) turn pause reset hadj vadj
//         first every (pictures and memory)  load=1 (sprites through the memory controller)
//         trace=<file> opcode fetches per picture, and memory writes in pictures wfirst to wlast
//         script=<file> lines "frame name value"   log=<file>
//         joy=1 the inputs come from the pads, joy0 joy1 (as in rtl/controls.sv)
//         rpause=<seed> pauses at random moments, 1 to 20 pictures long and one of 700; pictures are counted
//                without them, so everything has to come out as without pauses
//         edge=1 the script and the memory dumps work just before the place where a pause begins, not at the blanking
//         rcoin=<clocks> coin presses of that length at random moments from picture 120 on (with joy=1), 1 in every_coin
//                pictures, also in pauses; which=0 coin 1, 1 coin 2, 2 service
//         credit=<address> counts the credits given (bcd=1: decimal digits)
//         watch=<address> the values written there, one a line, in <out_prefix>.watch
//         check=<file> what happened in each picture: interrupts asked for and taken, restarts, loudest sound
//         states=<file> pictures from memory dumps with the CPUs stopped: each is
//                8000-BFFF, then port 06, vertical scroll, horizontal scroll high, low
#include "Vtop.h"
#include "Vtop___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <fstream>
#include <map>
#include <sstream>
#include <string>
#include <vector>
#define B(x) r->top__DOT__board__DOT__##x

static CData &ram(Vtop___024root *r, int a)            // the program's memory from 8000
{
	if (a < 0x2000) return B(work_ram__DOT__mem)[a];
	if (a < 0x2800) { a -= 0x2000; int w = a >> 2; switch (a & 3) {
		case 0: return r->top__DOT__board__DOT__objram__BRA__0__KET____DOT__ram__DOT__mem[w]; case 1: return r->top__DOT__board__DOT__objram__BRA__1__KET____DOT__ram__DOT__mem[w];
		case 2: return r->top__DOT__board__DOT__objram__BRA__2__KET____DOT__ram__DOT__mem[w]; default: return r->top__DOT__board__DOT__objram__BRA__3__KET____DOT__ram__DOT__mem[w]; } }
	if (a < 0x3000) { a -= 0x2800; return a & 1 ? r->top__DOT__board__DOT__wordram__BRA__1__KET____DOT__pal__DOT__mem[a >> 1] : r->top__DOT__board__DOT__wordram__BRA__0__KET____DOT__pal__DOT__mem[a >> 1]; }
	a -= 0x3000; return a & 1 ? r->top__DOT__board__DOT__wordram__BRA__1__KET____DOT__map__DOT__mem[a >> 1] : r->top__DOT__board__DOT__wordram__BRA__0__KET____DOT__map__DOT__mem[a >> 1];
}
int main(int argc, char **argv)
{
	if (argc < 4) return 2;
	std::map<std::string, long> o = {{"p1",255},{"p2",255},{"sys",255},{"dsw1",0xfe},{"dsw2",0xff},{"turn",0},{"pause",0},{"reset",0},{"hadj",0},{"vadj",0},{"first",0},{"every",60},{"wfirst",0},{"wlast",0},{"load",0},{"watch",0},{"rpause",0},{"rcoin",0},{"which",0},{"edge",0},{"credit",0},{"bcd",0},{"from",120},{"every_coin",45},{"joy",0},{"joy0",0},{"joy1",0}};
	std::multimap<long, std::pair<std::string,long>> script; FILE *log = nullptr, *trace = nullptr, *check = nullptr; std::string states;
	for (int i = 4; i < argc; i++) {
		std::string a = argv[i]; size_t e = a.find('='); std::string k = a.substr(0, e), v = a.substr(e + 1);
		if (k == "script") { std::ifstream f(v); std::string l; while (std::getline(f, l)) { std::istringstream s(l); long fr; std::string n, x; if (s >> fr >> n >> x) script.insert({fr, {n, strtol(x.c_str(), 0, 0)}}); } }
		else if (k == "log") log = fopen(v.c_str(), "w");
		else if (k == "trace") trace = fopen(v.c_str(), "w");
		else if (k == "check") check = fopen(v.c_str(), "w");
		else if (k == "states") states = v;
		else o[k] = strtol(v.c_str(), 0, 0);
	}
	std::vector<unsigned char> rom(0xe0000); FILE *f = fopen(argv[1], "rb");
	if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) { fprintf(stderr, "rom?\n"); return 2; } fclose(f);
	long frames = atol(argv[2]); std::string prefix = argv[3];
	auto *t = new Vtop; auto *r = t->rootp;
	auto apply = [&]() { t->in_p1 = o["p1"]; t->in_p2 = o["p2"]; t->in_sys = o["sys"]; t->dsw1 = o["dsw1"]; t->dsw2 = o["dsw2"]; t->turn = o["turn"]; t->pause = o["pause"]; t->reset = o["reset"]; t->use_joy = o["joy"]; t->joy_0 = o["joy0"]; t->joy_1 = o["joy1"]; t->h_adj = o["hadj"] & 15; t->v_adj = o["vadj"] & 15; };
	bool idle = false;
	auto tick = [&]() {
		t->clk = 0; t->mcpu_clk = 0; t->scpu_clk = 0; t->fm_clk = 0; t->eval();
		bool m = t->mcpu_go && !idle, s = t->scpu_go && !idle, y = t->fm_go && !idle;
		t->clk = 1; t->mcpu_clk = m; t->scpu_clk = s; t->fm_clk = y; t->eval();
	};
	apply(); t->reset = 1;
	while (!r->top__DOT__sprite_rom__DOT__ready) tick();
	for (size_t i = 0; i < rom.size(); i++) {
		if (!o["load"] && i >= 0x40000) { size_t j = i - 0x40000; bool hi = j >> 16 & 1; auto &w = r->top__DOT__chip__DOT__mem[(j >> 17 << 16) | (j & 0xffff)]; w = hi ? (w & 0xff) | rom[i] << 8 : (w & 0xff00) | rom[i]; continue; }
		t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); t->rom_wr = 0;
		if (o["load"]) do tick(); while (r->top__DOT__sprite_rom__DOT__busy);
	}
	for (int i = 0; i < 300; i++) tick();
	// MAME starts the processors as the vertical blanking begins. The reset takes 4 lines.
	while (!(B(v) == 187 && B(h) == 383 && t->ce_pix)) tick();
	std::vector<unsigned char> st; size_t state = 0;
	if (states.size()) { std::ifstream s(states, std::ios::binary); st.assign(std::istreambuf_iterator<char>(s), {}); frames = st.size() / 0x4004 + 1; o["every"] = 1; }
	auto put = [&]() {
		if (state + 1 >= (size_t)frames) return;
		unsigned char *p = &st[state++ * 0x4004];
		for (int i = 0; i < 0x4000; i++) ram(r, i) = p[i];
	};
	{ auto q = script.equal_range(0); for (auto i = q.first; i != q.second; ++i) o[i->second.first] = i->second.second; }
	if (st.empty()) apply(); else { idle = true; put(); }
	FILE *au = fopen((prefix + ".s16").c_str(), "wb");
	std::vector<unsigned char> img; long fr = st.empty() ? -1 : 0, clk = 0, late = 0, lh = 0, lv = 0, ph = 0, pv = 0, n = 0; double due = 0; bool hs = 0, vs = 0, vb = 1, hb = 1, sw = 0;
	FILE *watch = o["watch"] ? fopen((prefix + ".watch").c_str(), "w") : nullptr; bool ww = 0;
	enum { M_ASK, M_LOST, M_ACK, M_38, M_0, N_ASK, N_66, S_ASK, S_ACK, S_38, S_0, LO, HI, KINDS }; long c[KINDS] = {}; bool cf = 1, cs = 1, ci = 1, cj = 1, cy = 1, cv = 1; int ov = 0;
	// random pauses and coins; the outputs may only change with ce_pix
	unsigned long rs = o["rpause"] * 7919 + o["rcoin"] + 12345; auto rnd = [&](unsigned long m) { rs = rs * 6364136223846793005ul + 1442695040888963407ul; return (rs >> 33) % m; };
	const long PIC = 384 * 264 * 8; long p_at = o["rpause"] ? 60 * PIC + rnd(20 * PIC) : -1, p_end = -1, pauses = 0, halted = 0, changed = 0, between = 0; bool stopped = 0;
	long c_at = o["rcoin"] ? o["from"] * PIC + rnd(PIC * o["every_coin"]) : -1, c_end = -1, presses = 0, credits = 0, queued = 0, had = 0, in_pause = 0; std::vector<unsigned char> still, kept;
	int reg = 0; long fetches = 0; bool m1 = 1; unsigned pc = 0;
	while (fr < frames) {
		if (st.size()) { unsigned char *p = &st[(state - 1) * 0x4004 + 0x4000]; B(ctrl) = p[0]; B(scroll_y) = p[1]; B(scroll_x1) = p[2]; B(scroll_x0) = p[3]; }
		bool ce = t->ce_pix; unsigned long was = (unsigned long)t->rgb << 4 | t->hblank << 3 | t->vblank << 2 | t->hsync << 1 | t->vsync;
		if (clk == p_at) { o["pause"] = t->pause = 1; pauses++; queued = 0; p_end = clk + (pauses == 30 ? 700 * PIC : 1 + rnd(20 * PIC)); }
		if (clk == p_end) { o["pause"] = t->pause = 0; p_at = clk + 1 + rnd(20 * PIC); }
		if (clk == c_at) {
			if (fr > frames - 90) ; else if (B(halt) && queued >= 5) c_at = clk + PIC * 4;        // the core remembers 7
			else {
				presses++; in_pause += B(halt); queued += B(halt); c_end = clk + o["rcoin"];
				if (o["which"] == 1) o["joy1"] = t->joy_1 = 0x200; else o["joy0"] = t->joy_0 = o["which"] ? 0x400 : 0x200;
			}
		}
		if (clk == c_end) { o["joy0"] = o["joy1"] = t->joy_0 = t->joy_1 = 0; c_at = clk + PIC / 8 + rnd(PIC * o["every_coin"]); }
		tick(); clk++;
		if (!ce && was != ((unsigned long)t->rgb << 4 | t->hblank << 3 | t->vblank << 2 | t->hsync << 1 | t->vsync)) between++;
		if (clk >= due) { short s = t->audio; fwrite(&s, 2, 1, au); if (s < c[LO]) c[LO] = s; if (s > c[HI]) c[HI] = s; due += 48e6 / 48000; }
		if (trace) {                                    // opcode fetches, for the refresh register
			if (!B(m_m1_n) && m1) { fetches++; pc = B(ma); }
			m1 = B(m_m1_n);
			if (fr >= o["wfirst"] && fr < o["wlast"] && B(bus_wr)) fprintf(trace, "%.6f w %04x %02x\n", clk / 48e6, B(ma), B(mdo));
		}
		if (check) {
			bool x = B(m_m1_n), y = B(s_m1_n), i = B(m_iorq_n) | x, j = B(s_iorq_n) | y, q = B(ym_irq_n), b = B(m_int);
			if (b && !cv) c[M_ASK]++;
			cv = b;
			if (B(v) == 192 && ov == 191 && b) c[M_LOST]++;      // the one before is still waiting
			ov = B(v);
			if (!x && cf && i) { if (B(ma) == 0x38) c[M_38]++; else if (!B(ma)) c[M_0]++; }
			if (!y && cs && j) { if (B(sa) == 0x66) c[N_66]++; else if (B(sa) == 0x38) c[S_38]++; else if (!B(sa)) c[S_0]++; }
			if (!i && ci) c[M_ACK]++;
			if (!j && cj) c[S_ACK]++;
			if (!q && cy) c[S_ASK]++;
			if (B(io_wr) && (B(ma) & 255) == 11) c[N_ASK]++;
			cf = x; cs = y; ci = i; cj = j; cy = q;
		}
		late += r->top__DOT__board__DOT__video__DOT__late;
		if (watch) { bool w = B(bus_wr) && B(ma) == o["watch"]; if (w && !ww) fprintf(watch, "%02x\n", B(mdo)); ww = w; }
		if (log) {
			if (B(io_wr) && ((B(ma) & 255) < 8 || (B(ma) & 255) == 11)) fprintf(log, "%.6f %ld %d %02x %02x\n", clk / 48e6, fr, B(v), B(ma) & 255, B(mdo));
			bool w = !B(ym_n) && !B(s_wr_n);
			if (w && !sw) { if (B(sa) & 1) fprintf(log, "%.6f ym %02x %02x\n", clk / 48e6, reg, B(sdo)); else reg = B(sdo); }
			sw = w;
		}
		if (o["edge"] && ce && B(v) == 191 && B(h) == 250 && !B(halt)) {
			kept.resize(0x4004); for (int i = 0; i < 0x4000; i++) kept[i] = ram(r, i);
			kept[0x4000] = B(ctrl); kept[0x4001] = B(scroll_y); kept[0x4002] = B(scroll_x1); kept[0x4003] = B(scroll_x0);
			auto q = script.equal_range(fr + 1); for (auto i = q.first; i != q.second; ++i) o[i->second.first] = i->second.second;
			apply();
		}
		if (!ce) continue;
		if (t->hsync && !hs) { ph = clk - lh; lh = clk; }
		if (t->vsync && !vs) { pv = clk - lv; lv = clk; }
		if (!t->hblank && !t->vblank) { img.push_back(t->rgb >> 16); img.push_back(t->rgb >> 8); img.push_back(t->rgb); }
		if (t->hblank && !hb && !t->vblank) n++;
		// a whole picture without the program: the same dots as the paused picture before it
		if (t->vblank && !vb && stopped) { halted++; if (still.size() && still != img) changed++; still = img; img.clear(); n = 0; stopped = B(halt); }
		else if (t->vblank && !vb) {
			stopped = B(halt); still.clear();
			if (trace) fprintf(trace, "%.6f f %ld %02lx %04x\n", clk / 48e6, fr + 1, fetches & 127, pc);
			if (fr >= o["first"] && (fr - o["first"]) % o["every"] == 0) {
				char name[600]; snprintf(name, 600, "%s_%05ld.ppm", prefix.c_str(), fr); FILE *p = fopen(name, "wb");
				fprintf(p, "P6 %ld %ld 255\n", (long)img.size() / 3 / (n ? n : 1), n); fwrite(img.data(), 1, img.size(), p); fclose(p);
				snprintf(name, 600, "%s_%05ld.ram", prefix.c_str(), fr); p = fopen(name, "wb");
				if (kept.size()) { fwrite(kept.data(), 1, 0x4004, p); fclose(p); goto saved; }
				for (int i = 0; i < 0x4000; i++) fputc(ram(r, i), p);
				fputc(B(ctrl), p); fputc(B(scroll_y), p); fputc(B(scroll_x1), p); fputc(B(scroll_x0), p); fclose(p);
				saved:;
			}
			if (check) {
				fprintf(check, "%ld", fr); for (long &k : c) { fprintf(check, " %ld", k); k = 0; } fprintf(check, "\n");
			}
			img.clear(); n = 0; fr++; if (fr % 60 == 0) fflush(au), fflush(log ? log : au), fflush(watch ? watch : au);
			if (o["credit"]) {                      // the program stops at 9 credits, so go back to 1
				CData &m = ram(r, o["credit"] - 0x8000); int k = o["bcd"] ? (m >> 4) * 10 + (m & 15) : m; k = (k - had) % 100; if (o["bcd"] && k < 0) k += 100; if (k > 0) credits += k; had += k;
				if (m >= 8 && !o["bcd"]) m = had = 1;
				if (o["bcd"]) had = (m >> 4) * 10 + (m & 15);
			}
			if (!o["edge"]) { auto q = script.equal_range(fr); for (auto i = q.first; i != q.second; ++i) o[i->second.first] = i->second.second; }
			if (st.size()) put(); else apply();
		}
		hs = t->hsync; vs = t->vsync; vb = t->vblank; hb = t->hblank;
	}
	printf("line %.4f kHz, frame %.3f Hz, lines not finished %ld\n", 48000.0 / ph, 48e6 / pv, late);
	if (o["rpause"] || o["rcoin"]) printf("%ld pauses, %ld pictures paused, %ld of them changed; %ld coin presses, %ld in a pause, %ld credits\n", pauses, halted, changed, presses, in_pause, credits);
	printf("outputs changed between two dots: %ld times\n", between);
	fclose(au); if (log) fclose(log); if (trace) fclose(trace); if (check) fclose(check); if (watch) fclose(watch); return 0;
}
