// test_top <file.mra>... : every input of the board from MiSTer's side. Speaks to the core as MiSTer's main program does
// (commands on HPS_BUS) and looks at the pins of the board. Button order, DIP defaults and game number come from the .mra
// files; the expected pins are MAME's port bits (bking.cpp).
#include "Vtest_top.h"
#include "Vtest_top___024root.h"
#include <cstdio>
#include <fstream>
#include <functional>
#include <regex>
#include <sstream>
#include <string>
#include <vector>
using namespace std;
static Vtest_top *t; static int n = 0, bad = 0;
static void clk(int k = 1) { while (k--) { t->clk = 0; t->eval(); t->clk = 1; t->eval(); } }
static uint32_t pin(int i) { return t->rootp->test_top__DOT__u__DOT__board__DOT__pins[i]; }
static void ck(const string &what, long got, long want) { n++; if (got != want) { bad++; printf("FAIL %s: %lx, want %lx\n", what.c_str(), got, want); } }
static int word(int v) { t->din = v; clk(2); t->strobe = 1; clk(); t->strobe = 0; clk(2); return t->dout; }
static void uio(int cmd, vector<int> a) { t->uio = 1; clk(2); word(cmd); for (int v : a) word(v); t->uio = 0; clk(3); }
static void fio(int cmd, vector<int> a) { t->fio = 1; clk(2); word(cmd); for (int v : a) word(v); t->fio = 0; clk(3); }
static void frames(int k) { while (k--) { t->vblank_in = 1; clk(8); t->vblank_in = 0; clk(8); } }
static void joy(int pl, uint32_t v) { uio(pl ? 3 : 2, {int(v & 0xffff), int(v >> 16)}); clk(4); }
static void stick(int pl, int x, int y) { uio(0x1a, {pl, (y & 255) << 8 | (x & 255)}); }
static void mouse(int x, int y) { uio(4, {8 | (x < 0) << 4 | (y < 0) << 5, x & 255, y & 255}); clk(4); }
static void status(uint64_t v) { uio(0x1e, {int(v & 0xffff), int(v >> 16 & 0xffff), int(v >> 32 & 0xffff), 0, 0, 0, 0, 0}); clk(4); }
static void file(int index, const vector<int> &d, function<void()> during = [] {}) {
	fio(0x55, {index}); fio(0x53, {1}); fio(0x54, d); during(); fio(0x53, {0}); clk(4);
}
static vector<string> split(const string &s, char c = ',') { vector<string> v; stringstream f(s); string x; while (getline(f, x, c)) v.push_back(x); return v; }
static string find(const string &s, const char *re) { smatch m; return regex_search(s, m, regex(re)) ? m[1].str() : ""; }
static uint32_t switches() { return pin(0) >> 8; }
static int t0[4]; static int track(int i) { return pin(2) >> 8 * i & 255; }
static void mark() { clk(4); for (int i = 0; i < 4; i++) t0[i] = track(i); }
static void moved(const string &what, const char *w) {      // w: + - 0 for x and y of player 1, x and y of player 2
	clk(4); string g; for (int i = 0; i < 4; i++) { int d = (signed char)(track(i) - t0[i]); g += d > 0 ? '+' : d < 0 ? '-' : '0'; }
	n++; if (g != w) { bad++; printf("FAIL %s: %s, want %s\n", what.c_str(), g.c_str(), w); } mark();
}
int main(int argc, char **argv) {
	t = new Vtest_top; t->hard_reset = 1; clk(20); t->hard_reset = 0; clk(20);
	string conf; t->uio = 1; clk(2); word(0x14); for (int i = 0; i < 2000; i++) { int c = word(0) & 255; if (!c) break; conf += c; } t->uio = 0; clk(3);
	vector<string> J = split(find(conf, "J1,([^;]*);")); printf("buttons in the core: %s\n", find(conf, "J1,([^;]*);").c_str());
	ck("DIP menu in CONF_STR", conf.find("DIP;") != string::npos, 1); ck("before any file: switches", switches(), 0x7b007e);
	struct { const char *name; int port, bit, act; } B[] = {{"Start 1P", 1, 0, 0}, {"Start 2P", 1, 1, 0}, {"Coin", 0, 0, 1}, {"Coin 2", 0, 1, 1}, {"Service", 1, 4, 0}, {"Tilt", 1, 5, 0}};
	for (int f = 1; f < argc; f++) {
		stringstream ss; ss << ifstream(argv[f]).rdbuf(); string mra = ss.str(), set = find(mra, "<setname>([^<]*)") + ": ";
		int mod = set == "bking2: " ? 1 : set == "bking3: " ? 2 : 0;
		ck(set + "same button list as the core", split(find(mra, "<buttons names=\"([^\"]*)")) == J, 1);
		ck(set + "game number in the file", stoi(find(mra, "<rom index=\"1\"><part>([0-9A-F]*)"), 0, 16), mod);
		// what the main program does at the start: game number, ROMs, switches
		file(1, {mod}); ck(set + "Birdie King 3 board", pin(1) >> 9 & 1, mod == 2); ck(set + "picture turned", t->rootp->test_top__DOT__u__DOT__screen_rotate__DOT__ccw, mod == 0);
		int c0 = t->rootp->test_top__DOT__u__DOT__board__DOT__rom_count; vector<int> d; for (int i = 0; i < 0x14300; i++) d.push_back((i * 7 + (i >> 8)) & 255);
		file(0, d, [&] { ck(set + "reset while the ROMs are sent", pin(3), 1); }); ck(set + "reset ends", pin(3), 0);
		ck(set + "ROM bytes", t->rootp->test_top__DOT__u__DOT__board__DOT__rom_count - c0, d.size());
		bool same = true; for (size_t i = 0; i < d.size(); i++) same &= t->rootp->test_top__DOT__u__DOT__board__DOT__rom[i] == d[i]; ck(set + "ROM contents", same, 1);
		auto q = split(find(mra, "<switches default=\"([^\"]*)")); vector<int> D(8, 0); for (size_t i = 0; i < q.size(); i++) D[i] = stoi(q[i], 0, 16);
		file(254, D); ck(set + "switches from the file, MAME's defaults", switches(), 0x7b007e); ck(set + "Coin System default is 1 Way", switches() >> 23, 0);
		for (int b = 0; b < 24; b++) { auto e = D; e[b / 8] ^= 1 << b % 8; file(254, e); ck(set + "switch bit " + to_string(b), switches(), 0x7b007e ^ 1 << b); }
		file(254, D);
		for (int pl = 0; pl < 2; pl++) for (auto &b : B) {
			size_t k = 0; while (k < J.size() && J[k] != b.name) k++;
			string w = set + b.name + ", pad " + to_string(pl + 1); ck(w + " in the list", k < J.size(), 1);
			ck(w + " idle", (pin(0) & 255) << 8 | (pin(1) & 255), 0xff);
			auto pins = [] { return (pin(0) & 255) << 8 | (pin(1) & 255); };
			joy(pl, 1u << (4 + k)); int in0 = b.port ? 0 : 1 << b.bit, in1 = b.port ? 0xff ^ 1 << b.bit : 0xff;
			if (k == 2 || k == 3 || k == 6) {        // Coin, Service and Coin 2 give one pulse of 2 pictures, however long they are held
				string g; for (int i = 0; i < 9; i++) { frames(1); int p = pins(); g += p == (in0 << 8 | in1) ? '1' : p == 0xff ? '0' : '?'; }
				ck(w + ": one pulse of 2 pictures, not " + g, g == "110000000", 1);
			}
			else ck(w, pins(), in0 << 8 | in1);
			joy(pl, 0);
		}
	}
	size_t k = 0; while (k < J.size() && J[k] != "Pause") k++;
	auto paused = [] { return long(pin(1) >> 8 & 1); };
	joy(0, 1 << (4 + k)); ck("Pause", paused(), 1); joy(0, 0); ck("Pause stays", paused(), 1); joy(1, 1 << (4 + k)); joy(1, 0); ck("Pause again, pad 2", paused(), 0);
	t->osd = 1; clk(4); ck("OSD pauses", paused(), 1); status(1 << 13); ck("OSD pause switched off", paused(), 0); status(0); t->osd = 0; clk(4); ck("OSD closed", paused(), 0);
	joy(0, 1 << (4 + k)); joy(0, 0); status(1); ck("Reset in the menu", pin(3), 1); status(0); ck("Reset ends", pin(3), 0); ck("Reset ends Pause", paused(), 0);
	uio(1, {2}); clk(4); ck("reset button of the case", pin(3), 1); uio(1, {0}); clk(4); ck("released", pin(3), 0);
	status(1 << 9); ck("Sound: Unfiltered", pin(1) >> 10 & 1, 1); status(0x5a << 16); ck("H and V Position", pin(4), 0x5a); status(0);
	frames(60); mark(); frames(20); moved("nothing pressed", "0000");
	struct { const char *w; int x, y; const char *m; } V[] = {{"right", 1, 0, "+0"}, {"left", -1, 0, "-0"}, {"up", 0, -1, "0+"}, {"down", 0, 1, "0-"}};
	for (int cocktail = 0; cocktail < 2; cocktail++) {
		file(254, {0x7e | cocktail << 7, 0, 0x7b, 0}); string c = cocktail ? "Cocktail, " : "Upright, ";
		for (auto &v : V) {
			string both = string(v.m) + v.m, one = string(v.m) + "00", two = string("00") + v.m;
			for (int pl = 0; pl < 2; pl++) {
				string want = !cocktail ? both : pl ? two : one, p = " " + to_string(pl + 1) + " ";
				mark(); joy(pl, v.x > 0 ? 1 : v.x < 0 ? 2 : v.y > 0 ? 4 : 8); frames(5); joy(pl, 0); frames(2); moved(c + "direction, pad" + p + v.w, want.c_str());
				stick(pl, v.x * 100, v.y * 100); frames(5); stick(pl, 0, 0); frames(2); moved(c + "stick, pad" + p + v.w, want.c_str());
			}
			mark(); mouse(v.x * 40, -v.y * 40); moved(c + "mouse " + v.w, both.c_str());
		}
	}
	int s[4]; for (int i = 0; i < 4; i++) { status(uint64_t(i) << 10); mark(); mouse(40, 0); clk(4); s[i] = (track(0) - t0[0]) & 255; }
	ck("Trackball Speed normal, fast, faster, slow", s[0] << 24 | s[1] << 16 | s[2] << 8 | s[3], 20 << 24 | 30 << 16 | 40 << 8 | 10);
	printf("top level: %d of %d passed\n", n - bad, n); return bad != 0;
}
