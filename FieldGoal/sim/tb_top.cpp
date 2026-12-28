// The complete top level (module emu) with the framework replaced by stubs.sv
// tb rom.bin game dsw2(hex) shared(0/1) seconds | tb rom.bin pos
#include "Vemu.h"
#include "Vemu___024root.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <vector>
#include <string>
typedef uint32_t u32;
static Vemu *t; static Vemu___024root *r; static long n = 0;
#define H(x) r->emu__DOT__hps_io__DOT__##x
static bool ohs, ovs; static long lh, lv, badl, badv, badb, hw, vw, hsoff, vsoff, hbs, vbs; static long lines;
static void ck() {
	t->CLK_50M = 0; t->eval(); t->CLK_50M = 1; t->eval(); n++;
	bool hb = r->emu__DOT__arcade_video__DOT__hb, vb = r->emu__DOT__arcade_video__DOT__vb; static bool ohb, ovb;
	if (hb && !ohb) hbs = n; if (vb && !ovb) vbs = n; ohb = hb; ovb = vb;
	if (t->VGA_HS && !ohs) { if (lh && n - lh != 2560) badl++; lh = n; hsoff = n - hbs; lines++; } if (!t->VGA_HS && ohs) hw = n - lh; ohs = t->VGA_HS;
	if (t->VGA_VS && !ovs) { if (lv && n - lv != 2560 * 262) badv++; lv = n; vsoff = n - vbs; } if (!t->VGA_VS && ovs) vw = n - lv; ovs = t->VGA_VS;
	if ((t->VGA_HS && !hb) || (t->VGA_VS && !vb)) badb++;
}
int main(int c, char **v) {
	t = new Vemu; r = t->rootp; for (long i = 0; i < 2560 * 262 * 3L; i++) ck();          // before anything is loaded
	auto wr = [&](int a, int d) { H(ad) = a; H(dat) = d; H(wr) = 1; ck(); H(wr) = 0; for (int i = 0; i < 30; i++) ck(); };
	bool game = !strcmp(v[2], "game"); int d2 = game ? strtol(v[3], 0, 16) : 0x31;
	H(dl) = 1; H(idx) = 0; FILE *f = fopen(v[1], "rb"); int ch, a = 0; while ((ch = fgetc(f)) != EOF) wr(a++, ch); fclose(f); H(idx) = 254; wr(0, 0x5d); wr(1, d2); H(dl) = 0;
	for (long i = 0; i < 2560 * 262 * 3L; i++) ck();
	printf("before, during and after loading: uneven lines %ld, uneven pictures %ld, sync outside the blank part %ld; line %ld clocks\n", badl, badv, badb, 2560L);
	if (!game) {
		int bad = 0, sets = 0; 
		for (int vv = 0; vv < 12; vv++) for (int h = 0; h < 16; h++) {
			H(st) = h << 16 | vv << 20; for (long i = 0; i < 2560 * 262 * 2L; i++) ck();
			badl = badv = badb = 0; long l0 = lines; for (long i = 0; i < 2560 * 262 * 2L; i++) ck();
			int hh = h < 8 ? h : h - 16, v2 = vv < 8 ? vv : vv - 12;
			// sync begins 16 dots after the picture ends in the middle position, 2 dots each step; vertically 6 lines, 1 line each step
			long eh = (16 + 2 * hh) * 8; double ev = vsoff / 2560.; bool ok = !badl && !badv && !badb && hw == 128 && vw == 2560 * 8 && hsoff == eh && lines - l0 == 524;
			sets++; if (!ok) { bad++; } if (!ok || !vv || !h) printf("H %d V %d: uneven %ld %ld, outside %ld, width %ld clocks and %.2f lines, start %.1f dots and %.2f lines after the picture%s\n", hh, v2, badl, badv, badb, hw, vw / 2560., hsoff / 8., ev, ok ? "" : "  FAULT");
		}
		printf("RESULT %d positions through the menu, %d with a fault\n", sets, bad); return 0;
	}
	bool shared = atoi(v[4]); int secs = atoi(v[5]); H(st) = shared << 14; bool table = d2 & 0x40;
	std::vector<u32> pic(256 * 240); int fr = 0, x = 0, y = -1; bool hb = 1, ovb = 0; int step = 0, wait = 0, lastp = -1, start = 0; int ok[2][8] = {}, wrong[2][8] = {};
	const char *names[8] = {"button right", "button left", "spinner +", "spinner -", "stick right", "stick left", "paddle up", "paddle down"};
	while (fr < secs * 60) {
		ck(); if (!r->emu__DOT__arcade_video__DOT__ce) continue;
		bool h = r->emu__DOT__arcade_video__DOT__hb, vb = r->emu__DOT__arcade_video__DOT__vb;
		if (h || vb) hb = 1; else { if (hb) { hb = 0; y++; x = 0; } if (y < 240 && x < 256) pic[y * 256 + x] = t->VGA_R << 16 | t->VGA_G << 8 | t->VGA_B; x++; }
		if (vb && !ovb) {
			fr++; y = -1; hb = 1;
			H(j0) = H(j1) = 0; if ((fr >= 420 && fr < 432) || (fr >= 480 && fr < 492)) H(j0) = 1 << 6; if (fr >= 540 && fr < 552) H(j0) = 1 << 5;
			int p = r->emu__DOT__board__DOT__snd2 & 1; bool turned = p && table;
			// the player: a block of 24 lines in the column of its middle, seen upright. Position from the left as this player sees it
			// (its middle part is the only thing there with 12 to 16 lit lines; while it is redrawn the last position counts)
			static int last = -1; { int col = turned ? 8 + 255 - 226 : 8 + 226, run = 0; for (int j = 9; j < 235; j++) { u32 q = pic[j * 256 + col]; if (q != 0x007900 && q != 0) run++; else { if (run >= 12 && run <= 16) last = turned ? j - 8 : 239 - (j - 8); run = 0; } } }
			auto pos = [&] { return last; };
			int q = pos();
			if (p != lastp) { step = 0; wait = 0; lastp = p; start = -1; }
			if (fr > 600 && r->emu__DOT__board__DOT__ball_y && q >= 0) {
				if (wait == 0) { start = q; }
				bool first = !p || shared; auto &j = first ? H(j0) : H(j1); auto &oj = first ? H(j1) : H(j0); auto &an = first ? H(a0) : H(a1); auto &pd = first ? H(p0) : H(p1); auto &sp = first ? H(s0) : H(s1);
				static int stick = 0; bool right = !(step & 1);
				if (step < 2) { j |= right ? 1 : 2; oj |= right ? 2 : 1; }                    // the other player turns the other way
				else if (step < 4) { if (wait < 12) sp = (sp ^ 0x100) & 0x100 | (right ? 6 : 0xfa); }
				else if (step < 6) an = right ? 100 : 156;
				else if (step < 8) pd = right ? 230 : 20;
				if (getenv("TRACE")) printf("  %d step %d wait %d racket %d values %d %d ball %d\n", fr, step, wait, q, r->emu__DOT__board__DOT__pad1, r->emu__DOT__board__DOT__pad2, r->emu__DOT__board__DOT__ball_y);
				if (++wait == 18) { int e = pos(); int d = e - start; bool good = right ? d > 0 : d < 0; if (step < 8) { (good ? ok : wrong)[p][step]++; printf("picture %d: player %d, %s: from %d to %d (value to the game %d)%s\n", fr, p + 1, names[step], start, e, p ? r->emu__DOT__board__DOT__pad2 : r->emu__DOT__board__DOT__pad1, good ? "" : "  WRONG"); } step = (step + 1) % 8; wait = 0; }
			}
		}
		ovb = vb;
	}
	int g = 0, w = 0; for (int p = 0; p < 2; p++) { printf("player %d:", p + 1); for (int s = 0; s < 8; s++) { printf(" %s %d/%d", names[s], ok[p][s], ok[p][s] + wrong[p][s]); g += ok[p][s]; w += wrong[p][s]; } printf("\n"); }
	printf("RESULT %s, %s: %d moves in the right direction, %d wrong; uneven lines %ld, pictures %ld\n", table ? "table" : "upright", shared ? "shared control" : "own controls", g, w, badl, badv);
}
