// Every H and V Position value of the menu: sync periods and widths, sync only while the picture is blank
#include "Vfgoal_board.h"
#include <cstdio>
int main() {
	auto *t = new Vfgoal_board; long n = 0; int bad = 0, sets = 0; t->reset = 1; t->in1 = 0x7f;
	auto ck = [&] { t->clk = 0; t->eval(); t->clk = 1; t->eval(); n++; };
	for (int vi = 0; vi < 12; vi++) for (int h = -8; h < 8; h++) {
		int v = vi < 8 ? vi : vi - 12; t->h_adj = h & 15; t->v_adj = v & 15; bool ohs = t->hsync, ovs = t->vsync; long lh = 0, lv = 0; int lines = 0, frames = 0, e = 0; long hw = 0, vw = 0;
		long s0 = n; while (n - s0 < 2560L * 262 * 2) { ck(); ohs = t->hsync; ovs = t->vsync; }     // settle
		int minl = 1e9, maxl = 0;
		s0 = n; long blank = 0; while (n - s0 < 2560L * 262 * 3) { ck();
			if (t->hsync && !ohs) { if (lh && n - lh != 2560) e |= 1; lh = n; lines++; } if (!t->hsync && ohs && lh && n - lh != 128) e |= 2; ohs = t->hsync;
			if (t->vsync && !ovs) { if (lv && n - lv != 2560 * 262) e |= 4; lv = n; frames++; } if (!t->vsync && ovs && lv && n - lv != 2560 * 8) e |= 8; ovs = t->vsync;
			if (t->hsync && !t->hblank) e |= 16; if (t->vsync && !t->vblank) e |= 32; }
		if (frames != 3 && frames != 2) e |= 64;
		sets++; if (e) { bad++; printf("h %d v %d: error %d\n", h, v, e); } }
	printf("RESULT %d positions, %d with a fault\n", sets, bad); return 0;
}
