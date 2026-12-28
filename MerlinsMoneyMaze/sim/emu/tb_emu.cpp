// The whole core driven over HPS_BUS with the same words MiSTer sends (Main_MiSTer: arcade_nvm_save, arcade_nvm_load, MENU_SAVE_CHECK).
//   tb_emu rom.bin seed script=<file> frames=<n> [saves=<n>] [pausemenu=0|1] [keep=<n>] [after=<n>] [slow=1] [out=<prefix>]
// Plays the script. At random moments the menu opens and the battery RAM is saved if the core asks for it.
// keep of the saves are followed up: one copy of the core gets the Reset of the menu and plays on with its RAM (the "machine that
// was never off"), another one is started new, gets the ROMs and the saved file, and both have to hold the same for "after" pictures.
#include "Vemutop.h"
#include "Vemutop___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <map>
#include <string>
#include <vector>
#include <algorithm>
#include <fstream>
#include <sstream>
#include <unistd.h>
#include <sys/wait.h>
#define E(x) t->rootp->emutop__DOT__emu__DOT__##x
#define NV (&E(board__DOT__nv_ram__DOT__mem)[0])
typedef std::vector<unsigned char> bytes; typedef unsigned long long u64;
const long F = 264 * 384 * DOTS; const double MS = 6144. * DOTS;
Vemutop *t; VerilatedContext *ctx; u64 rs = 1; long clk = 0, pics = 0, held = 0; bool pe = 0, run_ = 0; int gap = 10;
long hs0 = -1, vs0 = -1; bool hs = 0, vs = 0; std::map<long, long> hp, vp, hw;
unsigned rnd(unsigned n) { rs = rs * 6364136223846793005ull + 1442695040888963407ull; return (unsigned)((rs >> 33) % n); }
bytes load(const std::string &n) { FILE *f = fopen(n.c_str(), "rb"); if (!f) { perror(n.c_str()); exit(2); } fseek(f, 0, 2); bytes b(ftell(f)); rewind(f); if (fread(b.data(), 1, b.size(), f) != b.size()) exit(2); fclose(f); return b; }
void store(const std::string &n, const bytes &b) { FILE *f = fopen(n.c_str(), "wb"); fwrite(b.data(), 1, b.size(), f); fclose(f); }
// one clock; true at the start of the vertical blanking of a picture
bool tick() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); clk++;
	if (t->hs != hs) { if (t->hs) { if (hs0 >= 0) hp[clk - hs0]++; hs0 = clk; } else if (hs0 >= 0) hw[clk - hs0]++; hs = t->hs; }
	if (t->vs != vs) { if (t->vs) { if (vs0 >= 0) vp[clk - vs0]++; vs0 = clk; } vs = t->vs; }
	bool p = E(board__DOT__picture_end), r = p && !pe; pe = p; if (r) pics++; return r; }
void wait(long n) { while (n-- > 0) tick(); }
int word(int v) { t->din = v; t->strobe = 1; tick(); t->strobe = 0; wait(2); while (t->hold) { tick(); held++; } wait(gap + rnd(gap)); return t->dout; }
void fpga(bool on) { wait(4 + rnd(20)); t->fp = on; wait(4 + rnd(20)); }
int uio(std::vector<int> w) { wait(4 + rnd(20)); t->io = 1; wait(4 + rnd(20)); int r = 0; for (int x : w) r = word(x); t->io = 0; wait(4 + rnd(20)); return r; }
void index_(int n) { fpga(1); word(0x55); word(n); fpga(0); }
void tx(int v) { fpga(1); word(0x53); word(v); fpga(0); }
void send(int ix, const bytes &b, bool line = false) { index_(ix); tx(0xff); fpga(1); word(0x54); for (auto x : b) word(x); fpga(0); if (line) { while (!tick()); wait(F / 16); } tx(0); }
bytes receive(int ix, int n) { bytes b(n); index_(ix); tx(0xaa); fpga(1); word(0x54); for (auto &x : b) x = word(0); fpga(0); tx(0); return b; }
unsigned status_ = 0; void status(unsigned v) { status_ = v; uio({0x1e, (int)(v & 0xffff), (int)(v >> 16), 0, 0, 0, 0, 0, 0}); }
std::map<std::string, long> o = {{"in0", 0xff}, {"in2", 0x0f}, {"in3", 0xff}, {"in4", 0xf0}, {"btn", 0}, {"joy", 0}, {"solve", 0}, {"hold", 0}, {"frames", 1000}, {"saves", 6}, {"pausemenu", 1}, {"keep", 2}, {"after", 400}, {"slow", 0}};
void switches() { send(254, bytes{(unsigned char)o["in0"], (unsigned char)o["in2"], (unsigned char)o["in3"], (unsigned char)o["in4"], 0, 0, 0, 0}); }
bytes ram() { return bytes(NV, NV + 2048); }
bytes rom;
void power() { ctx = new VerilatedContext; t = new Vemutop(ctx); clk = 0; hs0 = vs0 = -1; hs = vs = pe = 0; t->locked = 0; t->rst = 1; wait(1000 + rnd(9000)); t->locked = 1; wait(rnd(9000)); t->rst = 0; wait(rnd(F)); status(status_); send(0, rom); wait(rnd(3 * F)); }
int solve() {
	auto *m = &E(board__DOT__oram__DOT__mem)[0]; static const int mv[4][4] = {{0,-1,1,8},{0,1,4,4},{1,0,2,1},{-1,0,8,2}};
	int c0 = m[0x6df], r0 = m[0x6e0]; if (!m[0x6c2] || (c0 == 0x15 && r0 == 0x1a)) return 0;
	std::vector<int> seen(1024, -1), q{0x15 + 0x1a * 32}; seen[q[0]] = 0;
	for (size_t i = 0; i < q.size(); i++) { int c = q[i] & 31, w = q[i] >> 5; if (c == c0 && w == r0) return seen[q[i]];
		for (auto &k : mv) { int a = c - k[0], b = w - k[1]; if (a >= 0 && a < 22 && b >= 0 && b < 27 && seen[a + b * 32] < 0 && !(m[(0x3a3 + b - a * 32) & 0x7ff] & k[2])) { seen[a + b * 32] = k[3]; q.push_back(a + b * 32); } } }
	return 0; }
int differ(const bytes &a, const bytes &b, int from, int to, std::string *s = nullptr) { int n = 0; for (int i = from; i < to; i++) if (a[i] != b[i]) { if (s && n < 8) { char q[40]; sprintf(q, " %04x:%02x>%02x", 0x5000 + i, a[i], b[i]); *s += q; } n++; } return n; }
int main(int c, char **v)
{
	setvbuf(stdout, 0, _IOLBF, 0); rom = load(v[1]); rs = atoi(v[2]) * 77777ull + 5; for (int i = 0; i < 5; i++) rnd(9);
	std::map<std::string, std::string> s; for (int i = 3; i < c; i++) { std::string a = v[i]; size_t e = a.find('='); s[a.substr(0, e)] = a.substr(e + 1); o[a.substr(0, e)] = strtol(a.substr(e + 1).c_str(), 0, 0); }
	std::multimap<long, std::pair<std::string, long>> script; { std::ifstream f(s["script"]); if (!f) return 2; std::string l; while (std::getline(f, l)) { std::istringstream q(l); double fr; std::string n, x; if (q >> fr >> n >> x) script.insert({(long)fr, {n, strtol(x.c_str(), 0, 0)}}); } }
	std::string out = s.count("out") ? s["out"] : "save"; int bad = 0; gap = (o["slow"] ? 60 : DOTS == 8 ? 8 : 4);
	status_ = o["pausemenu"] ? 0 : 1u << 13; power(); switches(); wait(rnd(F));
	// moments for the menu: random clocks of the run, one shortly after the start, the last at the end
	std::multimap<long, int> when; long n = o["frames"]; for (int i = 0; i < o["saves"]; i++) when.insert({40 + rnd(n - 60), 1}); when.insert({n - 1, 1});
	std::vector<long> follow; { std::vector<long> w; if (o["keep"]) for (auto &x : when) w.push_back(x.first); if (w.size()) follow.push_back(w.back()); while ((long)follow.size() < o["keep"] && follow.size() < w.size()) { long x = w[rnd(w.size())]; bool h = false; for (long y : follow) h |= y == x; if (!h) follow.push_back(x); } }
	bytes file; bool have = false; long most = 0, fr = 0, asked = 0, quiet = 0, moved = 0, torn = 0, lost = 0, missed = 0, needless = 0, followed = 0, wrote = 0; int joy = 0; bytes prev = ram();
	while (fr < n) {
		while (!tick());
		fr++; bytes now = ram(); wrote += differ(prev, now, 0, 0x700) != 0; prev = now;
		int oj = joy; bool sw = false; auto e = script.equal_range(fr);
		for (auto i = e.first; i != e.second; ++i) { o[i->second.first] = i->second.second; if (i->second.first.substr(0, 2) == "in") sw = true; if (i->second.first == "reset") status((status_ & ~1u) | (i->second.second & 1)); }
		if (sw) switches();
		joy = (int)(o["btn"] | o["joy"] | (o["solve"] ? solve() : 0)); if (joy != oj) uio({2, joy, 0});
		auto m = when.equal_range(fr); if (m.first == m.second) continue;
		wait(rnd(F * 9 / 10)); bool loud = E(changed); bytes before = ram(); bool should = !have || differ(file, before, 0, 0x700);
		t->osd = 1; long d = (rnd(2) ? 200 + rnd(20000) : rnd(1500000)) * DOTS / 8; wait(d);                       // MiSTer asks some time after it opened the menu
		int a = uio({0x3c}); bool req = (a & 0xff) == 1;
		if (req) { if ((a >> 8) != 4) { printf("index %d WRONG\n", a >> 8); bad++; }
			asked++; bytes r0 = ram(); bool ran = E(board__DOT__run); held = 0; file = receive(4, 2048); bytes r1 = ram(); have = true; std::string x; int d0 = differ(file, r0, 0, 2048), d1 = differ(file, r1, 0, 2048, &x);
			
			moved += differ(r0, r1, 0, 2048) != 0; torn += d0 && d1; bool stale = differ(file, r1, 0, 0x700) && !E(changed); lost += stale;
			most = std::max(most, held); if (d1) { printf("not one moment WRONG\n"); bad++; } printf("picture %ld: menu, asked after %.2f ms, machine %s, saved after a wait of %.2f ms. File and RAM differ in %d bytes before, %d after%s%s\n", fr, d / MS, ran ? "still runs" : "stands", held / MS, d0, d1, x.c_str(), stale ? " and the core does not know" : "");
		} else { quiet++; printf("picture %ld: menu, nothing to save%s\n", fr, should ? ", but the RAM is not as in the file: WRONG" : ""); if (should) { missed++; bad++; } }
		if (req && !should) needless++;
		(void)loud;
		if (o["pausemenu"]) { while (!tick()); while (!tick()); bytes x = ram(); wait(F * 3); if (differ(x, ram(), 0, 2048)) { printf("RAM changed in the menu WRONG\n"); bad++; }
			// the menu once more without play in between: the core asks only if the first file is not the last state
			t->osd = 0; wait(3000); t->osd = 1; wait(5000); bool again = (uio({0x3c}) & 0xff) == 1; int k = have ? differ(file, ram(), 0, 0x700) : 0;
			if (again != (k != 0)) { printf("  second menu: asked %d, %d bytes differ: %s\n", again, k, k ? "WRONG" : "needless"); if (k) bad++; else needless++; }
			if (again) { file = receive(4, 2048); if (differ(file, ram(), 0, 2048)) { printf("second save WRONG\n"); bad++; } else printf("  second menu: %d bytes were newer, saved, equal\n", k); } }
		bool f = false; for (long y : follow) f |= y == fr;
		if (f && have && o["pausemenu"]) { char q[40]; sprintf(q, "_%ld.nvm", fr); store(out + q, file); followed++; fflush(0); int pid = fork();
			if (!pid) { long after = o["after"]; int w = 0; uio({2, 0, 0}); o["in0"] = 0xff; o["in2"] = 0x0f; o["in4"] = 0xf0; switches();
				std::vector<bytes> A, B; auto record = [&](std::vector<bytes> &z) { for (long i = 0; i < after; i++) { while (!tick()); z.push_back(ram()); } };
				status(status_ | 1); bytes was = ram(); t->osd = 0; wait(2 * F); if (differ(ram(), was, 0, 2048) || differ(was, file, 0, 0x700)) { printf("  RAM changed by Reset WRONG\n"); w++; } while (!tick()); wait(F / 16); status(status_ & ~1u); record(A);
				delete t; bytes sf = load(out + q); power(); switches(); wait(rnd(20 * F)); hp.clear(); vp.clear(); hw.clear();
				index_(4); tx(0xff); fpga(1); word(0x54); for (auto x : sf) word(x); fpga(0); wait(2 * F); while (!tick()); wait(F / 16); if (differ(ram(), sf, 0, 2048)) { printf("  RAM is not the file after loading WRONG\n"); w++; } tx(0); if (differ(ram(), sf, 0, 0x700)) { printf("  first clocks WRONG\n"); w++; }
				record(B); long eq = 0; std::string x; for (long i = 0; i < after; i++) { if (!differ(A[i], B[i], 0, 0x700)) eq++; else if (x.empty()) { char r[40]; sprintf(r, " first %ld", i); x = r; differ(A[i], B[i], 0, 0x700, &x); } } std::string y; int last = differ(A.back(), B.back(), 0, 0x700, &y); if (last) w++;
				if (hp.size() != 1 || vp.size() != 1 || hw.size() != 1) { printf("  sync changed by loading WRONG\n"); w++; }
				auto h = [&](const bytes &z) { std::string r; char u[8]; for (int i = 0x400; i < 0x440; i++) { sprintf(u, "%02x", z[i]); r += u; } return r; };
				printf("  loaded into a new core: equal to the file; then %ld of %ld pictures equal to the machine that was never off%s; at the end %d bytes differ%s\n  5400-543F file %s\n  5400-543F end  %s\n", eq, after, x.c_str(), last, y.c_str(), h(sf).c_str(), h(B.back()).c_str()); fflush(0); _exit(w ? 1 : 0); }
			int st; waitpid(pid, &st, 0); if (st) bad++; }
		t->osd = 0; wait(200);
	}
	printf("%ld pictures, the battery RAM changed in %ld of them. %ld menus: %ld saves, %ld without need to save, %ld needless saves. RAM changed during %ld saves, neither state whole in %ld, a change unknown to the core in %ld. %ld files loaded again. MiSTer waited %.2f ms at most.\n", fr, wrote, asked + quiet, asked, quiet, needless, moved, torn, lost, followed, most / MS);
	if (hp.size() != 1 || vp.size() != 1 || hw.size() != 1) { printf("sync WRONG\n"); bad++; } else printf("sync: line %.4f kHz, picture %.4f Hz, always the same\n", MS / hp.begin()->first, MS * 1000 / vp.begin()->first);
	printf("%s\n", bad ? "WRONG" : "ok"); return bad ? 1 : 0;
}
