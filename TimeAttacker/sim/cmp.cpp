// cmp ram A.ram B.ram          first difference of two runs (memory and registers)
// cmp pic RUN.ram RUN.pix hw   the core's pictures against a model of MAME's screen_update with the board's sizes
// cmp mpic ram.bin pix.bin n   the same model with MAME's sizes against MAME's own pictures (every n-th)
#include <cstdio>
#include <cstring>
#include <string>
#include <vector>
#include <cstdlib>
typedef unsigned char u8; const int F = 3077; u8 chr[4096];
static std::vector<u8> rd(const char *n) { FILE *f = fopen(n, "rb"); if (!f) { perror(n); exit(2); } std::vector<u8> v; u8 b[65536]; size_t k; while ((k = fread(b, 1, 65536, f))) v.insert(v.end(), b, b + k); fclose(f); return v; }
static void model(const u8 *d, std::vector<u8> &o, bool hw, int turn, bool black)   // turn: the picture is upside down
{
	static u8 p[256][256]; const u8 *ram = d, *v = d + 1024, *c = d + 2048, *g = d + 3072; bool gf = !(g[1] & 0x20);
	for (int y = 0; y < 256; y++) for (int x = 0; x < 256; x++) { int t = y / 8 * 32 + (x / 8 + (hw && gf ? 2 : 0)) % 32, b = chr[v[t] * 8 + y % 8] >> (7 - x % 8) & 1, k = c[t] >> 1 & 7; p[y][x] = !b ? (black ? 0 : 1) : k ? (k & 1) << 2 | (k & 2) | k >> 2 : 8; }
	auto box = [&](int x, int y, int w, int h, int k) { for (int i = y; i < y + h; i++) for (int j = x; j < x + w; j++) if (i >= 0 && i < 256 && j >= 0 && j < 256) p[i][j] = k; };
	int base = 0x40 + (ram[0x33] & 16);
	for (int i = 0; i < 14; i++) for (int b = 0; b < 8; b++) { bool on = ram[base + i] >> b & 1; if ((ram[0x33] & 3) == 3 && ram[0x2c] == b && ram[0x2b] == i) on = false; if (on) box(b * 4 + 152, i * 16 + 16, 3, 15, g[1] & 0x40 ? 4 : b & 4 ? 6 : 2); }
	int bs = hw ? (g[1] & 16 ? 7 : 14) : (g[1] & 16 ? 8 : 16);
	if (!(g[1] & 8)) box(38, g[2] - (hw && gf ? bs : 0), 4, bs, 7);
	if (hw) { int q = gf ? 4 : 0; box((u8)(g[3] - 8 - q), (u8)(g[4] - q), 4, 4, 7); } else box(g[3] - 10, g[4], 3, 3, 7);
	box(0, 16, 216, 4, 7); box(216, 16, 6, 226, 7); box(0, 238, 216, 4, 7); if (g[1] & 8) box(38, 16, 4, 226, 7);
	o.resize(200 * 232); for (int y = 0; y < 232; y++) for (int x = 0; x < 200; x++) o[y * 200 + x] = turn ? p[244 - y][223 - x] : p[13 + y][24 + x];
}
int main(int c, char **a)
{
	std::string m = a[1];
	if (m == "ram") {
		auto A = rd(a[2]), B = rd(a[3]); size_t n = std::min(A.size(), B.size()) / F, bad = 0;
		size_t mid = 0; bool last = false;      // the random numbers change all the time in the main loop, so a snapshot can catch one half done
		for (size_t i = 0; i < n; i++) {
			bool d = false, rnd = true;
			for (int k = 0; k < F; k++) if (A[i * F + k] != B[i * F + k] && !(k >= 0x3e0 && k < 0x400)) {   // not the stack
				d = true; if (!((k >= 0x18 && k <= 0x1b) || k == 0x3a || k == 0x3b)) { if (rnd && bad < 4) printf("frame %zu differs at %s%03X: %02X %02X\n", i + 1, k < 1024 ? "E" : k < 2048 ? "5" : k < 3072 ? "7" : "reg", k & 1023, A[i * F + k], B[i * F + k]); rnd = false; }
			}
			if (d && (!rnd || last)) bad++; else if (d) mid++;
			last = d;
		}
		printf("%s: %zu frames, %zu differ, %zu caught in the middle of a random number\n", a[2], n, bad, mid); return bad != 0;
	}
	auto rom = rd(getenv("ROM") ? getenv("ROM") : "rom.bin"); memcpy(chr, &rom[4096], 4096);
	auto R = rd(a[2]), P = rd(a[3]); std::vector<u8> o; size_t bad = 0, n = 0; long dots = 0; bool black = getenv("BLACK"), osd = getenv("FLIP");
	if (m == "pic") { const size_t L = 4 + 200 * 232;
		for (size_t i = 0; i + L <= P.size(); i += L) { int f; memcpy(&f, &P[i], 4); if (f < 1 || (size_t)f * F > R.size()) continue; const u8 *d = &R[(f - 1) * F]; model(d, o, true, !(d[3073] & 0x20) ^ osd, black); long k = 0; int fx = -1, fy = 0; for (int q = 0; q < 200 * 232; q++) if (o[q] != P[i + 4 + q]) { k++; if (fx < 0) { fx = q % 200; fy = q / 200; } } n++; if (k) { if (bad < 5) printf("picture %d: %ld dots, first x %d y %d\n", f, k, fx + 24, fy + 13); bad++; dots += k; } } }
	else { int e = atoi(a[4]); const size_t L = 200 * 232 * 4; auto col = [](const u8 *q) { return (q[2] > 200) << 2 | (q[1] > 200) << 1 | (q[0] > 200) | (q[0] == 128) << 3; };
		for (size_t i = 0; (i + 1) * L <= P.size(); i++) { int f = (i + 1) * e; long k = 0; model(&R[(f - 1) * F], o, false, 0, false); int fx = -1, fy = 0; for (int q = 0; q < 200 * 232; q++) if (o[q] != col(&P[i * L + q * 4])) { k++; if (fx < 0) { fx = q % 200; fy = q / 200; } } n++; if (k) { if (bad < 5) printf("picture %d: %ld dots, first x %d y %d\n", f, k, fx + 24, fy + 13); bad++; dots += k; } } }
	printf("%s: %zu pictures, %zu differ, %ld dots\n", a[3], n, bad, dots); return bad != 0;
}
