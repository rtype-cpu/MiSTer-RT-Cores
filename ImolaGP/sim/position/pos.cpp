// frame.sv alone: every H and V Position with and without the panel: whole sync pulses, clear of the picture
#include "Vframe.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
Vframe *t; long clk = 0; int line = 0, x = 0;
long hr, hw, hn, vr, vw, vn, bad, act, per, lastv, first_h, gap_a, gap_b, lastact, lines; bool ph, pv, pb, pvb;
void step() { t->line_start = x == 0; t->line = line; t->clk = 1; t->eval(); t->clk = 0; t->eval(); clk++; if (++x == 3072) { x = 0; line = (line + 1) & 255; }
	if (!t->ce) return;
	if (t->hsync && !ph) { if (hr && clk - hr != 3072) bad++; hr = clk; hn++; if (lastact && !t->vblank && clk - lastact < gap_a) gap_a = clk - lastact; }
	if (!t->hsync && ph) { long w = clk - hr; if (hw && w != hw) bad++; hw = w; }
	if (t->vsync && !pv) { if (vr) per = clk - vr; vr = clk; vn++; if (!t->hsync || ph) bad++; }
	if (!t->vsync && pv) vw = clk - vr;
	if ((t->hsync || t->vsync) && !t->hblank && !t->vblank) bad++;       // sync in the picture
	if (t->vsync && !t->vblank) bad++; if (t->hsync && !t->hblank) bad++;
	if (!t->hblank && pb && !t->vblank) { lines++; if (hr && clk - hr - hw < gap_b) gap_b = clk - hr - hw; }
	if (!t->hblank) lastact = clk;
	ph = t->hsync; pv = t->vsync; pb = t->hblank; }
int main() { t = new Vframe; t->run = 1; int fails = 0; 
	for (int panel = 0; panel < 2; panel++) for (int flip = 0; flip < 2; flip++) for (int i = 0; i < 16; i++) for (int j = 0; j < 16; j++) {
		if (i && j && i != j && flip) continue;
		t->panel_in = panel; t->flip_in = flip; t->h_in = i; t->v_in = j; do step(); while (!(line == 20 && x == 0));
		hr = hw = hn = vr = vw = vn = bad = per = lastact = lines = 0; gap_a = gap_b = 1 << 30; 
		for (long n = 0; n < 786432 * 2; n++) step();
		bool ok = !bad && hn == 512 && vn == 2 && per == 786432 && vw == 3 * 3072 && lines == 480;
		if (!ok) fails++;
		if (!ok || j == 0) printf("panel %d flip %d H %3d V %3d: hsync %.2f us, before it %.2f us, after it %.2f us, vsync %.1f lines, wrong %ld %s\n", panel, flip, i > 7 ? i - 16 : i, j > 7 ? j - 16 : j, hw / 48., gap_a / 48., gap_b / 48., vw / 3072., bad, ok ? "ok" : "FAIL"); }
	printf("%d positions wrong\n", fails); }
