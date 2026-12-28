// Runs the processor against single-step test files (flat text made by
// cpu_cases.py) and against a functional test program.
#include "Vcpu6502.h"
#include "Vcpu6502___024root.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <vector>
#define R(n) t->rootp->cpu6502__DOT__##n
static unsigned char mem[65536];
int main(int c, char **v) {
	auto *t = new Vcpu6502;
	auto ev = [&](int ck) { t->clk = ck; t->eval(); };
	t->irq_n = t->nmi_n = 1; t->ce = 1;
	t->reset = 1; ev(0); ev(1); t->reset = 0; ev(0);
	auto step = [&]() { t->clk = 0; t->eval(); t->din = mem[t->addr]; t->eval(); if (t->we) mem[t->addr] = t->dout; ev(1); };
	if (!strcmp(v[1], "func")) {
		FILE *f = fopen(v[2], "rb"); if (fread(mem, 1, 65536, f) != 65536) return 2; fclose(f);
		mem[0xfffc] = 0x00; mem[0xfffd] = 0x04;
		int last = -1; long n = 0;
		for (;; n++) {
			ev(0);
			if (t->sync) { if (t->addr == last && !R(poll)) break; last = t->addr; }
			step(); if (n > 200000000) break;
		}
		printf("stopped at %04x after %ld cycles (pass = 3469)\n", last, n); return last != 0x3469;
	}
	long bad = 0, all = 0; int op, n, x[7];
	FILE *f = fopen(v[1], "r");
	while (fscanf(f, "%x", &op) == 1) {
		auto rd = [&]() { for (int i = 0; i < 6; i++) if (fscanf(f, "%d", x + i) != 1) exit(2); };
		rd();
		R(pc) = x[0]; R(s) = x[1]; R(a) = x[2]; R(x) = x[3]; R(y) = x[4]; int p = x[5];
		R(fn) = p >> 7 & 1; R(fv) = p >> 6 & 1; R(fd) = p >> 3 & 1; R(fi) = p >> 2 & 1; R(fz) = p >> 1 & 1; R(fc) = p & 1;
		R(t) = 0; R(poll) = 0; R(rst_req) = 0; R(nmi_req) = 0; R(in_rst) = 0;
		if (fscanf(f, "%d", &n) != 1) return 2; int ad, da; for (; n--;) { if (fscanf(f, "%d %d", &ad, &da) != 2) return 2; mem[ad] = da; }
		rd(); std::vector<std::pair<int,int>> fin; if (fscanf(f, "%d", &n) != 1) return 2;
		for (; n--;) { if (fscanf(f, "%d %d", &ad, &da) != 2) return 2; fin.push_back({ad, da}); }
		if (fscanf(f, "%d", &n) != 1) return 2; bool ok = true; int cyc = n, w;
		for (; n--;) {
			if (fscanf(f, "%d %d %d", &ad, &da, &w) != 3) return 2;
			ev(0); t->din = mem[t->addr]; t->eval();
			if (t->addr != ad || t->we != w || (w ? t->dout : mem[ad]) != da) ok = false;
			step();
		}
		ev(0);
		int q = R(fn) << 7 | R(fv) << 6 | 32 | R(fd) << 3 | R(fi) << 2 | R(fz) << 1 | R(fc);
		if (!t->sync || R(pc) != x[0] || R(s) != x[1] || R(a) != x[2] || R(x) != x[3] || R(y) != x[4] || q != (x[5] & ~16)) ok = false;
		for (auto &e : fin) if (mem[e.first] != e.second) ok = false;
		all++; if (!ok && bad++ < 3) printf("fail %02x cycles %d a=%02x want %02x p=%02x want %02x pc %04x/%04x sync %d\n", op, cyc, R(a), x[2], q, x[5], R(pc), x[0], t->sync);
	}
	printf("%s: %ld of %ld ok\n", v[1], all - bad, all); return bad != 0;
}
