// Every H and V Position with Outer Edges hidden and shown: is each sync pulse whole, and how far from the picture is it
#include "Vvideo_timing.h"
#include <cstdio>
#include <algorithm>
int main() {
	auto *t = new Vvideo_timing; auto tick = [&] { t->ce_pix = 1; t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	int bad = 0, n = 0, before = 999, after = 999, vbefore = 999, vafter = 999;
	for (int wide = 0; wide < 2; wide++) for (int va = 0; va < 16; va++) for (int ha = 0; ha < 16; ha++) {
		t->wide = wide; t->h_adj = ha; t->v_adj = va; for (int i = 0; i < 2 * 83840; i++) tick();     // taken by now
		int h = 0, lh = 0, bh = 999, ah = 999, over = 0, hs = 0, badh = 0, vs = 0, lv = 0, badv = 0, since = -1, sv = -1, bv = 999, av = 999, dots = 0; bool oh = t->hsync, ov = t->vsync, od = false; int fall = -1, vfall = -1;
		for (int i = 0; i < 3 * 83840; i++) {
			tick(); bool de = !t->hblank && !t->vblank, s = t->hsync, v = t->vsync; dots += de; over += de && (s || v);
			if (s) lh++; if (v) lv++;
			if (de) since = sv = i;
			if (de && !od) { if (fall >= 0) ah = std::min(ah, i - fall); if (vfall >= 0) { av = std::min(av, (i - vfall) / 320); vfall = -1; } }
			if (s && !oh) { hs++; if (since >= 0) bh = std::min(bh, i - since - 1); }
			if (!s && oh) { if (i > 24 && lh != 24) badh++; lh = 0; fall = i; }
			if (v && !ov) { vs++; bv = std::min(bv, (i - sv - 1) / 320); }
			if (!v && ov) { if (lv != 1280) badv++; lv = 0; vfall = i; }
			oh = s; ov = v; od = de;
		}
		bool ok = !over && !badh && !badv && hs == 3 * 262 && vs == 3 && dots == 3 * 224 * (wide ? 256 : 240); n++; bad += !ok;
		if (!ok || !va) printf("wide %d H %3d V %3d: %s, %d blank dots before the pulse, %d after\n", wide, ha > 7 ? ha - 16 : ha, va > 7 ? va - 16 : va, ok ? "ok" : "BAD", bh, ah);
		before = std::min(before, bh); after = std::min(after, ah); vbefore = std::min(vbefore, bv); vafter = std::min(vafter, av);
	}
	printf("%d settings, %d bad; at least %d dots before and %d after the horizontal pulse, %d and %d lines at the vertical one\n", n, bad, before, after, vbefore, vafter);
	return bad != 0;
}
