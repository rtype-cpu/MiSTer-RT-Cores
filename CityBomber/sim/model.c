// The picture rules of MAME's nemesis driver for City Bomber, written again, working on saved memories.
// draw(memories for the tiles, memories for the sprites, options, out): 256 x 224 colours of 15 bits, R low
// options: 1 the object table keeps one sprite for each priority 0-239, as the board does
#include <stdint.h>
#include <string.h>
#define W16(p, a) ((p)[a] << 8 | (p)[(a) + 1])
enum { CH = 0, VR = 0x10000, SC = 0x14000, SP = 0x15000, PA = 0x16000, WK = 0x18000 };
static const int SW[8] = {32,16,32,64,8,16,8,16}, SH[8] = {32,32,16,64,8,8,16,16};
static int pen(const uint8_t *c, int nib) { return nib & 1 ? c[(nib >> 1) & 0xFFFF] & 15 : c[(nib >> 1) & 0xFFFF] >> 4; }
static uint8_t fb[256][256];
int stats[8];
void sprites(const uint8_t *m, const uint8_t *tab, int opt, int flip)
{
	memset(fb, 0, sizeof fb);
	uint8_t slot[256][16]; uint8_t used[256]; memset(used, 0, 256);
	if (opt & 1) for (int i = 0; i < 256; i++) { int p = tab[i * 16 + 1]; memcpy(slot[p], tab + i * 16, 16); used[p] = 1; }
	for (int p = 0; p < ((opt & 1) ? 240 : 256); p++) for (int i = 0; i < 256; i++) {
		const uint8_t *s;
		if (opt & 1) { if (i || !used[p]) continue; s = slot[p]; }
		else { s = tab + i * 16; if (s[1] != p) continue; }
		int zoom = s[5], w3 = W16(s, 6), w4 = W16(s, 8), size = W16(s, 2), code;
		if (!s[4] && (w3 & 0xFF00) != 0xFF00) code = w3 + ((w4 & 0xC0) << 2); else code = (w3 & 0xFF) + ((w4 & 0xC0) << 2);
		if (zoom == 0xFF && !code) continue;
		zoom += (size & 0xC0) << 2; if (!zoom) continue;
		int sx = s[11], sy = s[13], fx = size & 1, fy = w4 >> 5 & 1, col = w4 >> 1 & 15, k = size >> 3 & 7, w = SW[k], h = SH[k];
		if (w4 & 1) sx -= 256;
		code = code * 128 / (w * h);
		uint32_t z = 0x800000 / zoom + 0x2ab;
		if (flip) { sx = 256 - (int)(z * w >> 16) - sx; sy = 256 - (int)(z * h >> 16) - sy; fx ^= 1; fy ^= 1; }
		int dw = (z * w + 0x8000) >> 16, dh = (z * h + 0x8000) >> 16; if (dw < 1 || dh < 1) continue;
		int dx = (w << 16) / dw, dy = (h << 16) / dh, base = code * w * h;
		stats[0]++; if (sy + dh > 256) stats[1]++; if (dw != w) stats[2]++;
		for (int y = 0; y < dh; y++) { int Y = sy + y; if (Y < 0 || Y > 255) continue; int v = ((fy ? dh - 1 - y : y) * dy) >> 16;
			for (int x = 0; x < dw; x++) { int X = sx + x; if (X < 0 || X > 255) continue; int u = ((fx ? dw - 1 - x : x) * dx) >> 16;
				int q = pen(m, (base + v * w + u) & 0x1FFFF); if (q) fb[Y][X] = col << 4 | q; } }
	}
}
void draw(const uint8_t *t, const uint8_t *s, const uint8_t *schar, int opt, uint16_t *out)
{
	int flip = (t[WK + 0xF] >> 2) & 1; sprites(schar, s + SP, opt, flip);
	for (int y = 16; y < 240; y++) for (int x = 0; x < 256; x++) {
		int c = 0, rank = -1, hide = 0;
		for (int l = 0; l < 2; l++) {
			const uint8_t *xs = t + SC + l * 0x400, *ys = t + SC + (l ? 0xF00 : 0xF80);
			int yy = flip ? 255 - y : y, s9 = xs[2 * yy + 1] | (xs[0x200 + 2 * yy + 1] & 1) << 8;
			int X = flip ? (255 - x + s9 + 249) & 511 : (x + s9) & 511, C = X >> 3, Y = (yy + ys[2 * (flip ? C ^ 32 : C) + 1]) & 255;
			int a = 2 * ((Y >> 3) * 64 + C), code = W16(t + VR + l * 0x1000, a), at = t[VR + 0x2000 + l * 0x1000 + a + 1];
			if (!(code & 0xF800)) continue;
			int u = at & 128 ? 7 - (X & 7) : X & 7, v = code & 0x800 ? 7 - (Y & 7) : Y & 7, q = pen(t + CH, (code & 0x7FF) * 64 + v * 8 + u);
			int solid = !(code & 0x2000) || (code & 0xC000) == 0x4000; if (!q && !solid) continue;
			int mask = code >> 12 & 1, layer = (code >> 14 & 1) | mask, r = layer * 2 + !l;
			hide |= mask; if (r > rank) { rank = r; c = (at & 127) << 4 | q; }
		}
		if (fb[y][x] && !hide) c = fb[y][x];
		*out++ = (t[PA + c * 4 + 1] & 0x7F) << 8 | t[PA + c * 4 + 3];
	}
}
