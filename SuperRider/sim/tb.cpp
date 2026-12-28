// Runs the board with a ROM image. Writes pictures, sound (s16le, 48 kHz) and
// logs that can be compared with those of cap.lua.
//
//   tb rom.bin frames out_prefix [key=value ...]
//   keys: dsw sys joy (input ports) flip pause hadj vadj
//         rate=1        exactly 60 pictures per second, as in MAME
//         first, every  which pictures to save as raw RGB (.rgb, 256 x 224)
//         ram=1         save the memory with each picture (layout of cap.lua)
//         script=<file> lines "frame name value" that change an input,
//                       or "frame poke80C6 0x25" to change a byte of 8000-87FF. A frame with a
//                       fraction (350.25) counts from the start of the blanking, a quarter of a picture later
//         before=1      takes the dots just before the clock edge at which ce_pix is high, as a real
//                       circuit does, not just after it
//         log=<file>    sound chip, latch and sound code writes
//         auto=<seed>   plays by itself: reads from the memory whether a game runs, puts in
//                       coins, presses Start and rides at random (the same rules as in cap.lua)
//         rec=<file>    saves the inputs of auto as a script
//         ev=<file>     restarts, interrupts, sound codes, state of the game, see long_report.py
//         progress=<n>  a line every n pictures
//         In a script, to prove that the counters count: "frame nonmi 1", "noirq 1",
//         "mute 1" (0 ends it) and "frame dog 1" (the watchdog runs out at once),
//         "frame slip 1" (a code arrives between the read of the next one and its clearing)
//         state=<file>  shows a saved memory with the processors paused
#include "Vtop.h"
#include "Vtop___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <map>
#include <string>
#include <vector>
#include <fstream>
#include <sstream>
#include <ctime>
#define B(x) r->top__DOT__board__DOT__##x

int main(int argc, char **argv)
{
	if (argc < 4) { fprintf(stderr, "usage: tb rom frames prefix [key=value]\n"); return 2; }
	std::map<std::string, long> opt = {{"flip",0},{"first",1},{"every",1},{"hadj",0},{"vadj",0},{"pause",0},{"rate",0},{"ram",0},{"auto",0},{"progress",0},{"nonmi",0},{"noirq",0},{"mute",0},{"slip",0},{"before",0},{"dog",0},{"dsw",1},{"sys",3},{"joy",0}};
	std::multimap<long, std::pair<std::string,long>> script, later;     // later: by clock
	std::string state; FILE *log = nullptr, *rec = nullptr, *ev = nullptr;
	for (int i = 4; i < argc; i++) {
		std::string a = argv[i]; size_t e = a.find('=');
		std::string k = a.substr(0, e), v = a.substr(e + 1);
		if (k == "script") {
			std::ifstream f(v); std::string line;
			while (std::getline(f, line)) {
				std::istringstream s(line); double at; std::string n, val;
				if (!(s >> at >> n >> val)) continue;
				long fr = long(at), clocks = long((at - fr) * 811008);
				if (clocks) later.insert({fr * 1000000 + clocks, {n, strtol(val.c_str(), 0, 0)}}); else script.insert({fr, {n, strtol(val.c_str(), 0, 0)}});
			}
		}
		else if (k == "log") { log = fopen(v.c_str(), "w"); setvbuf(log, nullptr, _IOLBF, 0); }
		else if (k == "rec") { rec = fopen(v.c_str(), "w"); setvbuf(rec, nullptr, _IOLBF, 0); }
		else if (k == "ev") { ev = fopen(v.c_str(), "w"); setvbuf(ev, nullptr, _IOLBF, 0); }
		else if (k == "state") state = v;
		else opt[k] = strtol(v.c_str(), 0, 0);
	}
	std::vector<unsigned char> rom(0x13060, 0);
	FILE *f = fopen(argv[1], "rb");
	if (!f) { perror(argv[1]); return 2; }
	size_t n = fread(rom.data(), 1, rom.size(), f); fclose(f);
	if (n != rom.size()) fprintf(stderr, "warning: rom image is %zu bytes\n", n);

	long frames = atol(argv[2]);
	std::string prefix = argv[3];
	auto *t = new Vtop;
	auto *r = t->rootp;
	auto apply = [&]() {
		t->dsw = opt["dsw"]; t->in_system = opt["sys"]; t->in_joy = opt["joy"]; t->mame_rate = opt["rate"];
		t->osd_flip = opt["flip"]; t->pause = opt["pause"];
		t->h_adj = opt["hadj"] & 15; t->v_adj = opt["vadj"] & 15;
	};
	auto tick = [&]() {
		bool c = t->div_o == 7 || !B(rst_n), b = t->div_o == 4;
		t->clk = 0; t->cpu_clk = 0; t->bus_clk = 0; t->eval();
		t->clk = 1; t->cpu_clk = c; t->bus_clk = b; t->eval();
	};
	apply(); t->reset = 1;
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); }
	t->rom_wr = 0;
#define MEM(m) B(m##__DOT__mem)
	auto change = [&](const std::string &k, long v) { if (k.compare(0, 4, "poke") == 0) MEM(main_ram)[strtol(k.c_str() + 4, 0, 16) & 0x7ff] = v; else opt[k] = v; };
	auto script_run = [&](long fr) {
		auto q = script.equal_range(fr);
		for (auto i = q.first; i != q.second; ++i) change(i->second.first, i->second.second);
		apply();
	};
	// ------------------------------------------------ the player of auto=, twin of the one in cap.lua
	unsigned long seed = opt["auto"]; long games = 0;
	auto rnd = [&](long m) { seed = (seed * 1103515245UL + 12345UL) & 0x7fffffffUL; return (long)((seed >> 16) % m); };
	struct { long sys = 3, joy = 0, hold = 0, gap = 0, jt = 0, dir = 0, fast = 0, jw = 0, jh = 0; } p;
	auto player = [&](long fr) {
		if (!opt["auto"] || fr < 400) return;
		int g = MEM(main_ram)[0x90], credits = MEM(main_ram)[0x83]; long sys = p.sys, joy = 0;
		if (p.hold) { if (--p.hold == 0) { sys = 3; p.gap = 30; } }
		else if (p.gap) p.gap--;
		else if (!g) {
			int need = games % 4 == 3 ? 2 : 1;          // every fourth game with two players
			if (credits < need) { sys = 2; p.hold = 12; } else { sys = need == 2 ? 0x0b : 7; p.hold = 16; }
		}
		else if (credits < 3 && rnd(1800) == 0) { sys = 2; p.hold = 12; }
		if (g) {
			if (p.jt <= 0) {
				long d = rnd(22); p.dir = d < 11 ? 1 : d < 15 ? 8 : d < 19 ? 4 : d < 21 ? 2 : 0;
				p.fast = rnd(10) < 7 ? 16 : 0; p.jt = 20 + rnd(80); p.jw = 12 + rnd(28); p.jh = 0;
			}
			p.jt--; joy = p.dir | p.fast;
			if (p.jh) { p.jh--; joy |= 32; } else if (--p.jw <= 0) { p.jh = 6; p.jw = 14 + rnd(40); joy |= 32; }
		}
		if (rec && sys != p.sys) fprintf(rec, "%ld sys 0x%02lX\n", fr, sys);
		if (rec && joy != p.joy) fprintf(rec, "%ld joy 0x%02lX\n", fr, joy);
		opt["sys"] = p.sys = sys; opt["joy"] = p.joy = joy; apply();
	};
	script_run(0);
	std::vector<unsigned char> st;
	// the machine starts at the first line of the blanking, as in MAME
	while (!t->vblank) tick();
	while (t->vblank) tick();
	while (!t->vblank) tick();
	if (state.size()) {                 // layout of cap.lua
		f = fopen(state.c_str(), "rb"); st.resize(0x1804); if (!f || fread(st.data(), 1, st.size(), f) != st.size()) { perror("state"); return 2; }
		for (int i = 0; i < 0x400; i++) MEM(bg_ram)[i] = st[0x800 + i];
		for (int i = 0; i < 0x800; i++) MEM(fg_ram)[i] = st[0xC00 + i];
		for (int i = 0; i < 0x400; i++) MEM(obj_ram)[i] = st[0x1400 + i];
		opt["pause"] = 1; apply();       // not reset, that would clear the scroll registers
	}
	t->reset = 0;

	FILE *au = fopen((prefix + ".s16").c_str(), "wb");
	std::vector<unsigned char> img; long fr = 0; bool pvb = true, phs = false, pvs = false, phb = true, prst = false, pw = false, pay = false;
	const double hz = 49.152e6; int reg[2] = {0, 0};
	long clk = 0, last_hs = 0, last_vs = 0, hs_period = 0, vs_period = 0, w = 0, width = 0, lines = 0;
	long first = opt["first"], every = opt["every"], fr_clk = 0; bool before_edge = opt["before"]; auto next = later.begin();
	// ------------------------------------------------ counters
	struct { long nmi_raised = 0, nmi_taken = 0, nmi_lost = 0, nmi_off = 0, irq_raised = 0, irq_taken = 0, irq_lost = 0,
		starts_m = 0, starts_s = 0, resets = 0, sent = 0, codes = 0, read = 0, overwritten = 0, cleared = 0,
		same_pic = 0, longest_same = 0, moved = 0, play = 0, nmi_gap = 0, irq_gap = 0, dog = 0, m1_low = 1L << 40, s1_low = 1L << 40; } c;
	bool nmi_wait = false, irq_wait = false, unread = false, pm1 = false, ps1 = false, pack = false, prd = false, pclr = false, pwr = false;
	int code = 0, areg = 0, seen[16]; for (int &x : seen) x = -1;
	const int watch[] = {0x83, 0x90, 0x91, 0x92, 0x93, 0x94, 0x95, 0xA0, 0xA1, 0x505};
	long last_nmi = 0, last_irq = 0, quiet_from = 0, m1 = 0, s1 = 0, rdval = 0; int level = -1; const bool count = ev != nullptr;
	std::vector<unsigned char> before; time_t began = time(nullptr);
	auto event = [&](const char *what, long value) { fprintf(ev, "%.6f %s %02lX %ld\n", clk / 49.152e6, what, value, fr); };
	auto quiet_end = [&]() { if (clk - quiet_from > 49152000L / 2) fprintf(ev, "%.6f quiet %.6f %ld\n", quiet_from / 49.152e6, (clk - quiet_from) / 49.152e6, fr); };
	auto count_step = [&](bool vbl, bool on) {
		if (vbl) {
			if (on) { c.nmi_raised++; if (nmi_wait) { c.nmi_lost++; event("nmi_lost", 0); } nmi_wait = true; } else { c.nmi_off++; event("nmi_off", 0); }
			c.irq_raised++; if (irq_wait) { c.irq_lost++; event("irq_lost", 0); } irq_wait = true;
			if (opt["nonmi"]) B(nmi) = 0;
			if (opt["noirq"]) B(irq) = 0;
			if (B(dog) > c.dog) c.dog = B(dog);
		}
		if (nmi_wait && !(B(latch) & 1)) { nmi_wait = false; c.nmi_lost++; event("nmi_dropped", 0); }     // switched off before it was taken
		bool x = !B(m_m1_n) && !B(m_mreq_n);
		if (x && !pm1) {
			m1++; int a = B(ma);
			if (a == 0) { c.starts_m++; event("start_main", 0); }
			if (a == 0x66) { c.nmi_taken++; nmi_wait = false; if (last_nmi && clk - last_nmi > c.nmi_gap) c.nmi_gap = clk - last_nmi; last_nmi = clk; }
		}
		pm1 = x; x = !B(s_m1_n) && !B(s_mreq_n);
		if (x && !ps1) { s1++; if (B(sa) == 0) { c.starts_s++; event("start_sound", 0); } }
		ps1 = x; x = !B(s_iorq_n) && !B(s_m1_n);
		if (x && !pack) { c.irq_taken++; irq_wait = false; if (last_irq && clk - last_irq > c.irq_gap) c.irq_gap = clk - last_irq; last_irq = clk; }
		pack = x; int io = B(sa) & 0xff; bool siow = !B(s_iorq_n) && !B(s_wr_n) && B(s_m1_n);
		if (siow && io == 0x8e) areg = B(sdo) & 15;
		x = !B(s_iorq_n) && !B(s_rd_n) && io == 0x8f && areg == 14;
		if (x) rdval = B(sdi);
		if (!x && prd && rdval) { c.read++; event("code_read", rdval); if (rdval == code) unread = false;
			if (opt["slip"]) { opt["slip"] = 0; B(sound_code) = code = 0x85; unread = true; } }
		prd = x; x = siow && io == 0;
		if (x && !pclr && unread) { c.cleared++; unread = false; event("code_cleared", code); }
		pclr = x; x = B(mwr) && (B(ma) & 0xf800) == 0xb800;
		if (x && !pwr) {
			c.sent++; int d = B(mdo); if (d) c.codes++;
			if (unread) { c.overwritten++; event("code_overwritten", code); }
			code = d; unread = d != 0;
		}
		pwr = x;
		if (opt["mute"]) for (int i = 8; i < 11; i++) { r->top__DOT__board__DOT__ay1__DOT__u_jt49__DOT__regarray[i] = 0; r->top__DOT__board__DOT__ay2__DOT__u_jt49__DOT__regarray[i] = 0; }
		int l = B(ay1_sound) << 10 | B(ay2_sound);
		if (l != level) { quiet_end(); quiet_from = clk; level = l; }
	};
	auto count_picture = [&]() {
		for (int i = 0; i < 10; i++) {
			int v = MEM(main_ram)[watch[i]];
			if (v != seen[i]) { if (watch[i] == 0x90 && v && seen[i] == 0 && fr > 300) games++; seen[i] = v; char n[20]; snprintf(n, sizeof n, "ram_%04X", 0x8000 + watch[i]); event(n, v); }
		}
		if (seen[1] && fr > 300) c.play++;
		if (img == before) { if (++c.same_pic > c.longest_same) c.longest_same = c.same_pic; } else { c.same_pic = 0; c.moved = fr; before = img; }
		if (fr > 1) { if (m1 < c.m1_low) c.m1_low = m1; if (s1 < c.s1_low) c.s1_low = s1; } m1 = s1 = 0;
		if (opt["dog"]) { B(dog) = 180; opt["dog"] = 0; }
	};
	auto totals = [&]() {
		printf("pictures %ld, %.3f s, %ld s of work, games %ld, pictures in a game %ld\n", fr, clk / hz, (long)(time(nullptr) - began), games, c.play);
		printf("  restarts: watchdog %ld, main program from 0000 %ld, sound program from 0000 %ld; highest watchdog count %ld of 180\n", c.resets, c.starts_m, c.starts_s, c.dog);
		printf("  NMI: raised %ld, taken %ld, lost %ld, blankings while switched off %ld, longest time between two %.2f ms\n", c.nmi_raised, c.nmi_taken, c.nmi_lost, c.nmi_off, c.nmi_gap / hz * 1000);
		printf("  sound INT: raised %ld, taken %ld, lost %ld, longest time between two %.2f ms\n", c.irq_raised, c.irq_taken, c.irq_lost, c.irq_gap / hz * 1000);
		printf("  sound codes: writes %ld, not zero %ld, read %ld, overwritten unread %ld, cleared unread %ld\n", c.sent, c.codes, c.read, c.overwritten, c.cleared);
		printf("  fewest instructions fetched in a picture: main %ld, sound %ld; last change of the picture %ld, longest still %ld\n", c.m1_low, c.s1_low, c.moved, c.longest_same);
		fflush(stdout);
	};
	while (fr < frames) {
		if (st.size()) { B(fg_off) = st[0x1800] & 1; B(fg_scroll) = st[0x1801]; B(bg_scroll) = st[0x1802]; B(latch) = st[0x1803]; }
		bool ce = t->ce_pix, vbl = ce && count && B(vbl_start) && B(rst_n) && !t->pause, on = ce && B(latch) & 1;
		unsigned dot = t->rgb; bool hb = t->hblank, vb = t->vblank;
		tick(); clk++; fr_clk++;
		if (next != later.end() && fr * 1000000 + fr_clk >= next->first) { change(next->second.first, next->second.second); apply(); ++next; }
		if (clk % 1024 == 0) { short s = (short)t->audio; fwrite(&s, 2, 1, au); }
		if (ce) {                         // the processors only step at the end of a dot
		if (count) count_step(vbl, on);
		if (B(ay_wr) && !pay && log) {
			int a = B(sa) & 0xff, d = B(sdo), c = (a >> 1) & 1;
			if (a & 1) fprintf(log, "%.9f ay%d_%X %02X %ld\n", clk / hz, c, reg[c], d, fr); else reg[c] = d & 15;
		}
		pay = B(ay_wr);
		if (B(mwr) && !pw && log) {
			int a = B(ma), d = B(mdo);
			if (a >= 0xb000 && a < 0xb008 && (a & 7)) fprintf(log, "%.9f latch%d %02X %ld\n", clk / hz, a & 7, d, fr);
			if (a == 0xb800) fprintf(log, "%.9f snd %02X %ld\n", clk / hz, d, fr);
		}
		pw = B(mwr);
		}
		bool rst = B(rst_n);
		if (prst && !rst) { printf("reset in frame %ld\n", fr); c.resets++; nmi_wait = irq_wait = unread = false; if (count) event("reset", 0); }
		prst = rst;
		if (!ce) continue;
		if (t->hsync && !phs) { hs_period = clk - last_hs; last_hs = clk; }
		if (t->vsync && !pvs) { vs_period = clk - last_vs; last_vs = clk; }
		if (!before_edge) { dot = t->rgb; hb = t->hblank; vb = t->vblank; }
		if (!hb && !vb) { img.push_back(dot >> 16); img.push_back(dot >> 8); img.push_back(dot); w++; }
		if (hb && !phb && !vb) { width = w; w = 0; lines++; }
		if (vb && !pvb) {
			fr++; fr_clk = 0;
			if (count) { count_picture(); if (opt["progress"] && fr % opt["progress"] == 0) totals(); }
			if (fr >= first && (fr - first) % every == 0) {
				if (img.size() != 256 * 224 * 3) printf("picture %ld has %zu bytes\n", fr, img.size());
				char name[600]; snprintf(name, sizeof name, "%s_%05ld.rgb", prefix.c_str(), fr);
				FILE *o = fopen(name, "wb"); fwrite(img.data(), 1, img.size(), o); fclose(o);
				if (opt["ram"]) {
					snprintf(name, sizeof name, "%s_%05ld.ram", prefix.c_str(), fr); o = fopen(name, "wb");
					for (int i = 0; i < 0x800; i++) fputc(MEM(main_ram)[i], o);
					for (int i = 0; i < 0x400; i++) fputc(MEM(bg_ram)[i], o);
					for (int i = 0; i < 0x800; i++) fputc(MEM(fg_ram)[i], o);
					for (int i = 0; i < 0x400; i++) fputc(MEM(obj_ram)[i], o);
					fputc(B(fg_off), o); fputc(B(fg_scroll), o); fputc(B(bg_scroll), o); fputc(B(latch), o); fclose(o);
				}
			}
			img.clear(); lines = 0; w = 0;
			script_run(fr); player(fr);
		}
		phs = t->hsync; pvs = t->vsync; pvb = vb; phb = hb;
	}
	if (count) { quiet_end(); totals(); fclose(ev); }
	fclose(au); if (log) fclose(log); if (rec) fclose(rec);
	printf("hsync %.3f kHz, vsync %.3f Hz, width %ld\n", hz / 1000 / hs_period, hz / vs_period, width);
	return 0;
}
