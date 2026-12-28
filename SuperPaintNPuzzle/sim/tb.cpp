// Test bench. tb prog.bin font.bin key=value ...
//  log=f     (objr) events of the patched MAME: ports and interrupts come from there; writes and memory are compared
//  sec=n     seconds of the game; script=f  lines "frame what value" (in0 in1 in2 coin2 press x y pause mame flip h v ptr)
//  out=d     folder; shots=a,b,c frames to save; ev=f  events of this run, in the form of the log of MAME
//  nv=f      saved bytes to begin with; nvo=f  saved bytes at the end; wav=f  sound, 48 kHz; vh=f  a hash of each frame
//  rp=seed   random pauses; mame=1 the timers wired as in MAME
#include "Vtop.h"
#include "Vtop___024root.h"
#include "verilated.h"
#include <zlib.h>
#include <cstdio>
#include <ctime>
#include <cstdlib>
#include <cstring>
#include <string>
#include <map>
#include <vector>
#include <algorithm>
using namespace std; typedef uint8_t u8; typedef uint32_t u32; typedef uint64_t u64;
double sc_time_stamp() { return 0; }
static Vtop *t; static u64 clk = 0;
#define B(x) t->rootp->top__DOT__board__DOT__##x
#define C(x) t->rootp->top__DOT__board__DOT__cpu__DOT__cpu__DOT__##x
#define V(x) t->rootp->top__DOT__board__DOT__video__DOT__##x
#include "gate.h"
static Vtop___024root *gr; static bool g_same = false, g_off = false; static u64 g_sig = ~0ull, g_n = 0;
static void rise() { // the processor gets no clock when the last one, with the same inputs, changed nothing in it
	gr = t->rootp; u64 sig = B(c_din) | (u64)B(c_tick) << 17 | (u64)B(c_rdy) << 18 | (u64)B(c_intr) << 19 | (u64)B(c_nmi) << 20 | (u64)B(c_reset) << 21;
#ifdef REPLAY
	sig |= (u64)gr->top__DOT__r_rp_at << 23 | (u64)gr->top__DOT__r_rp_intr << 55 | (u64)gr->top__DOT__r_rp_nmi << 56;
#endif
	if (!B(cpu_ce) && !g_off) { t->clk = 1; t->eval(); return; }
	bool go = !g_same || sig != g_sig || g_off; if (go) { if (!g_off) gate_save(gr); t->cclk = 1; g_n++; } t->clk = 1; t->eval(); if (go && !g_off) { g_same = gate_same(gr); g_sig = sig; } }
static void step() { t->clk = 0; t->cclk = 0; t->eval(); rise(); clk++; }
static vector<u8> rd(const string &n) { vector<u8> v; FILE *f = fopen(n.c_str(), "rb"); if (!f) { printf("no %s\n", n.c_str()); exit(1); } u8 b[65536]; size_t k; while ((k = fread(b, 1, 65536, f))) v.insert(v.end(), b, b + k); fclose(f); return v; }
static void png(const string &n, const vector<u8> &p, int w, int h) {
	vector<u8> raw; for (int y = 0; y < h; y++) { raw.push_back(0); raw.insert(raw.end(), &p[y * w * 3], &p[y * w * 3] + w * 3); }
	uLongf l = compressBound(raw.size()); vector<u8> z(l); compress(z.data(), &l, raw.data(), raw.size()); FILE *f = fopen(n.c_str(), "wb"); if (!f) return;
	auto ch = [&](const char *id, const u8 *d, u32 k) { u8 b[4] = {u8(k >> 24), u8(k >> 16), u8(k >> 8), u8(k)}; fwrite(b, 1, 4, f); fwrite(id, 1, 4, f); if (k) fwrite(d, 1, k, f); u32 c = crc32(crc32(0, (const u8 *)id, 4), k ? d : (const u8 *)"", k); u8 e[4] = {u8(c >> 24), u8(c >> 16), u8(c >> 8), u8(c)}; fwrite(e, 1, 4, f); };
	fwrite("\x89PNG\r\n\x1a\n", 1, 8, f); u8 i[13] = {0, 0, u8(w >> 8), u8(w), 0, 0, u8(h >> 8), u8(h), 8, 2, 0, 0, 0}; ch("IHDR", i, 13); ch("IDAT", z.data(), l); ch("IEND", 0, 0); fclose(f); }
static u32 cram(int) { static u8 b[65536];
	for (int i = 0; i < 32768; i++) { b[2 * i] = B(ram__DOT__lo)[i]; b[2 * i + 1] = B(ram__DOT__hi)[i]; }
	return crc32(0, b, 65536); }
static u32 cvram() { static u8 b[65536]; for (int i = 0; i < 32768; i++) { b[2 * i] = B(vram__DOT__lo__DOT__mem)[i]; b[2 * i + 1] = B(vram__DOT__hi__DOT__mem)[i]; } return crc32(0, b, 65536); }
struct Ev { char k; u32 ic, vec, ram, vram; bool crc; u32 port, val; double tm; string l; };
static FILE *lf; static vector<Ev> cpuq, irq; // port events and interrupts, read ahead
static size_t pi = 0, ii = 0; static bool eof = false;
static void more() { char s[200]; if (pi > 100000) { cpuq.erase(cpuq.begin(), cpuq.begin() + pi); pi = 0; } if (ii > 100000) { irq.erase(irq.begin(), irq.begin() + ii); ii = 0; }
	while (!eof && (cpuq.size() - pi < 20000 || irq.size() - ii < 2000)) { if (!fgets(s, 200, lf)) { eof = true; break; } if (!strchr(s, '\n')) { eof = true; break; } Ev e{}; e.k = s[0]; char at[32]; e.l = s; e.l.pop_back();
		if (s[0] == 'T') continue;
		if (s[0] == 'N') { sscanf(s + 2, "%u %31s %lf", &e.ic, at, &e.tm); e.vec = 2; irq.push_back(e); }
		else if (s[0] == 'I') { int n = sscanf(s + 2, "%u %31s %x %lf %x %x", &e.ic, at, &e.vec, &e.tm, &e.ram, &e.vram); e.crc = n == 6; irq.push_back(e); }
		else { sscanf(s + 2, "%x %x", &e.port, &e.val); cpuq.push_back(e); } } }
int main(int c, char **v) {
	Verilated::commandArgs(c, v); t = new Vtop; map<string, string> o; vector<string> f;
	for (int i = 1; i < c; i++) { string s = v[i]; size_t e = s.find('='); if (e == string::npos) f.push_back(s); else o[s.substr(0, e)] = s.substr(e + 1); }
	auto prog = rd(f[0]), font = rd(f[1]); double sec = o.count("sec") ? atof(o["sec"].c_str()) : 10; string out = o.count("out") ? o["out"] : ".";
	vector<pair<int, pair<string, int>>> scr; if (o.count("script")) { FILE *s = fopen(o["script"].c_str(), "r"); char l[200], w[50]; int a, b, d; while (s && fgets(l, 200, s)) { b = d = 0; int k = sscanf(l, "%d %49s %i %i", &a, w, &b, &d); if (k < 2) continue; string u = w;
		if (u == "touch") { scr.push_back({a, {"x", (49 * d + 15) / 16 + 20}}); scr.push_back({a, {"y", 38 + (47 * (b + 1) + 9) / 10}}); scr.push_back({a, {"press", 1}}); scr.push_back({a, {"px", b}}); scr.push_back({a, {"py", d}}); }
		else if (u == "up") scr.push_back({a, {"press", 0}}); else scr.push_back({a, {w, b}}); } fclose(s); }
	stable_sort(scr.begin(), scr.end(), [](auto &a, auto &b) { return a.first < b.first; });
	vector<int> shots; { string s = o["shots"]; char *p = &s[0]; while (*p) { shots.push_back(strtol(p, &p, 10)); if (*p) p++; } }
	FILE *ev = o.count("ev") ? fopen(o["ev"].c_str(), "w") : 0, *wav = o.count("wav") ? fopen(o["wav"].c_str(), "wb") : 0, *vh = o.count("vh") ? fopen(o["vh"].c_str(), "w") : 0;
	g_off = o.count("nogate"); t->reset = 1; t->pause = 0; t->as_mame = o.count("mame") ? 1 : 0; t->h_adj = t->v_adj = 0; t->in0 = t->in1 = t->in2 = t->coin2 = t->press = 0; t->touch_x = t->touch_y = 512; t->flip = 0; t->ptr_on = 0; t->ptr_x = 100; t->ptr_y = 160; t->ptr_rgb = 0xFFFFFF; t->nv_we = 0; t->ld_wr = 0;
	int every = o.count("every") ? atoi(o["every"].c_str()) : 0; int bad = 0; auto err = [&](const string &s) { if (bad++ < 20) printf("BAD %s\n", s.c_str()); };
	while (!t->ready) step();
	auto load = [&](u32 a, u8 d) { while (t->ld_wait) step(); t->ld_a = a; t->ld_d = d; t->ld_wr = 1; step(); t->ld_wr = 0; step(); };
	if (o.count("ld")) { for (size_t i = 0; i < prog.size(); i++) load(i, prog[i]); for (size_t i = 0; i < font.size(); i++) load(0x10000 + i, font[i]); while (t->ld_wait) step(); }
	else { for (size_t i = 0; i < prog.size(); i++) (i & 1 ? B(rom__DOT__hi) : B(rom__DOT__lo))[i / 2] = prog[i]; for (size_t i = 0; i < font.size(); i += 2) t->rootp->top__DOT__chip__DOT__mem[i / 2] = font[i] | font[i + 1] << 8; }
	if (o.count("nv")) { auto n = rd(o["nv"]); for (int i = 0; i < 96; i++) { t->nv_a = i; t->nv_d = n[i]; t->nv_we = 1; step(); t->nv_we = 0; step(); } }
	for (int i = 0; i < 9; i++) step(); while (!t->frame) step(); u32 seed = o.count("rp") ? atoi(o["rp"].c_str()) : 0; bool rp = seed;
#ifdef REPLAY
	lf = fopen(o["log"].c_str(), "r"); if (!lf) { puts("no log"); return 1; } more();
#endif
	printf("ROMs loaded, clock %llu\n", (unsigned long long)clk); t->reset = 0; u64 c0 = clk, act = 0, ic = 0, nw = 0, nr = 0, ncrc = 0, npause = 0; int fr = 0; size_t si = 0; bool goq = false, evq = false, go_done = false; vector<u8> pic; pic.reserve(320 * 200 * 3); double wa = 0; long wsum = 0; int wn = 0; double tl = 0; int pleft = 0; bool stop = false;
	u32 tr0 = 0, tr1 = 0, trl = 0, trn = 0; if (o.count("trace")) sscanf(o["trace"].c_str(), "%u,%u", &tr0, &tr1);
	if (wav) { u8 h[44] = {0}; fwrite(h, 1, 44, wav); }
	while (!stop && act < sec * 55e6) {
#ifdef REPLAY
		if (irq.size() - ii < 500 || cpuq.size() - pi < 500) { more(); if (irq.size() <= ii + 2 || cpuq.size() <= pi + 2) { puts("end of the log"); break; } }
		const Ev &e = irq[ii]; t->rp_intr = e.k == 'I'; t->rp_nmi = e.k == 'N'; t->rp_at = e.ic;
		static u8 vecq = 0; t->rp_vec = vecq; { size_t k = pi; while (k < cpuq.size() && cpuq[k].k != 'R') k++; t->rp_q = k < cpuq.size() ? cpuq[k].val : 0; }
#endif
		t->clk = 0; t->cclk = 0; t->eval();
		bool go = B(go), run = B(run), evs = C(event_dispatch) && !C(event_software); bool wr = B(wr), ii_ = B(is_io), ia = B(is_ack); u32 a = B(a), wd = B(wd), be = B(be), iq = B(io_q); bool ret = C(profile_retire_fire) && B(cpu_ce) && !C(event_active); bool se = t->ce_pix && !t->hblank && !t->vblank;
		if (se) { u32 p = t->rgb; pic.push_back(p >> 16); pic.push_back(p >> 8); pic.push_back(p); }
		bool frm = t->frame;
		if (B(sd_busy) && B(wait_n) == 1 && run) err("the memory was not ready in time");
		if (run) act++;
		if (go && ii_ && !ia) {
			u32 val = be == 3 ? wd : be & 1 ? wd & 255 : wd >> 8, rv = iq;
#ifdef REPLAY
			const Ev &q = cpuq[pi++]; if (q.k != (wr ? 'W' : 'R') || q.port != a) { char s[200]; sprintf(s, "port %c %03X %X, MAME %s, at %04X:%04X, instruction %llu of MAME time", wr ? 'W' : 'R', a, val, q.l.c_str(), C(debug_cs), C(debug_ip), (unsigned long long)ic); err(s); if (bad > 5) stop = true; }
			else if (wr && q.val != val) { char s[200]; sprintf(s, "write %03X %X, MAME %X at %04X:%04X", a, val, q.val, C(debug_cs), C(debug_ip)); err(s); if (bad > 5) stop = true; }
			rv = q.val;
#endif
			if (wr) nw++; else nr++;
			if (ev) { if (wr) fprintf(ev, "W %03X %X\n", a, val); else fprintf(ev, "R %03X %X\n", a, rv); }
		}
		if (go && ia && !B(is_io) && ev) fprintf(ev, "A\n");
		if (evs && !evq && B(cpu_ce)) {
			u32 k = C(event_kind);
#ifdef REPLAY
			if ((k == 3) != (irq[ii].k == 'N')) err("kind of interrupt"); tl = irq[ii].tm; ic = irq[ii].ic;
			if (irq[ii].crc) { u32 r = cram(0), w = cvram(); ncrc++; if (r != irq[ii].ram || w != irq[ii].vram) { char s[200]; sprintf(s, "memory at %.3f s, instruction %llu: %08X %08X, MAME %s", tl, (unsigned long long)ic, r, w, irq[ii].l.c_str()); err(s); if (bad > 40 || o.count("dump")) { stop = true; printf("memory check %llu\n", (unsigned long long)ncrc); if (o.count("dump")) { FILE *d = fopen(o["dump"].c_str(), "wb"); for (int i = 0; i < 32768; i++) { fputc(B(ram__DOT__lo)[i], d); fputc(B(ram__DOT__hi)[i], d); } fclose(d); } } } }
			vecq = irq[ii].vec; ii++;
#endif
			if (ev) { fprintf(ev, "%c %llu %04X:%04X %.7f", k == 3 ? 'N' : 'I', (unsigned long long)ic, C(debug_cs), C(debug_ip), act / 55e6); if (o.count("crc")) fprintf(ev, " %08X %08X", cram(0), cvram()); fputc('\n', ev); }
		}
		if (B(cpu_ce)) evq = evs;
#ifndef REPLAY
		if (ret) ic++;
#endif
		if (wav && run) { wsum += (int16_t)t->audio; wn++; wa += 48000; if (wa >= 55e6) { wa -= 55e6; int16_t s = wsum / wn; fwrite(&s, 2, 1, wav); wsum = wn = 0; } }
		rise(); clk++;
#ifdef REPLAY
		if (tr1 && ret) { trn = B(rp_n); } if (tr1 && B(rp_n) != trl) { trl = B(rp_n); if (trl >= tr0 && trl < tr1) printf("T %u %04X:%04X %04X %04X %04X %04X %04X\n", trl, C(debug_cs), C(debug_ip), C(debug_flags), C(register_state)[0] & 0xFFFF, C(register_state)[1] >> 16, C(register_state)[0] >> 16, C(register_state)[1] & 0xFFFF); if (trl >= tr1) stop = true; }
#endif
		if (frm) {
			if (pleft == 0) { while (si < scr.size() && scr[si].first <= fr) { string w = scr[si].second.first; int x = scr[si].second.second; si++;
				if (w == "in0") t->in0 = x; else if (w == "in1") t->in1 = x; else if (w == "in2") t->in2 = x; else if (w == "coin2") t->coin2 = x; else if (w == "press") t->press = x; else if (w == "x") t->touch_x = x; else if (w == "y") t->touch_y = x; else if (w == "pause") t->pause = x; else if (w == "flip") t->flip = x; else if (w == "h") t->h_adj = x; else if (w == "v") t->v_adj = x; else if (w == "ptr") t->ptr_on = x; else if (w == "px") t->ptr_x = x; else if (w == "py") t->ptr_y = x; } 
			if (pic.size() == 320 * 200 * 3) { if (vh) fprintf(vh, "%d %08lX\n", fr, crc32(0, pic.data(), pic.size())); if (find(shots.begin(), shots.end(), fr) != shots.end() || (every && fr % every == 0)) { char n[300]; sprintf(n, "%s/f%05d.png", out.c_str(), fr); png(n, pic, 320, 200); } } else if (fr > 1) err("size of the picture " + to_string(pic.size() / 3));
			fr++; }
			pic.clear();
			if (rp) { if (pleft) { pleft--; if (!pleft) t->pause = 0; } else { seed = seed * 1103515245 + 12345; if ((seed >> 16) % 20 == 0) { pleft = 1 + (seed >> 24) % 9; t->pause = 1; npause++; } } }
			if (fr % (sec < 2 ? 2 : 60) == 0 && !pleft) { printf("frame %d, %.2f s, %d bad, log %.2f s, at %04X:%04X ic %llu cpu %.1f s\n", fr, act / 55e6, bad, tl, C(debug_cs), C(debug_ip), (unsigned long long)ic, clock() / 1e6); fflush(stdout); }
		}
	}
	printf("end: %.2f s of the board, %d frames, %.2f s of the log, %llu writes, %llu reads, %llu memory checks, %llu pauses, sdram rules broken %u, refreshes %u, bad %d, last at %04X:%04X\n", act / 55e6, fr, tl, (unsigned long long)nw, (unsigned long long)nr, (unsigned long long)ncrc, (unsigned long long)npause, t->rootp->top__DOT__chip__DOT__bad, t->rootp->top__DOT__chip__DOT__refs, bad, C(debug_cs), C(debug_ip));
	printf("processor clocked %.1f %%\n", 100.0 * g_n / clk); printf("ram %08X vram %08X\n", cram(0), cvram()); if (pic.size()) {}
	if (o.count("nvo")) { FILE *n = fopen(o["nvo"].c_str(), "wb"); for (int i = 0; i < 96; i++) fputc(i & 1 ? B(ram__DOT__hi)[0x3848 + i / 2] : B(ram__DOT__lo)[0x3848 + i / 2], n); fclose(n); }
	if (o.count("dump")) { FILE *d = fopen(o["dump"].c_str(), "wb"); for (int i = 0; i < 32768; i++) { fputc(B(ram__DOT__lo)[i], d); fputc(B(ram__DOT__hi)[i], d); } fclose(d); }
	if (wav) { u32 n = ftell(wav) - 44; u32 h[11] = {0x46464952, n + 36, 0x45564157, 0x20746d66, 16, 0x00010001, 48000, 96000, 0x00100002, 0x61746164, n}; fseek(wav, 0, 0); fwrite(h, 4, 11, wav); fclose(wav); }
	if (ev) fclose(ev); if (vh) fclose(vh); return bad != 0; }
