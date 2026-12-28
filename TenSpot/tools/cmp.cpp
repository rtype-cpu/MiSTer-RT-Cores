// cmp mame_prefix core_prefix [every] : pictures, RAM and register writes of two runs.
// For each picture of the core the best MAME picture within +-3. writes: the lists one after the other
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>
#include <vector>
#include <map>
using namespace std;
struct W { long t; string a, d; };
static void lg(const string &f, vector<W> &w) { FILE *x = fopen(f.c_str(), "r"); if (!x) { puts("no log"); return; } char l[200], a[50], b[50]; long t; char k[9];
	while (fgets(l, 200, x)) { if (sscanf(l, "%ld %8s %49s %49s", &t, k, a, b) >= 3 && k[0] == 'w') w.push_back({t, a, b}); } fclose(x); }
static void comp(const char *n, const string &a, const string &b, size_t sz, bool px) {
	FILE *A = fopen(a.c_str(), "rb"), *B = fopen(b.c_str(), "rb"); if (!A || !B) return;
	fseek(A, 0, SEEK_END); fseek(B, 0, SEEK_END); long NA = ftell(A) / sz, NB = ftell(B) / sz, N = min(NA, NB); if (!N) return; rewind(B);
	map<long, vector<unsigned char>> c; vector<unsigned char> v(sz); long ex = 0, tot = 0, worst = 0, prev = 0; map<long,long> sh; vector<pair<long,long>> bad;
	auto get = [&](long i) -> vector<unsigned char>& { auto &q = c[i]; if (q.empty()) { q.resize(sz); fseek(A, i * (long)sz, SEEK_SET); if (fread(q.data(), 1, sz, A) != sz) puts("short"); if (!px) memset(&q[0x3c0], 0, 64); if (px) for (size_t k = 3; k < sz; k += 4) q[k] = 0; } return q; };
	for (long i = 0; i < N - 1; i++) { if (fread(v.data(), 1, sz, B) != sz) break; if (!px) memset(&v[0x3c0], 0, 64);   // the stack is left out
		 if (!i) continue; if (px && getenv("REV") && *getenv("REV")) { unsigned *q = (unsigned*)v.data(); for (size_t a = 0, b = sz / 4 - 1; a < b; a++, b--) swap(q[a], q[b]); } while (!c.empty() && c.begin()->first < i - 4) c.erase(c.begin());
		long best = -1, bs = 0; for (long d = 0; d < 7; d++) { static const long o[7] = {0,-1,1,-2,2,-3,3}; long s = prev + o[d]; if (s < -3 || s > 3 || i + s < 0 || i + s >= NA) continue;
			auto &q = get(i + s); long k = 0; if (memcmp(q.data(), v.data(), sz)) { if (px) { const unsigned *x = (unsigned*)q.data(), *y = (unsigned*)v.data(); for (size_t j = 0; j < sz / 4; j++) k += x[j] != y[j]; } else for (size_t j = 0; j < sz; j++) k += q[j] != v[j]; }
			if (best < 0 || k < best) { best = k; bs = s; } if (!k) break; }
		prev = bs; sh[bs]++; tot++; ex += !best; if (best > 0 && getenv("SHOW") && *getenv("SHOW") && bad.size() < 6) { auto &q = get(i + bs); int z = 0; printf(" %s %ld shift %ld:", n, i, bs); if (px) { const unsigned *x = (unsigned*)q.data(), *y = (unsigned*)v.data(); for (size_t j = 0; j < sz / 4 && z < 6; j++) if (x[j] != y[j]) { printf(" x%.2f y%zu %06x/%06x", j % 768 / 3.0, j / 768 + 16, x[j], y[j]); z++; } } else for (size_t j = 0; j < sz && z < 6; j++) if (q[j] != v[j]) { printf(" %04zx %02x/%02x", j < 1024 ? 0x4000 + j : j < 2048 ? 0x4c00 + j : 0x5000 + j, q[j], v[j]); z++; } puts(""); }
		if (best > 0) { bad.push_back({i, best}); worst = max(worst, best); } }
	printf("%s: %ld/%ld identical (%.2f %%), shift", n, ex, tot, 100.0 * ex / max(1L, tot)); for (auto &s : sh) printf(" %ld:%ld", s.first, s.second);
	printf(", worst %ld, first different", worst); for (size_t k = 0; k < bad.size() && k < 8; k++) printf(" %ld(%ld)", bad[k].first, bad[k].second); puts(""); }
int main(int n, char **v) { string m = v[1], c = v[2]; vector<W> a, b; lg(m + ".log", a); lg(c + ".log", b);
	size_t k = 0, N = min(a.size(), b.size()); long lo = 0, hi = 0; while (k < N && a[k].a == b[k].a && a[k].d == b[k].d) { long d = b[k].t - a[k].t; if (!k) lo = hi = d; lo = min(lo, d); hi = max(hi, d); k++; }
	printf("writes: MAME %zu core %zu, same %zu of %zu, time difference %ld to %ld clocks", a.size(), b.size(), k, N, lo, hi); if (k < N) printf("  first different MAME %ld %s %s core %ld %s %s", a[k].t, a[k].a.c_str(), a[k].d.c_str(), b[k].t, b[k].a.c_str(), b[k].d.c_str()); puts("");
	// the interrupt enable (7001) is written all the time by some main programs: once more without it
	{ vector<W> x, y; for (auto &q : a) if (q.a != "7001") x.push_back(q); for (auto &q : b) if (q.a != "7001") y.push_back(q); size_t z = 0, M = min(x.size(), y.size()); while (z < M && x[z].a == y[z].a && x[z].d == y[z].d) z++; printf("others: MAME %zu core %zu, same %zu of %zu\n", x.size(), y.size(), z, M); }
	comp("RAM", m + ".ram", c + ".ram", 2304, 0); comp("pictures", m + ".raw", c + ".raw", 768 * 224 * 4, 1); }
