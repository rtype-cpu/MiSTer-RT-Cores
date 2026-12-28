// The finished game module with its controls: coin switches, dial, plunger, sound, picture position.
//   tb rom.bin <milliseconds> <prefix> [script=<file>] [dsw=<hex>] [shot=<ms,ms,..>] [wav=1]
// script lines: "millisecond signal value"; signals: right left down up putt course start coin1 coin2 slam ax ay
//   spin (one packet of so many counts) div reverse stickpull service guess tune flip h v pause reset loadrom
// The picture is watched from the first clock on, so also while the ROMs load and during a reset.
#include "Vminigolf_game.h"
#include "Vminigolf_game___024root.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <fstream>
#include <map>
#include <sstream>
#include <string>
#include <vector>
#define B(x) r->minigolf_game__DOT__board__DOT__##x
typedef unsigned char u8; typedef long long ll;
int main(int argc, char **argv)
{
	if (argc < 4) return 2;
	std::map<std::string, std::string> o; for (int i = 4; i < argc; i++) { std::string s = argv[i]; size_t e = s.find('='); o[s.substr(0, e)] = s.substr(e + 1); }
	std::vector<u8> rom(0x4600); FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) return 2; fclose(f);
	ll ms = atoll(argv[2]); std::string p = argv[3]; 
#ifdef REAL   // the clock of the core, 8 per dot
	const ll MS = 48384; const double US = 48.384, LN = 3072, DT = 8;
#else
	const ll MS = 18144; const double US = 18.144, LN = 1152, DT = 3;
#endif
	
	const char *jn[10] = {"right","left","down","up","putt","course","start","coin1","coin2","slam"};
	std::multimap<ll, std::pair<std::string,int>> sc; if (o.count("script")) { std::ifstream s(o["script"]); std::string l; while (std::getline(s, l)) { std::istringstream q(l); ll t; std::string n; int v; if (q >> t >> n >> v) sc.insert({t, {n, v}}); } }
	std::multimap<ll, int> shots; { std::istringstream q(o["shot"]); std::string s; while (std::getline(q, s, ',')) shots.insert({atoll(s.c_str()), 0}); }
	auto *t = new Vminigolf_game; auto *r = t->rootp; FILE *log = fopen((p + ".txt").c_str(), "w"), *au = o.count("wav") ? fopen((p + ".s16").c_str(), "wb") : 0;
	t->dsw = o.count("dsw") ? strtol(o["dsw"].c_str(), 0, 16) : 0x40; t->tune_on = 1; t->reset = 1; int load = 0;
	auto &ram = B(ram__DOT__mem);
	if (o.count("fill")) { long s = atol(o["fill"].c_str()); for (int i = 0; i < 1024; i++) { s = (s * 1103515245L + 12345) & 0x7fffffff; ram[i] = (s >> 16) & 255; } }   // random contents at power-on
	FILE *rd = o.count("dump") ? fopen((p + ".ram").c_str(), "wb") : 0;   // dump=1: the RAM at every picture
	ll touch_h = 0, touch_v = 0, be = 0, hse = 0, ve = 0, vse = 0, b_hf = 0, b_hb = 0, b_vf = 0, b_vb = 0, l_hf = 0, l_hb = 0, l_vf = 0, l_vb = 0; bool ohb = 0, ovb = 0;
	ll clk = 0, now = 0, hs0 = 0, vs0 = 0, at = 0; bool phs = 0, pvs = 0; std::map<ll, ll> hp, vp; ll hw0 = 0, vw0 = 0; std::map<ll, ll> hw, vw; std::vector<u8> img, last; bool pvb = 0; int shots_left = -1, aim = -1, d2 = 0; ll amax = 0, amin = 0, spk = 0; int ps = 0; ll coins[2] = {0}; int pc = 0; bool first = true; ll firstv = 0; int pol = -1;
	// pauses=<seed>: random pauses; the script then runs in game time, so nothing of the game may differ. wall=1: script in real time all the same
	// moves=<seed>: random picture positions all the time. writes=1: every write of the program with its game time
	const bool rp = o.count("pauses"), wall = o.count("wall"), rm = o.count("moves"); unsigned rng = rp ? atoi(o["pauses"].c_str()) * 7919 + 1 : rm ? atoi(o["moves"].c_str()) * 7919 + 1 : 1;
	auto rnd = [&](int n) { rng = rng * 1103515245u + 12345u; return int((rng >> 8) % n); };
	ll g = 0, pt = rp ? 300 * MS + rnd(100) * MS : -1, np = 0, npc = 0, mt = rm ? 200 * MS : -1, nm = 0; FILE *wf = o.count("writes") ? fopen((p + ".writes").c_str(), "w") : 0;
	std::vector<u8> pa, pb; ll pbad = 0, pok = 0; bool ov = 1; ll gdone = -1;
	while (now < ms) {
		if (clk == pt) { t->pause = !t->pause; if (t->pause) { np++; if (t->joy & 0x180 || r->minigolf_game__DOT__coin) npc++; } pt = clk + (t->pause ? 1 + rnd(150 * MS) : 1 + rnd(400 * MS)); }
		if (clk == mt) { int k = rnd(3); if (k != 1) t->h_adj = rnd(16); if (k != 0) t->v_adj = rnd(16); nm++; mt = clk + 1 + rnd(60 * MS); }
		if ((rp && !wall ? g : clk) % MS == 0 && (rp && !wall ? g : clk) != gdone) {
			gdone = rp && !wall ? g : clk; now = gdone / MS; auto q = sc.equal_range(now);
			for (auto i = q.first; i != q.second; ++i) {
				std::string n = i->second.first; int v = i->second.second; bool ok = false; for (int k = 0; k < 10; k++) if (n == jn[k]) { t->joy = v ? t->joy | 1 << k : t->joy & ~(1 << k); ok = true; }
				if (ok) continue; if (n == "ax") t->ana_x = v; else if (n == "ay") t->ana_y = v; else if (n == "spin") { t->spin = v; t->spin_strobe = 1; } else if (n == "div") t->spin_div = v; else if (n == "reverse") t->reverse = v;
				else if (n == "stickpull") t->stick_pull = v; else if (n == "service") t->service = v; else if (n == "guess") t->guess_on = v; else if (n == "tune") t->tune_on = v; else if (n == "flip") t->flip = v; else if (n == "h") t->h_adj = v & 15; else if (n == "v") t->v_adj = v & 15;
				else if (n == "pause") t->pause = v; else if (n == "reset") t->reset = v; else if (n == "loadrom") { load = 1; t->reset = 1; } else { fprintf(log, "unknown %s\n", n.c_str()); return 3; }
			}
			int s = ram[0x3d5], a = ram[0x3ba] & 63; if (s != shots_left) fprintf(log, "%lld ms: shots left %d\n", now, shots_left = s); if (a != aim) fprintf(log, "%lld ms: aim %d\n", now, aim = a);
			int cn = B(latch) >> 6 & 1; if (cn && !pc) coins[0]++; pc = cn;
		}
		if (load && clk % 8 == 0) { if (load > (int)rom.size()) { load = 0; t->rom_wr = 0; t->reset = 0; } else { t->rom_wr = 1; t->rom_addr = load - 1; t->rom_data = rom[load - 1]; load++; } }
		bool ce = t->ce_pix; if (!r->minigolf_game__DOT__hold_all) g++; t->clk = 0; t->eval();
		if (wf && B(ce_cpu) && B(cpu_we)) fprintf(wf, "%lld %04x %02x\n", g, B(a), B(cpu_do));
		int cb = t->color; bool hb0 = t->hblank, vb0 = t->vblank; if (ce && !hb0 && !vb0) pb.push_back(cb); t->clk = 1; t->eval(); clk++; t->spin_strobe = 0;
		if (B(snd_wr)) { fprintf(log, "%lld ms: sound %02x\n", now, B(snd_data)); if (B(snd_data) == 0x76) fprintf(log, "%lld ms: strength %d\n", now, ram[0x3b3] | ram[0x3b4] << 8); }
		int sp = B(latch) >> 4 & 1; if (sp != ps) spk++; ps = sp;
		if (au && (at += 48000) >= MS * 1000) { at -= MS * 1000; short a = t->audio; fwrite(&a, 2, 1, au); } if ((short)t->audio > amax) amax = (short)t->audio; if ((short)t->audio < amin) amin = (short)t->audio;
		if (!ce) continue;
		{	// Borders between picture and sync, one log line whenever they change; a sync pulse that touches the picture is counted
			bool hb = t->hblank, vb = t->vblank;
			if (t->hsync && !hb) touch_h++; if (t->vsync && !vb) touch_v++;
			if (hb && !ohb) be = clk; if (t->hsync && !phs) b_hf = clk - be; if (!t->hsync && phs) hse = clk; if (!hb && ohb) b_hb = clk - hse;
			if (vb && !ovb) { ve = clk; } if (t->vsync && !pvs) b_vf = clk - ve; if (!t->vsync && pvs) vse = clk;
			if (!vb && ovb) { b_vb = clk - vse; if (b_hf != l_hf || b_hb != l_hb || b_vf != l_vf || b_vb != l_vb) fprintf(log, "%lld ms: borders h %d v %d: dots before sync %.0f after %.0f, lines before %.2f after %.2f\n", now, (int)t->h_adj, (int)t->v_adj, b_hf / DT, b_hb / DT, b_vf / LN, b_vb / LN); l_hf = b_hf; l_hb = b_hb; l_vf = b_vf; l_vb = b_vb; }
			ohb = hb; ovb = vb;
		}
		if (t->hsync && !phs) { if (hs0) hp[clk - hs0]++; hs0 = clk; } if (!t->hsync && phs) hw[clk - hs0]++; if (t->vsync && !pvs) { if (vs0) vp[clk - vs0]++; else firstv = clk; vs0 = clk; } if (!t->vsync && pvs) vw[clk - vs0]++; phs = t->hsync; pvs = t->vsync;
		if (!t->hblank && !t->vblank) { img.push_back(t->color); pa.push_back(t->color); }
		if (vb0 && !ov) { if (pa.size() == 256 * 224) { if (pa == pb) pok++; else { pbad++; fprintf(log, "%lld ms: picture %lld read before the clock edge differs (%zu, %zu dots)\n", now, pok + pbad, pb.size(), pa.size()); } } pa.clear(); pb.clear(); } ov = vb0;
		if (t->vblank && !pvb) { if (rd) fwrite(&ram[0], 1, 1024, rd); if (img.size() == 256 * 224) last = img; img.clear();
			while (!shots.empty() && shots.begin()->first <= now) { ll k = shots.begin()->first; shots.erase(shots.begin()); FILE *g = fopen((p + "_" + std::to_string(k) + ".pgm").c_str(), "wb"); fprintf(g, "P5\n224 256\n255\n"); for (int y = 0; y < 256; y++) for (int x = 0; x < 224; x++) { int c = last[x * 256 + 255 - y]; fputc(c == 0 ? 0 : c == 1 ? 128 : 255, g); } fclose(g); } }
		pvb = t->vblank;
	}
	fprintf(log, "milliseconds %lld  coin counter %lld  loudspeaker switched %lld  sound %lld..%lld\nfirst vertical sync after %.1f ms\n", ms, coins[0], spk, amin, amax, firstv / (double)MS);
	fprintf(log, "pauses %lld, of them with a coin %lld  positions %lld  pictures read before and after the clock edge: equal %lld different %lld\n", np, npc, nm, pok, pbad); if (wf) fclose(wf);
	auto pr = [&](const char *n, std::map<ll,ll> &m, double u) { fprintf(log, "%s:", n); for (auto &x : m) fprintf(log, " %.3f x %lld", x.first / u, x.second); fprintf(log, "\n"); };
	fprintf(log, "sync inside the picture, clocks: line sync %lld picture sync %lld\n", touch_h, touch_v);
	pr("lines, us", hp, US); pr("line sync, us", hw, US); pr("pictures, lines", vp, LN); pr("picture sync, lines", vw, LN);
	fclose(log); if (au) fclose(au); return 0;
}
