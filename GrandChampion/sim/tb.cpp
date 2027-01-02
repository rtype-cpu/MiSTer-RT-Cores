// Runs the board with a ROM image and writes pictures (PPM), sound (s16le at
// 48 kHz), memory dumps and a log of the writes, in the format of cap.lua.
//
//   tb rom.bin frames out_prefix [key=value ...]
//   keys: accel wheel dswa dswb in6 (input ports) flip pause hadj vadj trim dark
//         low=1         "Line Rate (added)": 390 x 260 instead of 384 x 264. With sync=1 low=2 it also changes at any moment
//         first every   pictures and memory of every n-th frame
//         script=<file> lines "frame port value", as for cap.lua
//         log=<file>    writes
//         mame=1        the way MAME does it, see below
//         ram=<file>    memory dump of cap.lua: draws one picture from it, processors stopped
//         out=1         with ram: the picture at the outputs, as flip turns it
//         pauses=<n>    with mame=0: n pauses at any moment, 0.02 to 1.2 s long. The frame numbers and
//                       times in the logs leave them out, so that the logs must be those of a run without
//                       In a script "frame pausefor n" pauses for n pictures.
//         ay=1          sound of the three AYs alone into ay.s16
//         sync=1        every H and V Position, then 400 changes at any moment: counts and widths of the syncs
//         events=1      credits, races, TIME 00 and game over with their times. test_game.sh uses it
//                       In a script "frame poke4214 3" writes 03 to a cell of the main program's memory.
//         start=<clocks> moves the start of the processors against the picture
//
// With mame=1 the pictures are drawn as MAME does: everything but the picture circuit
// stops for a whole frame and the lines are drawn from the state of that moment. That
// happens at the end of each picture and also when the program reads the collision chip
// while a picture is shown, for the lines up to that moment. Collisions count only then. Frame n ends with the
// n-th vertical blanking.
#include "Vtop.h"
#include "Vtop___024root.h"
#include "verilated.h"
#include <chrono>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <map>
#include <string>
#include <vector>
#include <fstream>
#include <sstream>
#include <random>

int main(int argc, char **argv)
{
	if (argc < 4) { fprintf(stderr, "usage: tb rom frames prefix [key=value]\n"); return 2; }
	std::map<std::string, long> opt = {{"flip",0},{"low",0},{"first",0},{"every",60},{"hadj",0},{"vadj",0},{"pause",0},{"trim",0},{"dark",0},{"mame",0},{"start",0},
		{"accel",0},{"wheel",0},{"dswa",0},{"dswb",0x45},{"in6",0x3b}};
	std::multimap<long, std::pair<std::string,long>> script;
	std::string ram; FILE *log = nullptr;
	for (int i = 4; i < argc; i++) {
		std::string a = argv[i]; size_t e = a.find('=');
		std::string k = a.substr(0, e), v = a.substr(e + 1);
		if (k == "script") {
			std::ifstream f(v); std::string line;
			while (std::getline(f, line)) {
				std::istringstream s(line); long fr; std::string n, val;
				if (s >> fr >> n >> val) script.insert({fr, {n, strtol(val.c_str(), 0, 0)}});
			}
		}
		else if (k == "log") log = fopen(v.c_str(), "w");
		else if (k == "ram") ram = v;
		else opt[k] = strtol(v.c_str(), 0, 0);
	}
	std::vector<unsigned char> rom(0x14040, 0);
	FILE *f = fopen(argv[1], "rb");
	if (!f) { perror(argv[1]); return 2; }
	size_t n = fread(rom.data(), 1, rom.size(), f); fclose(f);
	if (n < rom.size()) fprintf(stderr, "warning: rom image is %zu bytes\n", n);

	long frames = atol(argv[2]);
	std::string prefix = argv[3];
	auto *t = new Vtop;
	auto *r = t->rootp;
#define B(x) r->top__DOT__board__DOT__##x
#define S(x) r->top__DOT__board__DOT__sound__DOT__##x
	bool held = false;                                                 // pauses and pausefor
	auto apply = [&]() {
		t->accel = opt["accel"]; t->wheel = opt["wheel"]; t->dswa = opt["dswa"]; t->dswb = opt["dswb"]; t->in6 = opt["in6"];
		t->flip = opt["flip"]; t->low = opt["low"]; t->pause = held || opt["pause"]; t->h_adj = opt["hadj"] & 15; t->v_adj = opt["vadj"] & 15; t->trim = opt["trim"]; t->dark = opt["dark"];
	};
	auto inputs = [&](long fr) { auto q = script.equal_range(fr); for (auto i = q.first; i != q.second; ++i) opt[i->second.first] = i->second.second; apply(); };
	bool mame = opt["mame"], still = false;                             // still: only the picture circuit runs
	bool slow = opt.count("slow");                                     // every clock, to check the shortcut in tick
	bool settle = false;                                                // with still: everything but the processors, after a change from here
	auto tick = [&]() {
		static int since = 99;                                          // clocks since the last one of the sound processor
		bool rst = !B(rst_n), c = rst || t->cpu_go, b = rst || t->bus_go, s = rst || t->snd_go;
		if (t->snd_go) since = 0; else if (!still) since++;
		// On the board's timing the sprites need every clock while they are drawn.
		bool fast = !still && !rst && !t->pause && !slow && B(run_r) && (mame || !(B(video__DOT__busy) || (B(h) >= 50 && B(h) <= 52)));                    // four clocks of a dot are enough: 7 0 1 4
		int div = B(count) & 7; t->skip = fast && (div == 1 || div == 4) ? 2 : 0;
		bool sb = rst || (fast ? since == 3 : since == 4 || since == 5);
		t->clk = t->ras_clk = t->pic_clk = t->aud_clk = t->cpu_clk = t->bus_clk = t->snd_clk = t->snd_bus = 0; t->eval();
		t->ras_clk = 1; t->pic_clk = rst || still || !mame;                // on the board's timing all clocks are one
		t->clk = settle;
		if (!still) { t->clk = 1; t->aud_clk = rst || !mame; t->cpu_clk = c; t->bus_clk = b; t->snd_clk = s; t->snd_bus = sb; }
		t->eval();
	};
	t->mame = mame; t->reset = 1; t->scan = 0; inputs(0);
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); }
	t->rom_wr = 0;
	for (int i = 0; i < 200; i++) tick();

	// main 4000-43FF, 4800-4BFF, 5000-53FF, 5800-58FF, sub 2000-37FF, 4000-43FF, outputs of both, bytes for the second
	const size_t DUMP = 0xd00 + 0x1c00 + 48;
	auto cell = [&](size_t i) -> unsigned char * {
		if (i < 0x400) return &B(work_ram__DOT__mem)[i];
		if (i < 0x800) return &B(rad_ram__DOT__mem)[i & 0x3ff];
		if (i < 0xc00) return &B(text_ram__DOT__mem)[i & 0x3ff];
		if (i < 0xd00) return &B(obj_ram__DOT__mem)[i & 0xff];
		i -= 0xd00;
		if (i < 0x800) return &B(left_ram__DOT__mem)[i];
		if (i < 0x1000) return &B(right_ram__DOT__mem)[i & 0x7ff];
		if (i < 0x1800) return &B(cen_ram__DOT__mem)[i & 0x7ff];
		if (i < 0x1c00) return &B(swork_ram__DOT__mem)[i & 0x3ff];
		i -= 0x1c00;
		static unsigned char none; none = 0;
		if (i < 16) return i == 13 ? &none : &B(o0)[i];                 // the watchdog is not in the dumps
		if (i < 32) return &B(o1)[i & 15];
		return i < 36 ? &B(to_sub)[i & 3] : &none;
	};
	std::vector<unsigned char> img(256 * 224 * 3, 0);
	auto save_ppm = [&](long fr, const std::vector<unsigned char> &p) {
		char name[600]; snprintf(name, sizeof name, "%s/f%05ld.ppm", prefix.c_str(), fr);
		FILE *o = fopen(name, "wb"); if (!o) { perror(name); exit(2); }
		fprintf(o, "P6 256 224 255\n"); fwrite(p.data(), 1, p.size(), o); fclose(o);
	};
	auto save_ram = [&](long fr) {
		char name[600]; snprintf(name, sizeof name, "%s/f%05ld_ram.bin", prefix.c_str(), fr);
		FILE *o = fopen(name, "wb"); if (!o) { perror(name); exit(2); }
		for (size_t i = 0; i < DUMP; i++) fputc(*cell(i), o);
		fclose(o);
	};
	const long FRAME = (opt["low"] ? 390L * 260 : 384L * 264) * 8;
	// one whole turn of the picture circuit with the rest stopped; keeps the lines from..to
	auto draw = [&](int from, int to, bool twice) {
		still = true;
		int x = 0;
		for (long c = 0; c < FRAME * (twice ? 2 : 1); c++) {
			int l = B(line); bool last = c >= FRAME * (twice ? 1 : 0);
			t->scan = last && l >= from && l <= to;
			bool ce = t->ce_pix; bool seen = B(seen); unsigned col = B(colour);
			static int py = -1;
			if (ce) {
				if (seen) {
					if (py != l && x >= 256) x = 0;
					py = l;
					if (last && l >= from && l <= to && l >= 16 && l < 240 && x < 256) { unsigned char *q = &img[((l - 16) * 256 + x) * 3]; q[0] = col >> 16; q[1] = col >> 8; q[2] = col; }
					x++;
				} else x = 0;
			}
			tick();
		}
		still = false; t->scan = 0;
	};
	if (opt.count("bench")) {                                          // where the time goes
		t->reset = 0; while (!B(rst_n)) tick();
		const char *names[] = {"none", "clk", "ras", "pic", "aud", "cpu", "bus", "snd", "snd_bus"};
		for (int k = 0; k < 9; k++) {
			auto t1 = std::chrono::steady_clock::now(); const int N = 300000;
			for (int i = 0; i < N; i++) {
				t->clk = t->ras_clk = t->pic_clk = t->aud_clk = t->cpu_clk = t->bus_clk = t->snd_clk = t->snd_bus = 0; t->eval();
				switch (k) { case 1: t->clk = 1; break; case 2: t->ras_clk = 1; break; case 3: t->pic_clk = 1; break; case 4: t->aud_clk = 1; break;
					case 5: t->cpu_clk = 1; break; case 6: t->bus_clk = 1; break; case 7: t->snd_clk = 1; break; case 8: t->snd_bus = 1; break; }
				t->eval();
			}
			printf("%s %.0f ns\n", names[k], std::chrono::duration<double>(std::chrono::steady_clock::now() - t1).count() / N * 1e9);
		}
		return 0;
	}
	if (ram.size()) {
		std::vector<unsigned char> st(DUMP);
		f = fopen(ram.c_str(), "rb"); if (!f || fread(st.data(), 1, DUMP, f) != DUMP) { perror("ram"); return 2; }
		t->reset = 0; while (!B(rst_n)) tick();
		for (size_t i = 0; i < DUMP; i++) *cell(i) = st[i];
		still = settle = true; for (int i = 0; i < 16; i++) tick();
		settle = false;
		if (!opt.count("out")) draw(16, 239, true);
		else {                                                          // what comes out of the connector, for the turned picture
			std::vector<unsigned char> s; still = true; bool pv = false; int n = 0;
			while (n < 3) {
				if (t->ce_pix) {
					if (!t->hblank && !t->vblank && n == 2) { s.push_back(t->rgb >> 16); s.push_back(t->rgb >> 8); s.push_back(t->rgb); }
					if (t->vblank && !pv) n++;
					pv = t->vblank;
				}
				tick();
			}
			if (s.size() != img.size()) { fprintf(stderr, "picture of %zu bytes\n", s.size()); return 2; }
			img = s;
		}
		save_ppm(0, img); printf("found %04X\n", B(found));
		return 0;
	}

	if (opt.count("sync")) {
		// Widths in dots. A change may move a sync, so the line or picture in which it counts may be longer or shorter.
		t->reset = 0; while (!B(rst_n)) tick();
		std::mt19937 rnd(5); long d = 0, hs0 = 0, vs0 = 0, hr = 0, vr = 0, nh = 0, nv = 0, odd_h = 0, odd_v = 0, badw = 0, badv = 0, wild = 0, blank = 0; bool ph = false, pv = false;
		long changes = 0, next = 0; int step = 0; std::map<int, int> hseen, vseen;
		const long W = opt["low"] == 1 ? 390 : 384, P = opt["low"] == 1 ? 101400 : 101376, more = opt["low"] == 2 ? 6 : 0; std::map<long, long> len, plen; t->low = opt["low"] == 1;
		while (step < 32 + 400) {
			if (d >= next) {
				if (step < 16) { t->h_adj = step; t->v_adj = 0; } else if (step < 32) { t->h_adj = 0; t->v_adj = step - 16; } else { t->h_adj = rnd() & 15; t->v_adj = rnd() & 15; if (more) t->low = rnd() & 1; changes++; }
				next = d + (step < 32 ? P * 4 : 1000 + rnd() % 300000); step++;
			}
			if (t->ce_pix) {
				d++;
				if (t->hsync && !ph) { if (nh && (len[d - hr]++, d - hr != W)) { odd_h++; if (d - hr < W - 32 || d - hr > W + 32 + more) wild++; } hr = d; nh++; }
				if (!t->hsync && ph && nh) { if (d - hr != 32) badw++; }
				if (t->vsync && !pv) { if (nv && (plen[d - vr]++, d - vr != P)) { odd_v++; if (labs(d - vr - P) > W * 16 + 32 + more * 270) wild++; } vr = d; nv++; if (step <= 32) { hseen[t->h_adj]++; vseen[t->v_adj]++; } }
				if (!t->vsync && pv && nv) { if (d - vr != W * 8 && !(more && d - vr == 390 * 8)) badv++; }
				if ((t->hsync && !t->hblank) || (t->vsync && !t->vblank)) blank++;
				ph = t->hsync; pv = t->vsync;
			}
			tick();
		}
		printf("%ld dots = %.2f lines = %.2f pictures: %ld hsyncs, %ld vsyncs; %ld changes at any moment\n", d, d / double(W), d / double(P), nh, nv, changes);
		printf("hsync not 32 dots: %ld, vsync not 8 lines: %ld, lines of another length: %ld, pictures of another length: %ld, further off than the change: %ld, sync outside the blanking: %ld\n", badw, badv, odd_h, odd_v, wild, blank);
		long ml = 0, mp = 0; for (auto &i : len) if (i.second > len[ml]) ml = i.first;
		for (auto &i : plen) if (i.second > plen[mp]) mp = i.first;
		printf("most lines have %ld dots = %.4f kHz, most pictures %ld = %.4f Hz\n", ml, 6144.0 / ml, mp, 6.144e6 / mp);
		printf("values of H seen with a vsync: %zu, of V: %zu\n", hseen.size(), vseen.size());
		return 0;
	}

	// The processors start with the vertical blanking, as in MAME.
	t->reset = 0;
	while (!B(rst_n)) tick();
	B(v) = 240; B(h) = 48;
	for (long i = 0; i < opt["start"]; i++) tick();
	B(v) = 240; B(h) = 48;

	const long PIC = opt["low"] ? 811200 : 811008;                     // clocks of a picture
	FILE *au = fopen((prefix + "/sound.s16").c_str(), "wb");
	const double hz = 49.152e6;
	long clk = 0, fr = 0, t0 = 0, next = 0; int last_scan = 0; bool ph = false, pv = false, prd = false;
	long last_hs = 0, last_vs = 0, hs_period = 0, vs_period = 0;
	unsigned char r0[16] = {0}, r1[16] = {0}; int at[3] = {0, 0, 0};
	std::vector<unsigned char> shot; long bad = 0;
	FILE *ay = opt.count("ay") ? fopen((prefix + "/ay.s16").c_str(), "wb") : nullptr;
	long pauses = opt.count("pauses") ? opt["pauses"] : 0, npause = 0, tot = 0, pf0 = 0; bool run = true;
	std::vector<long> plen; std::mt19937 rnd(7); long turn = PIC * 30 + rnd() % PIC;
	auto put = [&](const char *w, int v) { if (log) fprintf(log, "%.2f %ld %.1f %s %02X\n", clk / hz * 1e6, fr, (clk - t0) / (opt["low"] ? 3120.0 : 3072.0), w, v); };
	while (fr < frames) {
		char w[8];
		if (B(pwr) & 1) {
			int o = B(a)[0] & 0xff, d = B(d)[0];
			if ((o & 0xb0) == 0) {
				o &= 15;
				if (o != 13) { if (r0[o] != d || o == 1 || o == 14) { snprintf(w, 8, "m%X", o); put(w, d); } r0[o] = d; }
			}
			else if ((o & 0xb0) == 0x10) { snprintf(w, 8, "c%d", o & 3); put(w, d); }
			else if (o & 0x20) { snprintf(w, 8, "led%X", o & 12); put(w, d); }
		}
		if (B(pwr) & 2) {
			int o = B(a)[1] & 15, d = B(d)[1];
			if (r1[o] != d) { snprintf(w, 8, "s%X", o); put(w, d); }
			r1[o] = d;
		}
		if (S(swr) && S(sel_ay)) {
			int o = S(a) & 7, d = S(d), c = o >= 4 ? 2 : o >= 2 ? 1 : 0;
			if (!(o & 1)) at[c] = d & 15; else { snprintf(w, 8, "ay%d%X", c + 1, at[c]); put(w, d); }
		}
		bool vb = B(vbl_start);
		bool rd = !(B(iorq_n) & 1) && !(B(rd_n) & 1) && (B(a)[0] & 0x87) == 1;
		bool ce = t->ce_pix;
		tick(); clk += 1 + t->skip;
		if (!run) clk -= 1 + t->skip;
		if ((!mame || ay) && run && (next += 48000 * (1 + t->skip)) >= 49152000) {
			next -= 49152000; short s = (short)t->audio; if (!mame) fwrite(&s, 2, 1, au);
			if (ay) { s = 8 * (S(ay_s)[0] + S(ay_s)[1] + S(ay_s)[2]); fwrite(&s, 2, 1, ay); }
		}
		if (pauses && (turn -= 1 + t->skip) <= 0) {
			long f = PIC; t->pause = held = !held; pauses -= !t->pause;
			turn = t->pause ? 983040 + rnd() % 58000000 : f + rnd() % (2 * (frames - fr) * f / (pauses + 1) + f);
		}
		if (B(run_r) != run) { run = B(run_r); if (!run) { npause++; pf0 = tot; } else plen.push_back(tot - pf0); }
		if (mame && rd && !prd) {
			int v = B(v);                                               // lines up to this moment
			if (v >= 16 && last_scan <= 239 && last_scan <= v) { draw(last_scan, v > 239 ? 239 : v, v < 240); last_scan = v + 1; }
		}
		if (rd && !prd) { int k = B(a)[0] >> 3 & 3; snprintf(w, 8, "rcol%d", k); put(w, (B(found) >> 4 * k & 15) * 17); }
		prd = rd;
		if (!mame && ce) {
			if (!t->hblank && !t->vblank) { shot.push_back(t->rgb >> 16); shot.push_back(t->rgb >> 8); shot.push_back(t->rgb); }
		}
		if (ce) {
			if (t->hsync && !ph) { hs_period = clk - last_hs; last_hs = clk; }
			if (t->vsync && !pv) { vs_period = clk - last_vs; last_vs = clk; }
			ph = t->hsync; pv = t->vsync;
		}
		if (B(v) == 0) last_scan = 0;                                   // MAME starts a new picture at line 0
		tot += 1 + t->skip;
		if (vb && !run) shot.clear();
		if (vb && run) {
			fr++; t0 = clk;
			if (opt.count("events")) {                                      // cells: 4253 credits, 4214 TIME, 40EC extra race, 40ED game over, 4181 rank
				auto &W = B(work_ram__DOT__mem); static int was[4]; double s = clk / hz;
				for (auto i = opt.begin(); i != opt.end();) if (i->first.compare(0, 4, "poke") == 0) { W[strtol(i->first.c_str() + 4, 0, 16) & 0x3ff] = i->second; i = opt.erase(i); } else ++i;
				int now[4] = {W[0x253], W[0x214], W[0xec], W[0xed]};
				if (now[0] != was[0]) printf("event %8.3f credits %02X\n", s, now[0]);
				if (now[2] && !was[2]) printf("event %8.3f extra race\n", s);
				if (now[1] != was[1] && now[1] == 0x99) printf("event %8.3f race\n", s);
				if (now[1] != was[1] && now[1] == 0) printf("event %8.3f TIME 00\n", s);
				if (now[3] && !was[3]) printf("event %8.3f game over, rank %02X\n", s, W[0x181]);
				memcpy(was, now, sizeof was); fflush(stdout);
			}
			bool want = fr >= opt["first"] && (fr - opt["first"]) % opt["every"] == 0;
			// The chip keeps its first find, so there is no need to draw while it has one and no picture is to be saved.
			if (mame && last_scan <= 239 && (want || !(B(found) & 0x1000))) draw(last_scan, 239, false);
			last_scan = 240;
			if (!mame) { if (shot.size() == img.size()) img = shot; else bad++; shot.clear(); }
			if (want) { save_ppm(fr, img); save_ram(fr); }
			inputs(fr);
			if (opt.count("pausefor") && opt["pausefor"]) { t->pause = held = true; pauses = 1; turn = PIC * opt["pausefor"]; opt["pausefor"] = 0; }
		}
	}
	if (ay) fclose(ay);
	if (npause || opt.count("pauses")) {
		long whole = 0, sum = 0; for (long l : plen) { whole += l % PIC == 0; sum += l / PIC; }
		printf("%ld pauses, %zu ended, %ld of them whole pictures long, %ld pictures in all\n", npause, plen.size(), whole, sum);
	}
	fclose(au); if (log) fclose(log);
	printf("hsync %.4f kHz, vsync %.4f Hz, %ld pictures of another size\n", hz / 1000 / hs_period, hz / vs_period, bad);
	return 0;
}
