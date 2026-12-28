// Whole board simulation.
// sim <main+sound image, 32 KB> <eeprom, 64 B> <out prefix> <frames> [in=<cap.lua .ev file>] [pix] [au] [flip] [rate=n] [ev]
//     [board] the board's own colours
//     [pauses=<seed>] random pauses, their pictures are left out  [pos=<seed>] random picture positions, checks every sync pulse
// Colour and blanking are read as arcade_video does: just before the clock edge at which ce_pix is high.
// Writes the same event log as cap.lua, times in ticks of the 10.816 MHz crystal.
#include "Vnightmare_core.h"
#include "Vnightmare_core___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>
#include <vector>
#include <map>
#include <random>
static Vnightmare_core *t; static unsigned long long T = 0;
static void tick() { t->clk = 1; t->eval(); t->clk = 0; t->eval(); if (!t->rootp->nightmare_core__DOT__freeze && !t->rootp->nightmare_core__DOT__stop) T++; }
static std::vector<unsigned char> load(const char *n, size_t s) {
  std::vector<unsigned char> d(s); FILE *f = fopen(n, "rb");
  if (!f || fread(d.data(), 1, s, f) != s) { fprintf(stderr, "cannot read %s\n", n); exit(1); }
  fclose(f); return d;
}
#define S(x) (t->rootp->nightmare_core__DOT__##x)
int main(int c, char **v) {
  auto rom = load(v[1], 0x8000), ee = load(v[2], 64);
  std::string out = v[3]; int frames = atoi(v[4]);
  std::map<std::string, std::string> o;
  for (int i = 5; i < c; i++) { std::string s = v[i]; auto p = s.find('='); o[s.substr(0, p)] = p == std::string::npos ? "1" : s.substr(p + 1); }
  struct In { unsigned long long tm; int port, val; }; std::vector<In> in;
  if (o.count("in")) { FILE *f = fopen(o["in"].c_str(), "r"); char l[4096]; while (fgets(l, 4096, f)) { In e; if (sscanf(l, "%llu I %d %x", &e.tm, &e.port, &e.val) == 3) in.push_back(e); } fclose(f); }
  // keys=: input script of cap.lua. All inputs without in=, otherwise only Service and Tilt, which are not in the .ev file
  static const char *names[] = {"P1 Up", "P1 Down", "P1 Right", "P1 Left", "P2 Up", "P2 Down", "P2 Right", "P2 Left",
    "1 Player Start", "2 Players Start", "Coin 1", "Coin 2", "P1 Button 2", "P1 Button 1", "P2 Button 2", "P2 Button 1", "Service", "Tilt"};
  struct Key { int fr, key, val; }; std::vector<Key> ks; size_t kp = 0;
  if (o.count("keys")) { FILE *f = fopen(o["keys"].c_str(), "r"); char l[256], n[64]; Key e; while (fgets(l, 256, f))
    if (sscanf(l, "%d\t%63[^\t]\t%d", &e.fr, n, &e.val) == 3) for (e.key = o.count("in") ? 16 : 0; e.key < 18; e.key++) if (!strcmp(n, names[e.key])) ks.push_back(e); fclose(f); }
  t = new Vnightmare_core; t->in0 = t->in1 = 0xff; t->reset = t->vreset = 1; t->flip = o.count("flip");
  t->short_pic = o.count("short") ? atoi(o["short"].c_str()) : 0;
  t->mame_col = !o.count("board");    // the comparisons with MAME need its colours
  t->rate = o.count("rate") ? atoi(o["rate"].c_str()) : 0;
  for (int i = 0; i < 20; i++) tick();
  for (int i = 0; i < 0x8000; i++) { t->rom_a = i; t->rom_d = rom[i]; t->rom_we = 1; tick(); } t->rom_we = 0;
  t->reset = t->vreset = 1; tick();
  for (int i = 0; i < 64; i++) { t->nv_a = i; t->nv_din = ee[i]; t->nv_we = 1; tick(); } t->nv_we = 0; tick();
  t->reset = t->vreset = 0; T = 0;
  FILE *ev = o.count("ev") ? fopen((out + ".ev").c_str(), "w") : 0;
  FILE *px = o.count("pix") ? popen(("gzip -1 > " + out + ".pix.gz").c_str(), "w") : 0;
  FILE *au = o.count("au") ? fopen((out + ".s8").c_str(), "wb") : 0;
  FILE *tr = o.count("trace") ? fopen((out + ".tr").c_str(), "w") : 0;
  std::vector<unsigned char> pic; int fr = 0; bool pvb = 1; size_t ip = 0; int last[4] = {-1, -1, -1, -1};
  unsigned long long N = 0, pnext = 0, qnext = 0; int np = 0, nq = 0; bool skip = 0, ovb = 1, ohs = 0, ovs = 0;
  std::mt19937 rp(o.count("pauses") ? atoi(o["pauses"].c_str()) : 0), rq(o.count("pos") ? atoi(o["pos"].c_str()) : 0);
  if (o.count("pauses")) pnext = 5000000 + rp() % 5000000;
  if (o.count("pos")) qnext = 1000000 + rq() % 1000000;
  unsigned long long dots = 0, hs0 = 0, vs0 = 0; std::map<std::string, long> sy;    // widths and distances of the syncs
  // the log time is the start of the bus cycle, as MAME sees it
  while (fr < frames) {
    while (ip < in.size() && in[ip].tm <= T / DIV + 40000) { (in[ip].port == 1 ? t->in0 : t->in1) = in[ip].val; ip++; }
    while (kp < ks.size() && T / DIV >= ks[kp].fr * 216596ull) {
      int k = ks[kp].key, m = 1 << (k & 7), val = ks[kp].val;
      if (k == 17) t->tilt = val; else if (k == 16) t->service = val;
      else { auto &port = k < 8 ? t->in0 : t->in1; port = val ? port & ~m : port | m; }
      kp++; }
    tick(); unsigned long long k = T / DIV; N++;
    if (pnext && N >= pnext) { t->pause = !t->pause; np += t->pause; pnext = N + (t->pause ? 10000 + rp() % 4000000 : 100000 + rp() % 8000000); }
    if (qnext && N >= qnext) { t->h_adj = rq() & 15; t->v_adj = rq() & 15; nq++; qnext = N + 1000 + rq() % (2 * 520000); }
    if (t->ce_pix && qnext) {
      char b[80]; dots++;
      if (t->hs && !ohs) { if (hs0) { sprintf(b, "line %llu dots", dots - hs0); sy[b]++; } hs0 = dots; }
      if (!t->hs && ohs) { sprintf(b, "hsync %llu dots", dots - hs0); sy[b]++; }
      if (t->vs && !ovs) { if (vs0) { sprintf(b, "picture %llu dots = %.2f lines", dots - vs0, (dots - vs0) / 346.0); sy[b]++; } vs0 = dots; }
      if (!t->vs && ovs) { sprintf(b, "vsync %llu dots", dots - vs0); sy[b]++; }
      ohs = t->hs; ovs = t->vs;
    }
    if (ev) {
      if (S(io_wr)) fprintf(ev, "%llu W %d %02X\n", k, S(n), S(din));
      if (S(io_rd)) { int n = S(n), d = S(io_din); if (n > 3) fprintf(ev, "%llu R %d %02X\n", k, n, d); else if (last[n] != d) { last[n] = d; fprintf(ev, "%llu I %d %02X\n", k, n, d); } }
      if (S(snd__DOT__io_stb)) { int n = S(snd__DOT__n); if (S(snd__DOT__io_out)) fprintf(ev, "%llu S %d %02X\n", k, n, S(snd__DOT__din)); else fprintf(ev, "%llu Q %d %02X\n", k, n, S(snd__DOT__io_din)); }
    }
    if (tr && S(dbg_inst)) fprintf(tr, "%llu %04X %02X %02X\n", k, S(dbg_pc), S(dbg_op), S(dbg_d));
    if (au && S(speech_smp)) { signed char q = S(speech); fwrite(&q, 1, 1, au); }
    if (t->ce_pix) {
      if (!t->vb && ovb) skip = S(stop);
      ovb = t->vb;
      if (!t->hb && !t->vb) { pic.push_back(t->b); pic.push_back(t->g); pic.push_back(t->r); pic.push_back(0xff); }
      if (t->vb && !pvb && skip) pic.clear();
      else if (t->vb && !pvb) {
        fr++; if (ev) fprintf(ev, "%llu F %d\n", k, fr);
        if (pic.size() != 280 * 216 * 4) fprintf(stderr, "frame %d: %zu bytes\n", fr, pic.size());
        pic.resize(280 * 216 * 4); if (px) fwrite(pic.data(), 1, pic.size(), px); pic.clear();
      }
      pvb = t->vb;
    }
  }
  if (np) printf("%d pauses\n", np);
  if (nq) { printf("%d changes of position\n", nq); for (auto &q : sy) printf("%8ld x %s\n", q.second, q.first.c_str()); }
  if (ev) fclose(ev); if (px) pclose(px); if (au) fclose(au); if (tr) fclose(tr);
  FILE *f = fopen((out + ".nv").c_str(), "wb"); for (int i = 0; i < 64; i++) { t->nv_a = i; t->eval(); fputc(t->nv_dout, f); } fclose(f);
  return 0;
}
