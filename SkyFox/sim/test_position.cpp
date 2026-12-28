// H and V Position changed at random moments: every sync pulse must stay whole, none lost and none doubled
#include "Vvideo_timing.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
int main()
{
	auto *t = new Vvideo_timing; long bad = 0, lines = 0, pictures = 0, changes = 0, hrise = 0, vrise = 0; bool hs = 0, vs = 0; int since = 0; srand(1);
	t->ce_pix = 1;
	for (long dot = 0; dot < 448L * 255 * 3000; dot++) {
		if (rand() % 100000 == 0) { t->h_adj = rand() & 15; t->v_adj = rand() & 15; changes++; since = 0; }
		t->clk = 0; t->eval(); t->clk = 1; t->eval();
		if (dot < 448L * 255 * 2) { hs = t->hsync; vs = t->vsync; hrise = vrise = dot; continue; }
		if (t->hsync && !hs) { if (lines++ && (dot - hrise < 448 - 30 || dot - hrise > 448 + 30)) bad++; hrise = dot; }
		if (!t->hsync && hs && lines && dot - hrise != 34) bad++;
		if (t->vsync && !vs) { long p = dot - vrise; if (pictures++ && (p < 448L * 239 || p > 448L * 271)) bad++; vrise = dot; }
		if (!t->vsync && vs && pictures && dot - vrise != 448 * 3) bad++;
		hs = t->hsync; vs = t->vsync;
	}
	printf("%ld changes, %ld lines, %ld pictures, %ld wrong pulses\n", changes, lines, pictures, bad); return bad != 0;
}
