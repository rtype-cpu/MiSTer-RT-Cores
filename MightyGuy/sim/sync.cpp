// Every H and V Position: length, number and place of the sync pulses
#include "Vvideo_timing.h"
#include <cstdio>
int main() { auto *t = new Vvideo_timing; int bad = 0; long n = 0; t->ce_pix = 1;
	auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	for (int a = 0; a < 256; a++) { t->h_adj = a & 15; t->v_adj = a >> 4;
		for (int i = 0; i < 2 * 384 * 263; i++) tick();
		int hs = 0, hw = 0, vs = 0, vw = 0, in = 0; bool ph = t->hsync, pv = t->vsync; long lastv = -1, lasth = -1; int per = 0;
		for (int i = 0; i < 3 * 384 * 263; i++) { tick(); hw += t->hsync; vw += t->vsync;
			if (t->hsync && !ph) { hs++; if (lasth >= 0 && i - lasth != 384) per++; lasth = i; }
			if (t->vsync && !pv) { vs++; if (lastv >= 0 && i - lastv != 384 * 263) per++; lastv = i; }
			if ((t->hsync && !t->hblank && t->h > 0) || (t->vsync && !t->vblank)) in++; ph = t->hsync; pv = t->vsync; }
		bool ok = hs == 3 * 263 && hw == 29 * hs && vs == 3 && vw == 3 * 384 * vs && !in && !per; n += ok;
		if (!ok) { bad++; printf("h %d v %d: %d pulses %d, %d pulses %d, in picture %d, period %d\n", a & 15, a >> 4, hs, hw, vs, vw, in, per); } }
	printf("%ld of 256 positions: 263 line pulses of 29 dots, one picture pulse of 3 lines, all in the blanking\n", n); return bad != 0; }
