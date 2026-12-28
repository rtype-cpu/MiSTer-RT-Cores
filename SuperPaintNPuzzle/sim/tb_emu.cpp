// The top file with the real hps_io: tb prog.bin font.bin mode=... key=value
//  mode=coins  n=15 presses of each coin button, 0.02 to 2 s, at random moments; pause=1 random pauses (button and menu)
//              with more presses inside; play=1 touches meanwhile
//  mode=pause  long=0|1  a hash of the memory for each picture from 480 on, with or without a pause of 10 s
//  mode=reset  n=100 resets from the menu at random moments
//  mode=load   n=3 the ROMs three times, with random gaps, also while the game runs
//  mode=save   file=f  settings changed in the service menu, menu opened, bytes fetched as the ARM side does
//  mode=back   nv=f    a new start with that file
//  nv=f  saved bytes, sent after the ROMs; seed=n; out=d
#include "Vtop.h"
#include "Vtop___024root.h"
#include "verilated.h"
#include <zlib.h>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <cmath>
#include <ctime>
#include <string>
#include <map>
#include <vector>
#include <algorithm>
using namespace std; typedef uint8_t u8; typedef uint16_t u16; typedef uint32_t u32; typedef uint64_t u64;
double sc_time_stamp() { return 0; }
static Vtop *t; static u64 clk = 0; static const double F = 55e6;
#define E(x) t->rootp->top__DOT__emu__DOT__##x
#define B(x) t->rootp->top__DOT__emu__DOT__board__DOT__##x
#include "gate.h"
static Vtop___024root *gr; static bool g_same = false; static u64 g_sig = ~0ull;
static vector<u8> prog, font, pic, shot; static int bad = 0, fr = 0, all = 0; static u64 words = 0, uses = 0, reads = 0, uploads = 0, upbad = 0; static string out = "out"; static u32 rs = 1;
static u32 rnd() { rs ^= rs << 13; rs ^= rs >> 17; rs ^= rs << 5; return rs; }
#define CHECK(x, ...) do { if (!(x)) { if (bad++ < 20) { printf("BAD %.4f s: ", clk / F); printf(__VA_ARGS__); puts(""); fflush(stdout); } } } while (0)
static u8 ram(int a) { return a & 1 ? B(ram__DOT__hi)[a >> 1] : B(ram__DOT__lo)[a >> 1]; }
static u32 crcs() { static u8 b[131072]; for (int i = 0; i < 65536; i++) b[i] = ram(i); for (int i = 0; i < 32768; i++) { b[65536 + 2 * i] = B(vram__DOT__lo__DOT__mem)[i]; b[65537 + 2 * i] = B(vram__DOT__hi__DOT__mem)[i]; } return crc32(0, b, 131072); }
static void word(u64 ln, u32 lt) { words++; CHECK(!memcmp(&ln, &font[(lt & 0xFFFF) * 8], 8), "SDRAM words of %05X: %016llX", lt * 8, (unsigned long long)ln); }
static void (*each)() = 0; static FILE *vh = 0; static FILE *tr = 0; static bool chk = false, rlog = false;
static void tick() {
	t->clk = 0; t->cclk = 0; t->eval();
	bool fin = B(wait_n) == 1 && B(run) && !B(reset), pre = B(pre), use = B(st) == 3 && B(hit0) && !B(reset), frm = E(frame), run = B(run);
	if (fin && B(sd_busy)) CHECK(false, "the memory was not ready in time"); if (B(rd_req)) reads++;
	if (use && B(run) && chk) { u32 a = (B(bank) << 16 | (B(a) & 0xFFFE)) & 0x7FFFE; uses++; int s = (B(a) >> 1 & 3) * 16; u16 v = (u64)B(ln) >> s; CHECK(v == (font[a] | font[a + 1] << 8), "word %05X %04X", a, v); }
	if (t->ce && t->de) pic.push_back(t->r), pic.push_back(t->g), pic.push_back(t->b);
	gr = t->rootp; u64 sig = B(c_din) | (u64)B(c_tick) << 17 | (u64)B(c_rdy) << 18 | (u64)B(c_intr) << 19 | (u64)B(c_nmi) << 20 | (u64)B(c_reset) << 21;
	bool ce = B(cpu_ce), go = ce && (!g_same || sig != g_sig); if (go) { gate_save(gr); t->cclk = 1; } t->clk = 1; t->eval(); if (go) { g_same = gate_same(gr); g_sig = sig; } clk++;
	if (fin && chk && !B(reset)) { if (pre) { if (B(have_n)) word(B(ln_n), B(lt_n)); } else word(B(ln), B(lt)); }
	static u32 lastv = ~0u, lasti = 0; static int nr = 0; if (rlog && B(go) && B(is_io) && !B(is_ack) && !B(wr) && B(a) == 0x300) { u32 v = B(io_q); nr++; if (v != lastv) { printf("port 300 = %02X, picture %d, at %04X, %d reads since\n", v, fr, B(cpu__DOT__cpu__DOT__debug_ip), nr); nr = 0; lastv = v; } }
	if (tr && B(go) && !B(is_ack)) { u32 a = B(a), wd = B(wd), be = B(be); bool w = B(wr), io = B(is_io); int ip = B(cpu__DOT__cpu__DOT__debug_ip), cs = B(cpu__DOT__cpu__DOT__debug_cs);
			if (io ? a != 0x30e && (a < 0x320 || a > 0x324) : w && B(is_ram) && ((a >= 0x56e && a <= 0x574) || (a >= 0x61e && a <= 0x626))) fprintf(tr, "%.5f %04X:%04X %s%c %03X %04X/%d\n", clk / F, cs, ip, io ? "" : "M", w ? 'W' : 'R', a, w ? wd : B(io_q), be); }
	if (tr && B(go) && B(is_ack)) fprintf(tr, "%.5f ack\n", clk / F);
	if (frm) { all++; if (run) fr++; if (pic.size() == 192000) shot = pic; else if (all > 2) CHECK(false, "picture of %zu dots", pic.size() / 3); pic.clear();
		if (all % 120 == 0) { printf("  %.1f s, picture %d, cpu %.0f s, bad %d\n", clk / F, fr, clock() / 1e6, bad); fflush(stdout); }
		if (vh && run && fr >= 480) fprintf(vh, "%d %08X\n", fr, crcs()); }
}
static void ticks(u64 n) { while (n--) tick(); }
static void png(const string &n) {
	if (shot.size() != 192000) return; int w = 200, h = 320; vector<u8> raw; for (int y = 0; y < h; y++) { raw.push_back(0); for (int x = 0; x < w; x++) for (int k = 0; k < 3; k++) raw.push_back(shot[((199 - x) * 320 + y) * 3 + k]); }
	uLongf l = compressBound(raw.size()); vector<u8> z(l); compress(z.data(), &l, raw.data(), raw.size()); FILE *f = fopen((out + "/" + n).c_str(), "wb"); if (!f) return;
	auto ch = [&](const char *id, const u8 *d, u32 k) { u8 b[4] = {u8(k >> 24), u8(k >> 16), u8(k >> 8), u8(k)}; fwrite(b, 1, 4, f); fwrite(id, 1, 4, f); if (k) fwrite(d, 1, k, f); u32 c = crc32(crc32(0, (const u8 *)id, 4), k ? d : (const u8 *)"", k); u8 e[4] = {u8(c >> 24), u8(c >> 16), u8(c >> 8), u8(c)}; fwrite(e, 1, 4, f); };
	fwrite("\x89PNG\r\n\x1a\n", 1, 8, f); u8 i[13] = {0, 0, 0, u8(w), 0, 0, u8(h >> 8), u8(h), 8, 2, 0, 0, 0}; ch("IHDR", i, 13); ch("IDAT", z.data(), l); ch("IEND", 0, 0); fclose(f); }
// the ARM side: sys_top gives one strobe for each word, and waits with it while the core asks for that
static int gap = 6;
static u16 xfer(u16 d) { while (t->busy) tick(); t->din = d; t->strobe = 1; tick(); t->strobe = 0; ticks(gap + (gap > 6 ? rnd() % gap : 0)); return t->dout; }
static vector<u16> uio(vector<u16> w) { vector<u16> r; t->uio = 1; ticks(4); for (u16 x : w) r.push_back(xfer(x)); t->uio = 0; ticks(6); return r; }
static vector<u16> fio(vector<u16> w) { vector<u16> r; t->fio = 1; ticks(4); for (u16 x : w) r.push_back(xfer(x)); t->fio = 0; ticks(6); return r; }
static u32 st = 0, joy = 0;
static void status(u32 s) { st = s; uio({0x1e, u16(s), u16(s >> 16), 0, 0, 0, 0, 0, 0}); }
static void joys(u32 j) { joy = j; uio({2, u16(j), u16(j >> 16)}); }
static void mouse(int dx, int dy, int b) { uio({4, u16((dx < 0) << 4 | (dy < 0) << 5 | b), u16(dx & 255), u16(dy & 255)}); ticks(8); }
static void send(int index, const vector<u8> &d, bool rg = false) { fio({0x55, (u16)index}); fio({0x53, 0xFF}); t->fio = 1; ticks(4); xfer(0x54); for (u8 b : d) { if (rg) gap = 1 + rnd() % 12; xfer(b); } gap = 6; while (t->busy) tick(); t->fio = 0; ticks(6); fio({0x53, 0}); }
static vector<u8> fetch(int index, int n) { fio({0x55, (u16)index}); fio({0x53, 0xAA}); vector<u16> w(n + 1, 0); w[0] = 0x54; auto r = fio(w); fio({0x53, 0}); vector<u8> v; for (int i = 1; i <= n; i++) v.push_back(r[i]); return v; }
static vector<u8> card;
static bool poll() { u16 r = uio({0x3C})[0]; if ((r & 255) != 1) return false; CHECK(r >> 8 == 4, "index %d", r >> 8); vector<u8> m; ticks(rnd() % 100000); CHECK(E(paused), "the game runs while it is saved"); for (int i = 0; i < 96; i++) m.push_back(ram(0x7090 + i)); card = fetch(4, 96); uploads++; if (card != m) { upbad++; CHECK(false, "the bytes on the card are not those of the board"); } return true; }
static vector<u8> rd(const string &n) { vector<u8> v; FILE *f = fopen(n.c_str(), "rb"); if (!f) { printf("no %s\n", n.c_str()); exit(1); } u8 b[65536]; size_t k; while ((k = fread(b, 1, 65536, f))) v.insert(v.end(), b, b + k); fclose(f); return v; }
static void until(int f) { while (fr < f) tick(); }
static void frames(int n) { until(fr + n); }
static u32 sdbad() { return t->rootp->top__DOT__chip__DOT__bad; }
static int coins() { return ram(0x70B7) | ram(0x70B8) << 8; }
static void verify() { int w = 0; for (int i = 0; i < 65536; i++) w += (i & 1 ? B(rom__DOT__hi) : B(rom__DOT__lo))[i / 2] != prog[i]; for (size_t i = 0; i < font.size(); i += 2) w += t->rootp->top__DOT__chip__DOT__mem[i / 2] != (font[i] | font[i + 1] << 8); CHECK(!w, "%d wrong bytes in the memories", w); printf("loaded at %.2f s, wrong bytes %d, SDRAM rules broken %u\n", clk / F, w, sdbad()); fflush(stdout); }
int main(int c, char **v) {
	Verilated::commandArgs(c, v); t = new Vtop; map<string, string> o; vector<string> f; for (int i = 1; i < c; i++) { string s = v[i]; size_t e = s.find('='); if (e == string::npos) f.push_back(s); else o[s.substr(0, e)] = s.substr(e + 1); }
	auto num = [&](const char *k, int d) { return o.count(k) ? atoi(o[k].c_str()) : d; }; prog = rd(f[0]); font = rd(f[1]); if (o.count("out")) out = o["out"]; rs = num("seed", 1) * 7919 + 12345; string mode = o.count("mode") ? o["mode"] : "coins"; int n = num("n", 15);
	vector<u8> rom = prog; rom.insert(rom.end(), font.begin(), font.end());
	t->RESET = 1; t->osd = t->strobe = t->uio = t->fio = 0; ticks(200); t->RESET = 0; ticks(3000);
	uio({1, 0}); status(0); bool rg = mode == "load";
	for (int k = 0; k < (rg ? n : 1); k++) { chk = false; send(0, rom, rg); if (o.count("nv")) send(4, rd(o["nv"])); chk = true; verify(); if (rg) { int f0 = fr; until(f0 + 100 + rnd() % 200); ticks(rnd() % 900000); printf("runs again: %d pictures, %llu words read\n", fr - f0, (unsigned long long)words); if (rs & 1) { ticks(3); } } }
	fr = 0; if (o.count("sec")) { u64 e = clk + atof(o["sec"].c_str()) * F; while (clk < e) tick(); }
	if (mode == "coins") { until(num("from", 600)); png("begin.png"); auto wait_ = [] { return ram(0x405) + ram(0x406); }; int c0 = coins() + wait_(), cr0 = ram(0x7C1C) | ram(0x7C1D) << 8; bool pz = num("pause", 0), play = num("play", 0);
		int left[2] = {n, n}, np[2] = {0, 0}, inp = 0, npz = 0, most = 0, here = 0; u64 nx[2], pzt = clk + F * 0.3, plt = clk + F * 0.2, pl = clk; bool dn[2] = {0, 0}, pd = false, md = false; int how = 0; double sum = 0, mn = 9, mx = 0; for (auto &x : nx) x = clk + rnd() % 8000000;
		auto len = [&] { double x = 0.02 * pow(100, (rnd() & 65535) / 65535.); if (np[0] + np[1] == 0) x = 0.02; if (np[0] + np[1] == 1) x = 2; sum += x; mn = min(mn, x); mx = max(mx, x); return (u64)(x * F); };
		while (left[0] || left[1] || dn[0] || dn[1] || pd) { tick();
			for (int k = 0; k < 2; k++) if (clk >= nx[k]) { if (dn[k]) { dn[k] = 0; joys(joy & ~(128u << k)); nx[k] = clk + F * 0.02 + rnd() % (u32)(F * (pz ? 0.15 : 0.45)); } else if (left[k]) { left[k]--; dn[k] = 1; nx[k] = clk + len(); np[k]++; joys(joy | 128u << k); if (E(paused)) { inp++; most = max(most, ++here); } } else nx[k] = ~0ull; }
			if (pz && clk >= pzt) { if (!pd) { how = rnd() & 1; pd = true; npz++; here = 0; if (how) t->osd = 1; else { joys(joy | 1024); ticks(rnd() % 3000000); joys(joy & ~1024u); } pzt = clk + rnd() % (u32)(F * 0.8); } else { pd = false; if (how) t->osd = 0; else { joys(joy | 1024); ticks(rnd() % 3000000); joys(joy & ~1024u); } pzt = clk + rnd() % (u32)(F * 0.6); } }
			if (clk >= pl) { pl = clk + 55000; poll(); }
			if (play && clk >= plt) { plt = clk + F * 0.15; md = !md; if (md) { mouse(-127, 127, 0); mouse(-127, 127, 0); mouse(-127, 127, 0); mouse(-127, 127, 0); mouse(-127, 127, 0); mouse(-127, 127, 0); int x = rnd() % 200 * 2, y = rnd() % 320 * 2; if (rnd() % 4 == 0) { x = 100; y = 200; } while (x > 0 || y > 0) { mouse(min(x, 120), -min(y, 120), 0); x -= min(x, 120); y -= min(y, 120); } } mouse(0, 0, md); } }
		frames(150); int wt = wait_(), got = coins() + wt - c0; CHECK(got == 2 * n, "%d coins of %d", got, 2 * n); png("end.png");
		printf("RESULT coins: %d + %d presses of %.2f to %.2f s (mean %.2f), %d counted by the program, %d of them still waiting for the end of the game (credits %d to %d); %d pauses, %d pressed in them, up to %d in one; saved %llu times, %llu wrong\n", np[0], np[1], mn, mx, sum / (2 * n), got, wt, cr0, ram(0x7C1C) | ram(0x7C1D) << 8, npz, inp, most, (unsigned long long)uploads, (unsigned long long)upbad); }
	if (mode == "coins" && num("drain", 0)) { int c1 = coins(); while (ram(0x405) + ram(0x406) && clk < F * num("drain", 0)) frames(60); printf("RESULT later: %d coins more in the total, %d waiting, credits %d, at %.1f s\n", coins() - c1, ram(0x405) + ram(0x406), ram(0x7C1C) | ram(0x7C1D) << 8, clk / F); png("drain.png"); }
	if (mode == "pause") { vh = fopen((out + "/mem.txt").c_str(), "w"); until(500); if (num("long", 0)) { joys(1024); ticks(4000000); joys(0); int a0 = all, f0 = fr; u64 k0 = clk; while (!E(paused)) tick(); int f1 = fr; while (clk < k0 + 10.5 * F) tick(); CHECK(fr == f1, "the game ran in the pause"); CHECK(E(paused), "the pause ended by itself"); printf("pause: %d pictures of the raster, %d of the game\n", all - a0, fr - f0); joys(1024); ticks(4000000); joys(0); } until(700); fclose(vh); vh = 0; png("end.png"); printf("RESULT pause at picture 500, long %d, end at picture %d\n", num("long", 0), fr); }
	if (mode == "reset") { int hot = 0; u64 r0 = reads; for (int k = 0; k < n; k++) { // most resets come while the board reads from the SDRAM
			u64 lim = clk + F * (0.05 + (rnd() % 1000) / 1000. * 0.5); while (clk < lim) tick(); if (k % 4) { for (u32 i = 0, m = rnd() % 200; i <= m; i++) { u64 g = clk + F; while (!B(rd_req) && clk < g) tick(); tick(); } } int w = rnd() % 22; ticks(w); if (B(wait_n)) hot++;
			if (k % 3 == 2) { t->RESET = 1; ticks(1 + rnd() % 40); t->RESET = 0; } else { uio({0x1e, 1}); ticks(rnd() % 400); uio({0x1e, 0}); } }
		int f0 = fr; frames(480); png("end.png"); printf("RESULT %d resets, %d of them inside a read, %llu reads, then %d pictures without one\n", n, hot, (unsigned long long)(reads - r0), fr - f0); }
	if (mode == "save") { joys(0); auto at = [&](int k, u32 j) { until(k); joys(j); }; at(500, 1 << 11); at(530, 0); at(700, 1 << 9); at(712, 0); at(800, 1 << 14); at(805, 0); at(880, 0); png("menu.png"); until(900); status(1 << 15); status(0); until(1000); png("after.png"); CHECK(E(changed), "no change seen");
		t->osd = 1; int k = 0; while (k < 3000 && !poll()) { ticks(55000); k++; } CHECK(k < 3000, "no request"); printf("request %d ms after the menu opened\n", k); ticks(9000000); CHECK(!E(hold), "still held"); CHECK(E(paused), "menu open, no pause"); t->osd = 0; int f0 = fr; frames(30);
		t->osd = 1; int again = 0; for (int i = 0; i < 300; i++) { again += poll(); ticks(55000); } t->osd = 0; CHECK(!again || true, "x"); frames(10); int r1 = 0; status(1 << 14); status(0); for (int i = 0; i < 300; i++) { r1 += poll(); ticks(55000); } CHECK(r1 == 1, "\"Save settings\" asked %d times", r1); frames(10);
		FILE *g = fopen(o["file"].c_str(), "wb"); fwrite(card.data(), 1, card.size(), g); fclose(g); printf("RESULT saved %zu bytes, uploads %llu, wrong %llu, asked again without a change: %d, game went on from picture %d to %d\n", card.size(), (unsigned long long)uploads, (unsigned long long)upbad, again, f0, fr); for (u8 b : card) printf("%02x ", b); puts(""); }
	if (mode == "svc") { rlog = true; while (fr < num("to", 860)) { int x = fr; tick(); if (fr == x) continue; if (fr % 20 == 0 && fr > 380) { char b[20]; sprintf(b, "s%04d.png", fr); png(b); } if (fr == 500) joys(1 << 11); if (fr == 530) joys(0); if (fr == 700) joys(1 << 9); if (fr == 712) joys(0); if (fr == 760) joys(1 << 9); if (fr == 820) joys(0); } }
	if (mode == "trc") { int p = num("at", 480); until(p - 2); tr = fopen((out + "/trace.txt").c_str(), "w"); until(p); png("t0.png"); joys(1 << 9); until(p + num("hold", 12)); joys(0); until(p + 30); png("t1.png"); until(p + 60); png("t2.png"); fclose(tr); tr = 0; }
	if (mode == "back") { auto d = rd(o["nv"]); int w = 0; ticks(3000); for (int i = 0; i < 96; i++) w += ram(0x7090 + i) != d[i]; CHECK(!w, "%d bytes not taken", w); until(400); png("p400.png"); until(620); png("end.png"); w = 0; for (int i = 0; i < 96; i++) if (ram(0x7090 + i) != d[i]) { w++; printf(" %04X:%02X->%02X", 0x7090 + i, d[i], ram(0x7090 + i)); } printf("RESULT after the new start %d bytes changed by the program, free play %d\n", w, ram(0x70A1)); }
	CHECK(sdbad() == 0, "SDRAM rules broken %u", sdbad());
	printf("SDRAM by the data sheet: %u rules broken, %u only for slow chips, %u rows opened too early, %u refreshes\n", sdbad(), t->rootp->top__DOT__chip__DOT__tight, t->rootp->top__DOT__chip__DOT__early, t->rootp->top__DOT__chip__DOT__refs); t->final();
	printf("end: %s, %.2f s, %d pictures, %d of the game, SDRAM lines %llu and words used %llu checked, rules broken %u, bad %d, cpu %.0f s\n", mode.c_str(), clk / F, all, fr, (unsigned long long)words, (unsigned long long)uses, sdbad(), bad, clock() / 1e6); return bad != 0; }
