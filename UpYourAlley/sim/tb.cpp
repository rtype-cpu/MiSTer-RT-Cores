// tb rom frames outdir [key=value]: runs the board, writes the same log as cap.lua
//   mame=1 MAME's rules   kludge=1 alleymas as MAME patches it   cin=1 only the name MAME puts in the battery RAM   script=f lines "frame name value"   nv=file 16512 bytes to start with
//   pix=n every n-th picture (0 none)   ram=n memories every n-th   names: b1..b4 start1 start2 coin1 coin2 service y x pause reset
#include "Vtop.h"
#include "Vtop___024root.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <fstream>
#include <map>
#include <sstream>
#include <string>
#include <vector>
#define B(x) r->top__DOT__board__DOT__##x
typedef unsigned char u8; typedef long long ll;
int main(int argc, char **argv)
{
	std::map<std::string, ll> o{{"pix", 1}, {"ram", 1}, {"y", 128}, {"x", 128}};
	std::multimap<long, std::pair<std::string, ll>> sc; std::string nv;
	for (int i = 4; i < argc; i++) {
		std::string s = argv[i]; size_t e = s.find('='); std::string k = s.substr(0, e), v = s.substr(e + 1);
		if (k == "script") { std::ifstream f(v); std::string l; if (!f) return 3; while (std::getline(f, l)) { std::istringstream q(l); long fr; std::string n, x; if (q >> fr >> n >> x) sc.insert({fr, {n, strtoll(x.c_str(), 0, 0)}}); } }
		else if (k == "nv") nv = v; else o[k] = strtoll(v.c_str(), 0, 0);
	}
	std::vector<u8> rom(0x64080); FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) return 2; fclose(f);
	long frames = atol(argv[2]); std::string dir = argv[3];
	FILE *log = fopen((dir + "/log.txt").c_str(), "w"), *ram = popen(("gzip -1 > " + dir + "/ram.gz").c_str(), "w"), *pix = popen(("gzip -1 > " + dir + "/pix.gz").c_str(), "w"), *au = fopen((dir + "/audio.s16").c_str(), "wb");
	auto *t = new Vtop; auto *r = t->rootp;
	auto apply = [&]() { t->as_mame = o["mame"]; t->button = o["b1"] | o["b2"] << 1 | o["b3"] << 2 | o["b4"] << 3; t->start1 = o["start1"]; t->start2 = o["start2"]; t->coin1 = o["coin1"]; t->coin2 = o["coin2"];
		t->service = o["service"]; t->stick_y = o["y"]; t->stick_x = o["x"]; t->pause = o["pause"]; t->reset = o["reset"]; };
	auto tick = [&]() { bool re = t->reset, mp = t->m_tick | re, ms = t->m_step | re, sp = t->s_tick | re, ss = t->s_step | re; t->clk = t->m_clk = t->m_pre = t->s_clk = t->s_pre = 0; t->eval(); t->clk = 1; t->m_pre = mp; t->m_clk = ms; t->s_pre = sp; t->s_clk = ss; t->eval(); };
	{ auto q = sc.equal_range(0); for (auto i = q.first; i != q.second; ++i) o[i->second.first] = i->second.second; }
	apply(); t->reset = 1;
	for (size_t i = 0; i < 0x64000; i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); } t->rom_wr = 0;
	std::vector<u8> n(16512, 0); memcpy(&n[16384], &rom[0x64000], 128);
	if (nv.size()) { f = fopen(nv.c_str(), "rb"); if (!f || fread(n.data(), 1, n.size(), f) != n.size()) return 4; fclose(f); for (int i = 16384; i < 16512; i += 2) std::swap(n[i], n[i + 1]); }    // MAME's file has the bytes of the 93C46 the other way round
	for (int i = 0; i < 16512; i++) { t->nv_we = 1; t->nv_a = i; t->nv_d = n[i]; tick(); } t->nv_we = 0;
	for (int i = 0; i < 64; i++) tick();
	B(h) = 0; B(v) = 240; for (int i = 0; i < o["hold"]; i++) tick();
	apply();
	auto &mram = B(mram__DOT__mem); auto &sram = B(sram__DOT__mem); auto &bat = B(battery__DOT__mem); auto &pal = B(palette__DOT__mem);
	auto &v0 = B(vram__BRA__0__KET____DOT__r__DOT__mem), &v1 = B(vram__BRA__1__KET____DOT__r__DOT__mem), &v2 = B(vram__BRA__2__KET____DOT__r__DOT__mem), &v3 = B(vram__BRA__3__KET____DOT__r__DOT__mem);
	ll clk = 0, acc = 0; long fr = 0; std::vector<u8> img(320 * 240), d; long px = 0, snow = 0; bool kl = o["kludge"] | o["cin"], kn = o["kludge"], tc = o["trace"]; int fix = 0; bool pn = false;
	while (fr < frames) {
		tick(); clk++;
		if (B(mow)) { unsigned a = B(ma) & 255; if (a >= 0xC0 && a < 0xE0 || a >= 0xF0) fprintf(log, "m %lld %02x %02x\n", clk, a, (unsigned)B(mo)); }
		if (tc && B(mor)) fprintf(log, "r %lld %02x\n", clk, (unsigned)B(ma) & 255);
		if (B(m_nmi) != pn) { pn = B(m_nmi); fprintf(log, "N %lld %d\n", clk, pn); }
		if (B(sw) && B(sa) == 0xF803) fprintf(log, "s %lld f803 %02x\n", clk, (unsigned)B(so));
		if (B(snow) && !B(vblank)) snow++;
		if (kl && B(mw) && B(ma) == 0xE0CA && !B(mo)) fix = 3;
		if (fix && !--fix) { if (kn) mram[0xCA] = 1; if (!bat[0]) { bat[0] = 'C'; bat[1] = 'I'; bat[2] = 'N'; } }
		if ((acc += 48000 * 22) >= 315000000) { acc -= 315000000; short s[3] = {(short)t->snd_ay, (short)t->snd_dac0, (short)t->snd_dac1}; fwrite(s, 2, 3, au); }
		if (t->px_we) { img[t->px_y * 320 + t->px_x] = t->px_c; px++; }
		static int late = 0; if (t->px_end) late = 6;
		if (late && !--late) {
			fprintf(log, "F %lld %ld %ld %ld\n", clk, fr, px, snow); px = snow = 0;
			if (o["ram"] && fr % o["ram"] == 0) { d.assign(4096 * 2 + 16384 + 1024 + 65536 + 128, 0); u8 *p = d.data();
				for (int i = 0; i < 4096; i++) *p++ = mram[i]; for (int i = 0; i < 4096; i++) *p++ = sram[i]; for (int i = 0; i < 16384; i++) *p++ = bat[i]; for (int i = 0; i < 1024; i++) *p++ = pal[i];
				for (int i = 0; i < 32768; i++) { *p++ = v0[i] | v1[i] << 4; *p++ = v2[i] | v3[i] << 4; } for (int i = 0; i < 64; i++) { unsigned w = B(eeprom__DOT__mem)[i]; *p++ = w >> 8; *p++ = w; }
				fwrite(d.data(), 1, d.size(), ram); }
			if (o["pix"] && fr % o["pix"] == 0) fwrite(img.data(), 1, img.size(), pix);
			fr++; auto q = sc.equal_range(fr); for (auto i = q.first; i != q.second; ++i) o[i->second.first] = i->second.second; apply();
		}
	}
	fclose(log); pclose(ram); pclose(pix); fclose(au);
	std::vector<u8> e(16512); for (int i = 0; i < 16384; i++) e[i] = bat[i]; for (int i = 0; i < 64; i++) { unsigned w = B(eeprom__DOT__mem)[i]; e[16385 + 2 * i] = w >> 8; e[16384 + 2 * i] = w; }
	f = fopen((dir + "/nvram").c_str(), "wb"); fwrite(e.data(), 1, e.size(), f); fclose(f);
	printf("%ld frames\n", fr);
}
