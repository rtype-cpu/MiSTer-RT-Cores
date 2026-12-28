// beam <tb prefix> <mame prefix> <rom.bin> : every dot of every picture against MAME's writes
//
// 1. The list of all writes to the picture memory (and outputs) of the core must be MAME's list, with a constant time difference.
// 2. From MAME's list alone (plus the constant differences) each dot is worked out as the byte was when the beam read it:
//    a line-by-line picture of MAME's game. The core's picture must be that, dot for dot, with nothing left out.
// The same with the beam moved a little shows that the check would see an error.
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <map>
#include <string>
#include <vector>
struct W { long t; unsigned short a; unsigned char d, k; };
static std::vector<unsigned char> file(std::string n) { std::vector<unsigned char> v; FILE *f = fopen(n.c_str(), "rb"); if (!f) { perror(n.c_str()); exit(2); } fseek(f, 0, 2); v.resize(ftell(f)); rewind(f); if (fread(v.data(), 1, v.size(), f) != v.size()) exit(2); fclose(f); return v; }
static std::vector<W> list(std::string n) { auto b = file(n); std::vector<W> v; for (size_t i = 0; i + 12 <= b.size(); i += 12) { W w; memcpy(&w.t, &b[i], 8); w.a = b[i + 8] | b[i + 9] << 8; w.d = b[i + 10]; w.k = b[i + 11]; v.push_back(w); } return v; }
int main(int c, char **v)
{
	std::string A = v[1], M = v[2]; auto rom = file(v[3]); auto ta = list(A + ".vw"), tm = list(M + ".vw"); auto px = file(A + ".px"), ram = file(M + ".ram");
	FILE *raw = fopen((M + ".raw").c_str(), "rb"); long fr = ram.size() / 10240; fseek(raw, 0, 2); int H = ftell(raw) / 4 / 256 / fr; rewind(raw); bool dora = H == 240; int Y0 = dora ? 8 : 16;
	long n[3][2] = {}; std::vector<W> s[2][3]; for (auto &w : ta) s[0][w.k].push_back(w); for (auto &w : tm) s[1][w.k].push_back(w);
	const char *name[3] = {"picture memory writes", "outputs", "pictures"}; long K[3] = {}; bool ok = true;
	for (int k = 0; k < 3; k++) {
		size_t m = std::min(s[0][k].size(), s[1][k].size()), e = 0; std::map<long, long> d;
		while (e < m && s[0][k][e].a == s[1][k][e].a && s[0][k][e].d == s[1][k][e].d) { d[s[0][k][e].t - 4 * s[1][k][e].t]++; e++; }
		printf("%s: core %zu, mame %zu, equal in order, address and value %zu; core time minus mame time in quarter clocks:", name[k], s[0][k].size(), s[1][k].size(), e); long best = 0;
		for (auto &i : d) { printf(" %ld (%ld times)", i.first, i.second); if (i.second > best) best = i.second, K[k] = i.first; } printf("\n"); if (e != m || d.size() != 1) ok = false;
	}
	printf("lists %s\n", ok ? "the same at a constant time difference" : "NOT the same");
	long mamebad = 0;
	for (long shift : {0L, -8L, 8L, -624L, 624L}) {
		std::vector<unsigned char> mem(8192, 0), now(256 * H), snap(256 * H); bool turn = false; size_t i = 0; long full = 0, wrongpic = 0, wrongdot = 0, dots = 0, left = 0, leftpic = 0, leftok = 0, leftfix = 0, first = -1;
		auto colour = [&](int x, int y, bool t) { int q = rom[0x7800 + (((y >> 3) << 5 | x >> 3) + 1 & 1023)]; q = t ? q >> 3 : q; return (q >> 2 & 1) | (q >> 1 & 1) << 1 | (q & 1) << 2; };
		auto &F = s[1][2]; if (!shift) rewind(raw); std::vector<unsigned> rw(256 * H);
		for (long f = 0; f < fr; f++) {
			// writes of this picture, in the time of the core
			long start = f ? 4 * F[f - 1].t + K[2] + shift : 0, end = 4 * F[f].t + K[2] + shift; int lines = dora ? 20 : 44;     // lines from the end of a picture to the next one
			auto dot = [&](int x, int y) { return start + 2 * ((long)(y - Y0 + (dora ? 20 : 44)) * 312 + x); }; (void)lines;
			std::vector<char> tn(256 * H, turn);
			for (int y = 0; y < H; y++) for (int x = 0; x < 256; x++) now[y * 256 + x] = mem[(x >> 3) << 8 | (y + Y0)] >> (x & 7) & 1;
			for (; i < tm.size() && !(tm[i].k == 2 && tm[i].a == (f & 0xffff)); i++) {
				auto &w = tm[i];
				if (w.k == 0) {
					int ad = w.a & 0x1fff, y = (ad & 255) - Y0, x0 = (ad >> 8) << 3; mem[ad] = w.d; if (y < 0 || y >= H) continue;
					for (int x = x0; x < x0 + 8; x++) if (4 * w.t + K[0] + 1 < dot(x, y + Y0) + 1) now[y * 256 + x] = w.d >> (x & 7) & 1;
				} else if (w.k == 1 && w.a == 3) { turn = w.d >> 6 & 1; for (int y = 0; y < H; y++) for (int x = 0; x < 256; x++) if (4 * w.t + K[1] + 1 < dot(x, y + Y0) + 2) tn[y * 256 + x] = turn; }
			}
			i++; (void)end;
			if (!shift) { if (memcmp(&ram[f * 10240 + 2048], mem.data(), 8192)) mamebad++; if (fread(rw.data(), 4, rw.size(), raw) != rw.size()) return 2; }
			if (f < 2) continue;
			long bad = 0, lo = 0, lk = 0;
			for (int y = 0; y < H; y++) for (int x = 0; x < 256; x++) {
				int j = y * 256 + x, e = now[j] ? dora ? colour(x, y + Y0, tn[j]) : 7 : 0, g = px[f * 256 * H + j]; bad += e != g;
				if (!shift) { unsigned b = rw[j]; int q = (b >> 23 & 1) | (b >> 15 & 1) << 1 | (b >> 7 & 1) << 2; if (q != g) { lo++; lk += e == g; } }
			}
			full++; dots += 256 * H; wrongdot += bad; if (bad) { wrongpic++; if (first < 0) first = f; } if (lo) { leftpic++; left += lo; leftok += lk; leftfix += !bad; }
		}
		if (!shift) printf("mame's memory rebuilt from the list differs in %ld of %ld pictures\nBEAM pictures %ld dots %ld wrong_pictures %ld wrong_dots %ld first %ld | not like mame's one-moment picture: pictures %ld dots %ld, of these like the beam: pictures %ld dots %ld\n", mamebad, fr, full, dots, wrongpic, wrongdot, first, leftpic, left, leftfix, leftok);
		else printf("  beam moved by %ld quarter clocks: wrong pictures %ld, dots %ld\n", shift, wrongpic, wrongdot);
	}
}
