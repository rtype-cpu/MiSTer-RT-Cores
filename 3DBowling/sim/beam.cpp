// beam <core prefix> <mame prefix> <rom.bin> <0|1> : every dot of every picture against the times of MAME's writes
//
// 1. The core's writes to the picture memory, bowler and ball must be MAME's, in order, with the same address and value. The time
//    difference may depend on the instruction only (its PC in MAME): the core does an instruction in its first few clocks, MAME counts it at its end.
// 2. From MAME's list alone, with these fixed differences, each dot is worked out as memory and counters were when the beam came
//    to it. The core's picture must be that, dot for dot. Nothing is left out.
// The same with the beam moved a little shows that the check would see an error. Times in clocks, 3 a dot.
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <map>
#include <string>
#include <vector>
typedef long long ll; typedef unsigned char u8;
struct W { ll t; int a, d, pc; };
struct O { u8 x[2] = {0, 0}, y[2] = {0, 0}, f[2] = {0, 0}; void put(int a, int d) { if (a & 2) return; int k = a >> 2 & 3; if (k == 0) x[a & 1] = d; else if (k == 1) y[a & 1] = d; else if (k == 2) f[a & 1] = d & 63; } };
int main(int c, char **v)
{
	if (c < 5) return 2; std::string A = v[1], M = v[2]; bool board = atoi(v[4]); std::vector<u8> rom(8192); FILE *f = fopen(v[3], "rb"); if (!f || fread(rom.data(), 1, 8192, f) != 8192) return 2; fclose(f);
	std::vector<W> core, mame; W w; w.pc = 0;
	if (!(f = fopen((A + ".cw").c_str(), "r"))) return 2; while (fscanf(f, "%lld %x %x", &w.t, &w.a, &w.d) == 3) core.push_back(w); fclose(f);
	if (!(f = fopen((M + ".vlog").c_str(), "r"))) return 2; while (fscanf(f, "%lld %x %x %x", &w.t, &w.a, &w.d, &w.pc) == 4) mame.push_back(w); fclose(f);
	size_t n = std::min(core.size(), mame.size()), e = 0; std::map<int, std::map<ll, ll>> d; std::map<ll, ll> all; ll odd = 0;
	while (e < n && core[e].a == mame[e].a && core[e].d == mame[e].d) { ll q = core[e].t - 3 * mame[e].t; d[mame[e].pc][q]++; all[q]++; e++; }
	std::map<int, ll> K; for (auto &p : d) { ll b = 0; for (auto &q : p.second) if (q.second > b) b = q.second, K[p.first] = q.first; for (auto &q : p.second) if (q.first != K[p.first]) odd += q.second; }
	printf("writes: core %zu, mame %zu, equal in order, address and value %zu\n%zu places in the program write; writes with another time difference than usual at their place: %lld\nclocks core minus mame:", core.size(), mame.size(), e, d.size(), odd); for (auto &q : all) printf(" %lld (%lld times)", q.first, q.second); printf("\n");
	{ int z = 0; for (size_t i = 0; i < e; i++) if (core[i].t - 3 * mame[i].t != K[mame[i].pc] && z++ < 6) printf("  write %zu: place %04x address %04x at dot %lld of MAME, %lld clocks instead of %lld\n", i, mame[i].pc, mame[i].a, mame[i].t, core[i].t - 3 * mame[i].t, K[mame[i].pc]); }
	mame.resize(e);
	for (ll shift : {0LL, -3LL, 3LL, -960LL, 960LL}) {
		FILE *px = fopen((A + ".px").c_str(), "rb"); if (!px) return 2; std::vector<u8> img(256 * 224), mem(1024, 0); O o; size_t i = 0; ll p0, first = -1, lastp = 0, pics = 0, badpic = 0, baddot = 0, busy = 0, busybad = 0, moved = 0, movedpic = 0, notsteady = 0;
		ll endt = e < std::max(core.size(), mame.size()) ? core[e ? e - 1 : 0].t : 1LL << 60;
		while (fread(&p0, 8, 1, px) == 1 && fread(img.data(), 1, img.size(), px) == img.size()) {
			if (lastp && p0 - lastp != 83840 * 3) notsteady++; lastp = p0; ll s = p0 + shift; bool change = false; ll bad = 0, mv = 0;
			if (p0 + 3 * 320 * 224 > endt) break;
			auto T = [&](const W &q) { return 3 * q.t + K[q.pc]; };
			std::vector<u8> mem1; O o1; bool have = false;      // state at the first dot, for the count of dots that changed under the beam
			std::vector<std::pair<ll, W>> later; O oa = o, ob = o; // oa: seen by the pattern memory, ob: by the comparison one clock later
			while (i < mame.size() && T(mame[i]) <= s - 3) { auto &q = mame[i++]; if (q.a >= 0x1c00) mem[q.a & 1023] = q.d; else o.put(q.a & 15, q.d); }
			oa = ob = o; size_t im = i, ia = i, ib = i; mem1 = mem; o1 = o; have = true; (void)have;
			for (int y = 0; y < 224; y++) for (int x = 0; x < 256; x++) {
				ll P = s + 3LL * (320 * y + x);
				while (im < mame.size() && T(mame[im]) < P - 2) { auto &q = mame[im++]; if (q.a >= 0x1c00) { if (mem[q.a & 1023] != q.d) change = true; mem[q.a & 1023] = q.d; } }
				while (ia < mame.size() && T(mame[ia]) < P - 1) { auto &q = mame[ia++]; if (q.a < 0x1c00) oa.put(q.a & 15, q.d); }
				while (ib < mame.size() && T(mame[ib]) < P) { auto &q = mame[ib++]; if (q.a < 0x1c00) { O z = ob; ob.put(q.a & 15, q.d); if (memcmp(&z, &ob, sizeof z)) change = true; } }
				int Y = y + 16; auto draw = [&](const std::vector<u8> &m, const O &a, const O &b) {
					int l = rom[0x1400 + (m[Y >> 3 << 5 | x >> 3] & 127) * 8 + (Y & 7)] >> (7 - (x & 7)) & 1;
					for (int k = 0; k < 2; k++) {
						int bx = x - b.x[k] + 18, by = Y - b.y[k] + 14; if (bx < 0 || bx > 15 || by < 0 || by > 15) continue;
						int ax = (x - a.x[k] + 18) & 15, ay = (Y - a.y[k] + 14) & 15; if (a.f[k] & 32) ax ^= 15; if (b.f[k] & 32) bx ^= 15; if (board && !(a.f[k] & 16)) ay ^= 15;
						l += rom[0x1800 + k * 1024 + ((a.f[k] & 15) << 5 | ay << 1 | ax >> 3)] >> (7 - (bx & 7)) & 1;
					} return l; };
				int want = draw(mem, oa, ob); bad += want != img[y * 256 + x]; if (change && !shift) mv += want != draw(mem1, o1, o1);
			}
			// what is left until the end of this picture
			i = std::min(im, std::min(ia, ib)); { std::vector<u8> &m = mem; size_t j = std::max(im, std::max(ia, ib)); for (size_t z = i; z < j; z++) if (mame[z].a >= 0x1c00) m[mame[z].a & 1023] = mame[z].d; o = ob; i = j; }
			pics++; if (bad) { badpic++; baddot += bad; if (first < 0) first = pics; } if (change) { busy++; busybad += bad != 0; } if (mv) movedpic++; moved += mv;
		}
		fclose(px);
		if (!shift) printf("BEAM pictures %lld dots %lld wrong_pictures %lld wrong_dots %lld first %lld | changed while drawn: pictures %lld wrong %lld, visible in %lld pictures, %lld dots | beam not steady %lld\n", pics, pics * 57344, badpic, baddot, first, busy, busybad, movedpic, moved, notsteady);
		else printf("  beam moved by %lld dots: wrong pictures %lld, dots %lld\n", shift / 3, badpic, baddot);
	}
}
