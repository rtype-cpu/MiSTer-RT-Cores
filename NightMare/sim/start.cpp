// Start of the core with settings and ROMs arriving at different moments. start <main.bin> <eeprom> <rate from the settings> <seed>
// Prints the picture periods from the power-on, resets the game twice later on.
#include "Vstart_top.h"
#include <cstdio>
#include <cstdlib>
#include <random>
#include <map>
int main(int c, char **v) {
  std::vector<unsigned char> rom(0x8000), ee(64); FILE *f = fopen(v[1], "rb"); if (fread(rom.data(), 1, 0x8000, f) != 0x8000) return 1; fclose(f);
  f = fopen(v[2], "rb"); if (fread(ee.data(), 1, 64, f) != 64) return 1; fclose(f);
  int want = atoi(v[3]); std::mt19937 rnd(atoi(v[4]));
  auto *t = new Vstart_top; t->reset = 1; t->locked = 0;
  const long MS = 43264; long set = 20 * MS + rnd() % (400 * MS), dl = set + 5 * MS + rnd() % (300 * MS), step = 200 + rnd() % 2000, end = dl + step * 0x8000, go = end + MS + rnd() % (300 * MS);
  long r1 = go + 900 * MS + rnd() % (60 * MS), r2 = r1 + 500 * MS + rnd() % (60 * MS), last = r2 + 2600 * MS;
  bool ohs = 0, ovs = 0; long dots = 0, h0 = 0, v0 = 0; std::map<long, long> L, H, P, W; std::vector<std::pair<long, long>> pv; long lit = 0;
  for (long n = 0; n < last; n++) {
    t->locked = n > 1000; if (n == set) t->rate = want;
    t->download = n >= dl && n < end;
    t->rom_we = t->download && (n - dl) % step == 0; if (t->rom_we) { t->rom_a = (n - dl) / step; t->rom_d = rom[t->rom_a]; }
    t->nv_we = n >= end + 10 && n < end + 74; if (t->nv_we) { t->nv_a = n - end - 10; t->nv_din = ee[t->nv_a]; }
    t->reset = n < go || (n >= r1 && n < r1 + 50 * MS) || (n >= r2 && n < r2 + MS / 3);
    t->clk = 1; t->eval(); t->clk = 0; t->eval();
    if (!t->ce_pix) continue;
    dots++; if (!t->hb && !t->vb && (t->r | t->g | t->b)) lit++;
    if (t->hs && !ohs) { if (h0) L[dots - h0]++; h0 = dots; }
    if (!t->hs && ohs) H[dots - h0]++;
    if (t->vs && !ovs) { if (v0) { P[dots - v0]++; pv.push_back({n / MS, dots - v0}); } v0 = dots; }
    if (!t->vs && ovs) W[dots - v0]++;
    ohs = t->hs; ovs = t->vs;
  }
  printf("settings %ld ms, ROM %ld-%ld ms, reset ends %ld ms, resets again %ld and %ld ms, lit dots %ld\n", set / MS, dl / MS, end / MS, go / MS, r1 / MS, r2 / MS, lit);
  for (auto &q : L) printf(" line %ld dots x%ld", q.first, q.second); for (auto &q : H) printf(" hsync %ld x%ld", q.first, q.second); for (auto &q : W) printf(" vsync %ld x%ld", q.first, q.second);
  for (auto &q : P) printf(" | %.2f Hz x%ld", 5408000.0 / q.first, q.second);
  long lp = 0; for (auto &q : pv) if (q.second != lp) { printf(" | from %ld ms %.2f Hz", q.first, 5408000.0 / q.second); lp = q.second; } puts("");
}
