// The board with the controls and coin switches of the core.
//   tb rom.bin pictures out_prefix [two=1] [dsw1=] [dsw2=] [rate=] [flip=1] [watch=49,47] [shot=n,n] [vid=1] [hash=1] [shorter=1] press=<ms>:<name>:<length ms>[,...]
// names: r1 l1 d1 u1 b1 s1 t1 c1 q1 (right left down up speed start-1 start-2 coin-50 coin-25), the same with 2 for player 2; pause
#include "Vcocoloco_game.h"
#include "Vcocoloco_game___024root.h"
#include <cstdio>
#include <cstdlib>
#include <map>
#include <set>
#include <sstream>
#include <string>
#include <vector>
typedef unsigned char u8; typedef long long ll; typedef unsigned long long u64;
static const unsigned PAL[8] = {0xffff00,0x00ff00,0x007fff,0xaaff55,0xff7f00,0x00ffff,0xff0000,0xffffff};
int main(int argc, char **argv)
{
	std::map<std::string, std::string> o; for (int i = 4; i < argc; i++) { std::string s = argv[i]; size_t e = s.find('='); o[s.substr(0, e)] = s.substr(e + 1); }
	auto num = [&](const char *k, ll d, int base = 10) { return o.count(k) ? strtoll(o[k].c_str(), 0, base) : d; };
	std::vector<u8> rom(12288); FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, 12288, f) != 12288) return 2; fclose(f);
	long frames = atol(argv[2]); std::string p = argv[3]; FILE *res = fopen((p + ".txt").c_str(), "w"), *hr = num("hash", 0) ? fopen((p + ".ram").c_str(), "w") : 0, *hp = num("hash", 0) ? fopen((p + ".pic").c_str(), "w") : 0, *vid = num("vid", 0) ? fopen((p + ".vid").c_str(), "wb") : 0;
	struct P { ll on, off; int bit; }; std::vector<P> ps; const std::string K = "rldubstcq";
	{ std::istringstream q(o["press"]); std::string s; while (std::getline(q, s, ',')) { char n[16]; ll a, l; if (sscanf(s.c_str(), "%lld:%15[^:]:%lld", &a, n, &l) != 3) return 3; int b = std::string(n) == "pause" ? 40 : (int)K.find(n[0]) + (n[1] == '2' ? 16 : 0); ps.push_back({a * (5000 * DOT), (a + l) * (5000 * DOT), b}); } }
	std::vector<int> w, wl; { std::istringstream q(o["watch"]); std::string s; while (std::getline(q, s, ',')) { w.push_back(strtol(s.c_str(), 0, 16)); wl.push_back(-1); } }
	std::set<long> shots; { std::istringstream q(o["shot"]); std::string s; while (std::getline(q, s, ',')) shots.insert(atol(s.c_str())); }
	auto *t = new Vcocoloco_game; auto *r = t->rootp; auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	t->two_sticks = num("two", 0); t->dsw1 = num("dsw1", 0, 16); t->dsw2 = num("dsw2", 0x10, 16); t->rate = num("rate", 0); t->flip = num("flip", 0); t->h_adj = num("hadj", 0) & 15; t->v_adj = num("vadj", 0) & 15; t->shorter = num("shorter", 0); t->reset = 1;
	for (int i = 0; i < 12288; i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); } t->rom_wr = 0; t->reset = 0;
	auto &ram = r->cocoloco_game__DOT__board__DOT__ram__DOT__mem; auto &gvb = r->cocoloco_game__DOT__board__DOT__gv;
	ll clk = 0, vs0 = 0, hs0 = 0, vsp = 0, hsp = 0, gf = 0, bad = 0, quiet = 0, first = 0; int nv = 0; long fr = 0; bool pvb = 1, pvs = 0, phs = 0, pg = 0; std::vector<u8> img;
	while (fr < frames) {
		if (clk % 1000 == 0) {
			int j = 0, k = 0; bool pa = 0; for (auto &x : ps) if (clk >= x.on && clk < x.off) { if (x.bit == 40) pa = 1; else if (x.bit < 16) j |= 1 << x.bit; else k |= 1 << (x.bit - 16); } t->joy1 = j; t->joy2 = k; t->pause = pa;
			for (size_t i = 0; i < w.size(); i++) if (ram[w[i]] != wl[i]) { fprintf(res, "%8.3f s  %02x = %02x\n", clk / (5e6 * DOT), w[i], ram[w[i]]); wl[i] = ram[w[i]]; }
		}
		bool ce = t->ce_pix; tick(); clk++; if (!ce) continue;
		bool g = gvb >> 8; if (g && !pg) { gf++; if (hr) { u64 q = 1469598103934665603ull; for (int i = 0; i < 0x4000; i++) q = (q ^ ram[i]) * 1099511628211ull; fprintf(hr, "%lld %016llx\n", gf, q); } } pg = g;
		if (t->hsync && !phs) { hsp = clk - hs0; hs0 = clk; } if (t->vsync && !pvs) { ll n = clk - vs0; if (vs0 && vsp && n != vsp) bad++; if (nv < 5) { fprintf(res, "vsync %d at %.3f ms, %.4f Hz since the one before\n", nv, clk / (5e3 * DOT), vs0 ? (5e6 * DOT) / n : 0.0); nv++; } vsp = vs0 ? n : 0; vs0 = clk; } phs = t->hsync; pvs = t->vsync;
		if (!t->hblank && !t->vblank) img.push_back(t->color);
		if (t->vblank && !pvb) {
			if (img.size() == 65536) {
				if (shots.count(fr)) { FILE *g = fopen((p + "_" + std::to_string(fr) + ".ppm").c_str(), "wb"); fprintf(g, "P6\n256 256\n255\n"); for (int y = 0; y < 256; y++) for (int x = 0; x < 256; x++) { u8 k = img[(255 - x) * 256 + y]; unsigned c = k & 8 ? PAL[k & 7] : 0; u8 b[3] = {(u8)(c >> 16), (u8)(c >> 8), (u8)c}; fwrite(b, 1, 3, g); } fclose(g); }
				if (hp) { u64 q = 1469598103934665603ull; bool fl = t->flip; for (int i = 0; i < 65536; i++) { u8 k = img[fl ? 65535 - i : i]; q = (q ^ (k & 8 ? k : 0)) * 1099511628211ull; } fprintf(hp, "%ld %016llx\n", fr, q); }
				if (vid) { for (auto &k : img) if (!(k & 8)) k = 0; fwrite(img.data(), 1, 65536, vid); }
			} else if (fr > 1) fprintf(res, "picture %ld has %zu dots\n", fr, img.size());
			img.clear(); fr++;
		}
		pvb = t->vblank;
	}
	fprintf(res, "%.2f s, hsync %.4f kHz, vsync %.4f Hz (changes of the period %lld), pictures of the game %lld\n", clk / (5e6 * DOT), (5e3 * DOT) / hsp, (5e6 * DOT) / vsp, bad, gf);
	fclose(res); if (hr) { fclose(hr); fclose(hp); } if (vid) fclose(vid); return 0;
}
