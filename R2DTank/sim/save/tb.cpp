// Saving as MiSTer's Main does it (menu.cpp, mra_loader.cpp, user_io.cpp of 27 December 2026).
//   tb rom.bin out-prefix nvm-in|- nvm-out coins1 coins2 [check] [service] [edge]
// 1. Loads as Main does: status[0] = 1, ROM as index 0, .nvm file as index 4, switches as index 254, status[0] = 0.
// 2. Presses the coin buttons, opens the menu, asks for an upload (3C) and reads the 8 bytes.
// edge: the menu opens within clocks of a counter write, and the counters are read while the game wants to
// change them, with the menu's pause on and off.
// 3. Checks the bytes against the core's memory, that nothing is asked for a second time and that Reset keeps them.
#include "Vsavetop.h"
#include "Vsavetop___024root.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>
#include <vector>
#define B(x) r->savetop__DOT__emu__DOT__board__DOT__##x
static Vsavetop *t; static Vsavetop___024root *r; static int bad = 0; static long frames = 0; static int old = 0;
static void tick() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); int l = B(line); if (l == 224 && old != 224) frames++; old = l; }
static void run(long n) { long e = frames + n; while (frames < e) tick(); }
static int spi(int w) { t->io_din = w; tick(); t->io_strobe = 1; tick(); t->io_strobe = 0; tick(); int q = t->io_dout; for (int i = 0; i < 6; i++) tick(); return q; }
static void fpga(bool on) { t->io_fpga = on; for (int i = 0; i < 4; i++) tick(); }
static void uio(bool on) { t->io_uio = on; for (int i = 0; i < 4; i++) tick(); }
static void set_index(int i) { fpga(1); spi(0x55); spi(i); fpga(0); }
static void transfer(int v) { fpga(1); spi(0x53); spi(v); fpga(0); }
static void send(int idx, const std::vector<unsigned char> &d) { set_index(idx); transfer(0xff); fpga(1); spi(0x54); for (int c : d) spi(c); fpga(0); transfer(0); }
static std::vector<unsigned char> receive(int idx, int n) { std::vector<unsigned char> d; set_index(idx); transfer(0xaa); fpga(1); spi(0x54); while (n--) d.push_back(spi(0)); fpga(0); transfer(0); return d; }
static int st = 0;
static void status0(int v) { uio(1); spi(0x1e); spi(v | st); for (int i = 1; i < 8; i++) spi(0); uio(0); }
static void joy(int v) { uio(1); spi(0x02); spi(v); spi(0); uio(0); }
static int check_upload() { uio(1); int q = spi(0x3c); uio(0); return q; }
static std::string hex(const std::vector<unsigned char> &d) { std::string s; char b[4]; for (int c : d) { snprintf(b, 4, "%02x", c); s += b; } return s; }
static std::vector<unsigned char> nv() { std::vector<unsigned char> d; for (int i = 0; i < 8; i++) d.push_back(B(nv)[i]); return d; }
static void want(bool ok, const char *w) { printf("  %s: %s\n", ok ? "ok" : "WRONG", w); if (!ok) bad++; }
static std::vector<unsigned char> file(const char *n) { std::vector<unsigned char> d; FILE *f = fopen(n, "rb"); if (!f) { perror(n); exit(2); } int c; while ((c = fgetc(f)) != EOF) d.push_back(c); fclose(f); return d; }
static void dump(const std::string &n) { FILE *f = fopen(n.c_str(), "wb"); for (int i = 0; i < 0x4000; i++) fputc(B(ram__DOT__mem)[i], f); for (int c : nv()) fputc(c, f); fclose(f); }
static void coins(int bit, int n) { for (int i = 0; i < n; i++) { joy(1 << bit); run(6); joy(0); run(34); } }

int main(int argc, char **argv)
{
	t = new Vsavetop; r = t->rootp; auto rom = file(argv[1]); std::string pre = argv[2];
	bool has = strcmp(argv[3], "-"); std::vector<unsigned char> in(8, 0); if (has) in = file(argv[3]);
	int c1 = atoi(argv[5]), c2 = atoi(argv[6]); bool chk = false, svc = false, edge = false;
	for (int i = 7; i < argc; i++) { chk |= !strcmp(argv[i], "check"); svc |= !strcmp(argv[i], "service"); edge |= !strcmp(argv[i], "edge"); }
	t->reset = 1; for (int i = 0; i < 100; i++) tick(); t->reset = 0;
	status0(1); send(0, rom); if (has) send(4, in);
	std::vector<unsigned char> sw(8, 0); sw[0] = 0x2f; sw[2] = 0xff; send(254, sw);
	want(nv() == in, "memory after loading is the saved file"); printf("  loaded  %s\n", hex(nv()).c_str());
	if (has) { t->osd = 1; for (int i = 0; i < 50; i++) tick(); want(check_upload() == 0, "menu asks for nothing right after loading"); t->osd = 0; tick(); }
	status0(0); run(640);
	want(nv() == in, "unchanged when the title is reached");
	coins(7, c1); coins(8, c2); run(20);
	printf("  %d + %d coins: %s, %ld pictures\n", c1, c2, hex(nv()).c_str(), frames);
	want(check_upload() == 0, "nothing asked for before the menu opens");
	auto now = nv(); t->osd = 1; for (int i = 0; i < 2000; i++) tick();
	int q = check_upload(); want(q == (c1 + c2 ? 0x0401 : 0), "menu asks for the upload of index 4 if there was a coin");
	auto d = receive(4, 8); want(d == now && nv() == now, "the 8 bytes read are the core's memory, which stays");
	printf("  saved   %s\n", hex(d).c_str()); FILE *f = fopen(argv[4], "wb"); fwrite(d.data(), 1, 8, f); fclose(f);
	want(check_upload() == 0, "asked for only once"); t->osd = 0; run(3); t->osd = 1; for (int i = 0; i < 2000; i++) tick();
	want(check_upload() == 0, "opening the menu again asks for nothing"); t->osd = 0; run(5);
	if (svc) { joy(1 << 9); run(60); dump(pre + ".mem"); joy(0); run(30); }
	if (chk) {
		coins(7, 1); t->osd = 1; for (int i = 0; i < 2000; i++) tick(); want(check_upload() == 0x0401, "a later coin asks again"); t->osd = 0;
		now = nv(); status0(1); run(2); status0(0); run(600); want(nv() == now, "Reset keeps the counters");
	}
	if (edge) for (int off = 0; off < 2; off++) {
		st = off ? 0x2000 : 0; status0(0); int n = 0, asked = 0, same = 0, stood = 0, again = 0, right = 0;
		for (int k = 0; k < 12; k++) {
			// one coin; the menu opens k clocks after the first write that changes a counter
			joy(1 << 7); long e = frames + 30; while (!B(nv_change) && frames < e) tick();
			for (int i = 0; i < k; i++) tick();
			t->osd = 1; tick(); tick(); tick(); n++; asked += check_upload() == 0x0401;
			auto m = nv(); auto d = receive(4, 8); same += d == nv() && (off || d == m); t->osd = 0; joy(0); run(34);
			// one more coin, with an upload that begins just before the counter changes and lasts 3 pictures
			t->osd = 1; for (int i = 0; i < 50; i++) tick(); check_upload(); t->osd = 0; run(2);
			if (off) {
				auto b = nv(); t->osd = 1; for (int i = 0; i < 50; i++) tick(); joy(1 << 7);
				set_index(4); transfer(0xaa); auto s = nv(); run(12); fpga(1); spi(0x54); std::vector<unsigned char> x; for (int i = 0; i < 8; i++) { x.push_back(spi(0)); run(1); } fpga(0);
				stood += x == s && nv() == s; transfer(0); run(10); joy(0); run(30); right += nv() != b;
				t->osd = 0; run(2); t->osd = 1; for (int i = 0; i < 50; i++) tick(); again += check_upload() == 0x0401; t->osd = 0; run(2);
			}
		}
		printf("  edge, menu pause %s: %d openings, %d asked, %d equal", off ? "off" : "on", n, asked, same);
		if (off) printf(", %d long reads of one moment, %d counted after it, %d asked for again", stood, right, again); printf("\n");
		want(asked == n && same == n && (!off || (stood == n && right == n && again == n)), "every change near the opening is saved or asked for again");
	}
	printf("%s, %ld pictures\n", bad ? "FAILED" : "PASSED", frames); return bad != 0;
}
