// tb seed changes original [narrow, 3 = changes too]: retime.sv alone. The board's side draws pictures of noise, H/V Position changes at random moments.
#include "Vretime.h"
#include <algorithm>
#include <cstdio>
#include <cstdlib>
#include <map>
#include <random>
typedef unsigned char u8; typedef long long ll;
// noise; every second picture coarse with few colours, so that lines are often equal
static u8 pic(ll f, int x, int y) { int m = f & 7, k = m == 3 ? 1 : m == 5 ? 1 : m == 7 ? 3 : 255; if (m == 5) x >>= 2; if (m == 7) { x >>= 3; y >>= 1; } if (m == 1) { x >>= 4; y >>= 1; } unsigned long long h = f * 0x9E3779B97F4A7C15ull + y * 320 + x; h ^= h >> 31; h *= 0xBF58476D1CE4E5B9ull; return (h >> 40) & k; }
#include "carve.h"
int main(int argc, char **a)
{
	std::mt19937 r(atoi(a[1])); int want = atoi(a[2]); auto *t = new Vretime; t->original = a[3] && atoi(a[3]); t->flip = r() & 1; const int nw = argc > 4 ? atoi(a[4]) : 0; t->narrow = nw % 3;
	const int tot = t->original ? 424 : 456, lines = t->original ? 256 : 262; ll clk = 0, next = 5000000, f = 0; int bh = 0, bv = 240, div = 0, n = 0, flips = 0;
	std::map<ll, ll> line, hw, vw, vper, front, back; ll lh = -1, hr = 0, vr = -1, hbl = 0, hsf = 0; bool ph = 0, pv = 0, pb = 1, pvb = 1; int ox = 0, oy = 0; ll shown = 0, whole = 0, bad = 0, wrongw = 0, wrongh = 0, dark = 0, inact = 0; ll few = 0, nh = 0, nv = 0, shift = 0;
	std::vector<u8> out(320 * 240); bool fl = t->flip, fl0 = fl;
	while (n < want || clk < next + 5000000) {
		// just before the edge
		if (t->ce) {
			bool hs = t->hsync, vs = t->vsync, hb = t->hblank, vb = t->vblank; bool on = clk > 4000000;
			if (hs && !ph) { if (lh >= 0 && on) line[clk - lh]++; if (on) front[clk - hbl]++; lh = hr = clk; nh++; }
			if (!hs && ph) { if (on) hw[clk - hr]++; hsf = clk; }
			if (vs && !pv) { if (vr >= 0 && on) vper[clk - vr]++; vr = clk; nv++; } if (!vs && pv && on) vw[clk - vr]++;
			if (!hb && pb && on) back[clk - hsf]++;
			if (hb && !pb) hbl = clk;
			if (on && (hs || vs) && !hb && !vb) inact++;
			if (on && (hb || vb) && t->c) dark++;
			if (!hb && !vb) { if (ox < 320 && oy < 240) out[oy * 320 + ox] = t->c; ox++; }
			if (hb && !pb && ox) { if (on && ox != 320) wrongw++; ox = 0; oy++; }
			if (vb && !pvb) { if (on) { shown++; if (oy != 240 && oy != 230) wrongh++; if (oy == 230) few++; bool ok = false; static u8 full[76800], cut[76800]; const int nr = oy;
				for (ll k = f; k >= f - 4 && !ok; k--) for (int q = 0; q < 2 && !ok; q++) { if (out[0] != pic(k, q ? 319 : 0, q ? 239 : 0)) continue; for (int i = 0; i < 76800; i++) full[i] = pic(k, i % 320, i / 320); if (nr == 230) carve(full, cut, q); else memcpy(cut, full, 76800); ok = true; for (int i = 0; i < nr * 320 && ok; i++) ok = out[i] == cut[q ? nr * 320 - 1 - i : i]; }
				if (ok) whole++; else bad++; } oy = 0; }
			ph = hs; pv = vs; pb = hb; pvb = vb;
		}
		if (clk == next && n < want) { next += 1 + r() % 1900000; n++; if (nw == 3 && r() % 3 == 0) t->narrow = r() % 3; else if (r() & 1) t->h_adj = r() & 15; else t->v_adj = r() & 15; }
		bool ce = t->ce; t->clk = 0; t->eval();
		t->clk = 1; t->eval(); clk++;
		t->px_we = t->px_end = 0;
		if (ce) { if (bh < 320 && bv < 240) { t->px_we = 1; t->px_x = bh; t->px_y = bv; t->px_c = pic(f, bh, bv); } if (++bh == 424) { bh = 0; bv = (bv + 1) & 255; if (bv == 240) f++; } }
		div = (div + 1) & 7; t->ce = div == 0; t->px_end = t->ce && bh == 423 && bv == 239; t->eval();
	}
	auto p = [](const char *s, std::map<ll, ll> &m) { printf("%s", s); for (auto &i : m) printf(" %lld:%lld", i.first, i.second); printf("\n"); };
	printf("%d changes, original %d, pictures %lld whole %lld not whole %lld, lines not 320 wide %lld, pictures not 240 high %lld, of 230 lines %lld, colour while dark %lld, sync while lit %lld; h syncs %lld v syncs %lld\n", n, (int)t->original, shown, whole, bad, wrongw, wrongh, few, dark, inact, nh, nv);
	p("line", line); p("h sync", hw); p("v sync", vw); p("v period", vper); p("front", front); p("back", back);
}
