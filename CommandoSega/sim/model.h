// A second, separate description of the picture, made from the rules in MAME's
// rallyx_v.cpp, for checking. "board" adds what the schematic says differently.
#include <cstdint>
struct Obj { uint8_t code, x, y, attr; };                 // 8000/8001/8800/8801 + 2n
struct Bul { uint8_t x, y, shape; };                      // 8020/8820/a000 + n
struct Model {
	const uint8_t *gfx, *dots, *lut;
	explicit Model(const uint8_t *rom) : gfx(rom + 0x6000), dots(rom + 0x8000), lut(rom + 0x8100) {}
	static int slot(int s, bool flip) { static const int g[2][4] = {{0, 5, 6, 7}, {5, 6, 7, 0}}; return g[flip][s >> 1] * 2 + (s & 1); }
	// tile column c (0-31) of line y: 8 values, bit 5 is the priority
	void tile(uint8_t code, uint8_t at, int c, int y, bool flip, uint8_t *out) const {
		int t = at >> 7, fy = flip ? 255 - y : y;
		for (int i = 0; i < 8; i++) {
			int fx = flip ? 7 - i : i;
			int a = (code >> 7) << 12 | (at >> 6 & 1) << 11 | (code & 127) << 4 | (((fx >> 2) & 1) ^ t ^ 1) << 3 | ((fy & 7) ^ (7 * t));
			int g = gfx[a] >> (3 - ((fx & 3) ^ (3 * t)));
			out[i] = (at & 32) | (lut[(at & 63) << 2 | (g & 1) << 1 | (g >> 4 & 1)] & 15);
		}
		(void)c;
	}
	static int tile_addr(int c, int y, bool flip) { int fc = flip ? 31 - c : c, fy = flip ? 255 - y : y; return (fc < 28 ? 0x400 + fc : fc - 24) + (fy >> 3) * 32; }
	// line of objects in the order of the slots; 0 or 0xff is none
	void objects(const Obj *o, const Bul *b, int y, bool flip, bool board, uint8_t *ol, uint8_t *bl, bool mame_order = false) const {
		for (int i = 0; i < 256; i++) ol[i] = 0, bl[i] = 0xff;
		for (int s = 0; s < 8; s++) {
			int n = slot(s, flip); bool last = s >= 6;
			const Obj &p = o[s]; int r = y - ((board && last ? 240 : 241) - p.y); r &= 255;
			if (r < 16) for (int i = 0; i < 16; i++) {
				int x = p.x + ((p.attr & 128) << 1) + i; if (board) x &= 511; if (x > 255) continue;
				int f = p.code >> 1 & 1, sx = f ? 15 - i : i, sy = f ? 15 - r : r; static const int xo[4] = {8, 0, 24, 16};
				int ch = (p.code & 0x7c) >> 2 | (p.code & 1) << 5 | (p.code & 0x80) >> 1;
				int g = gfx[ch * 64 + xo[sx >> 2] + (sy < 8 ? sy : sy + 24)] >> (3 - (sx & 3));
				int v = lut[(p.attr & 63) << 2 | (g & 1) << 1 | (g >> 4 & 1)] & 15; if (!v) continue;
				if (!ol[x] || (mame_order && n > oldn[x])) { ol[x] = v; oldn[x] = n; }
			}
			for (int k = 0; k < 2; k++) {
				const Bul &q = b[2 * s + k]; int rr = (y - ((board && !last ? 253 : 252) - q.y)) & 255; int num = 2 * n + k;
				if (rr < 4) for (int i = 0; i < 4; i++) {
					int x = q.x + ((~q.shape & 8) << 5) + i; if (board) x &= 511; if (x > 255) continue;
					int v = dots[((q.shape & 7) ^ 7) << 4 | rr << 2 | i] & 3; if (v == 3) continue;
					if (board ? bl[x] == 0xff : (bl[x] == 0xff || num > oldb[x])) { bl[x] = v; oldb[x] = num; }
				}
			}
		}
	}
	// number of the colour in the palette
	static int mix(int t, int o, int b) {
		bool spr = o && !(t & 32); int c = spr ? o : (t & 15);
		if (b == 0xff) return c;
		return 16 | (spr ? c : (c & 12) | b);
	}
	mutable int oldn[256], oldb[256];
};
