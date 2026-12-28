// The 2650 against MAME's: random programs in random memory, compared after each instruction.
//   tb_cpu seed blocks      a block is 400 instructions from a random state
#include "Vs2650.h"
#include "Vs2650___024root.h"
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>
#include <vector>
typedef uint8_t u8; typedef unsigned long long ull;
static ull rs = 1; static unsigned rnd() { rs ^= rs << 13; rs ^= rs >> 7; rs ^= rs << 17; return rs >> 16; }
struct Tr { int k, a, d; bool operator!=(const Tr &o) const { return k != o.k || a != o.a || d != o.d; } };   // kind: 1 memory write, 2 port read, 3 port write, 4 flag
static u8 port_value(int n, int a) { return (n * 73 + a * 29 + 17) ^ (n >> 3); }
struct Mem { u8 m[0x8000]; std::vector<Tr> t; int ports = 0;
	u8 rd(int a) { return m[a & 0x7fff]; } void wr(int a, u8 d) { m[a & 0x7fff] = d; t.push_back({1, a & 0x7fff, d}); }
	u8 prd(int a) { u8 d = port_value(ports++, a); t.push_back({2, a, d}); return d; } void pwr(int a, u8 d) { t.push_back({3, a, d}); } };
namespace ref {
	enum { S2650_CTRL_PORT = 0, S2650_DATA_PORT = 1, CLEAR_LINE = 0 };
	struct Cpu { Mem *M; int sense = 0, vec = 0, intacks = 0;
		struct P { Mem *&M; u8 read_byte(int a) { return M->rd(a); } void write_byte(int a, u8 d) { M->wr(a, d); } } m_program{M}, m_cprogram{M};
		struct D { Mem *&M; int base; u8 read_byte(int a) { return M->prd(base + a); } void write_byte(int a, u8 d) { M->pwr(base + a, d); } } m_data{M, 0x100}, m_io{M, 0};
		struct S { int &s; bool isunset() { return false; } int operator()() { return s; } } m_sense_handler{sense};
		void m_flag_handler(int) {} void standard_irq_callback(int, int) {}
		int m_intack_handler() { intacks++; m_irq_state = 0; return vec; }
		static int sext(int v, int n) { v &= (1 << n) - 1; return v & (1 << (n - 1)) ? v - (1 << n) : v; }
		uint16_t m_ppc = 0, m_page = 0, m_iar = 0, m_ea = 0; u8 m_psl = 0, m_psu = 0, m_r = 0, m_reg[7] = {}, m_halt = 0, m_ir = 0; uint16_t m_ras[8] = {}; u8 m_irq_state = 0; int m_icount = 0;
#include "ref2650.h"
	};
}
int main(int c, char **v) {
	int seed = c > 1 ? atoi(v[1]) : 1, blocks = c > 2 ? atoi(v[2]) : 1000; rs = seed * 0x9E3779B97F4A7C15ull + 7;
	static Mem ma, mb; auto *t = new Vs2650; auto *r = t->rootp; ref::Cpu R; R.M = &ma;
	#define Q(x) r->s2650__DOT__##x
	static ull seen[256]; ull n = 0, irqs = 0, halts = 0; int maxcy = 0;
	auto clk = [&] { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	t->reset = 1; t->ce = 0; t->halt_n = 1; clk(); t->reset = 0;
	if (Q(st) || Q(iar) || Q(psl) != 0x0a) { printf("reset state wrong\n"); return 1; }
	for (int b = 0; b < blocks; b++) {
		for (int i = 0; i < 0x8000; i += 4) { unsigned x = rnd(); memcpy(ma.m + i, &x, 4); }
		memcpy(mb.m, ma.m, 0x8000); ma.t.clear(); mb.t.clear(); ma.ports = mb.ports = 0;
		// the same random state in both
		R.m_page = rnd() & 0x6000; R.m_iar = rnd() & 0x1fff; R.m_psl = rnd(); R.m_psu = rnd() & 0x67; R.m_halt = 0; R.m_irq_state = 0;
		int bank = R.m_psl >> 4 & 1; for (int i = 0; i < 7; i++) R.m_reg[i] = rnd(); for (int i = 0; i < 8; i++) Q(ras)[i] = R.m_ras[i] = rnd() & 0x7fff;
		Q(st) = 0; Q(page) = R.m_page >> 13; Q(iar) = R.m_iar; Q(sp) = R.m_psu & 7; Q(ii) = R.m_psu >> 5 & 1; Q(fo) = R.m_psu >> 6 & 1;
		int p = R.m_psl; Q(c) = p & 1; Q(com) = p >> 1 & 1; Q(ovf) = p >> 2 & 1; Q(wc) = p >> 3 & 1; Q(rs) = bank; Q(idc) = p >> 5 & 1; Q(cc) = p >> 6;
		auto reg = [&](int i) -> decltype(Q(r)[0]) & { return Q(r)[i == 0 ? 0 : !Q(rs) ? i : i < 4 ? i + 3 : i - 3]; };
		for (int i = 0; i < 7; i++) reg(i) = R.m_reg[i];
		int rack = R.intacks = 0; t->irq = 0; bool dead = false;
		for (int k = 0; k < 400 && !dead; k++) {
			if (rnd() % 16 == 0) R.m_irq_state = 1, t->irq = 1, R.vec = rnd() & 0xff;
			R.sense = t->sense = rnd() & 1;
			int pc = R.m_page + R.m_iar, op = ma.m[pc], psl0 = R.m_psl; bool ret = false; bool irq_first = R.m_irq_state && !(R.m_psu & 0x20);
			R.m_icount = 1; R.execute_run(); int want = 1 - R.m_icount; if (irq_first) op = R.m_ir; else op = R.m_ir;
			if (op == 0x40) want = 0;
			seen[op]++; n++; int cy = 0, did = 0; bool halted = false;
			// the core: until it has done as many instructions and interrupts
			while (!did || rack != R.intacks) {
				bool intr = false, started = false; int guard = 0;
				do {
					t->ce = 0; t->eval();
					bool s = t->first; if (started && s) { halted = Q(st) == 8; if (!(halted && rack != R.intacks)) break; }
					started = true;
					if (t->intack) { t->din = R.vec; intr = true; }
					else if (t->io) { if (t->rd) t->din = mb.prd(t->io_ext ? t->addr & 0xff : 0x100 + (t->addr >> 14)); }
					else t->din = mb.rd(t->addr);
					t->eval();
					if (t->wr) { if (t->io) mb.pwr(t->io_ext ? t->addr & 0xff : 0x100 + (t->addr >> 14), t->dout); else mb.wr(t->addr, t->dout); }
					bool ia = t->intack; t->ce = 1; clk(); cy++; if (ia) { rack++; irqs++; t->irq = 0; }
					ret |= t->ret_taken;
				} while (++guard < 40);
				if (guard >= 40) { printf("hangs\n"); return 1; }
				if (!intr) did++;
			}
			t->ce = 0; t->eval();
			if (ret) want -= 6;
			if (cy > maxcy) maxcy = cy;
			int hp = halted ? (Q(iar) - 1) & 0x1fff : Q(iar);
			std::string bad;
			if (hp != R.m_iar || Q(page) != R.m_page >> 13) bad += " pc";
			if (Q(psl) != R.m_psl) bad += " psl";
			if ((Q(psu) & 0x7f) != (R.m_psu & 0x7f)) bad += " psu";
			for (int i = 0; i < 7; i++) if (reg(i) != R.m_reg[i]) bad += " r" + std::to_string(i);
			for (int i = 0; i < 8; i++) if (Q(ras)[i] != R.m_ras[i]) bad += " ras";
			if (op != 0x40 && cy * 3 != want) bad += " cycles";
			if (halted != (R.m_halt != 0)) bad += " halt";
			if (ma.t.size() != mb.t.size()) bad += " transfers"; else for (size_t i = 0; i < ma.t.size(); i++) if (ma.t[i] != mb.t[i]) { bad += " transfer"; break; }
			ma.t.clear(); mb.t.clear();
			if (bad.size()) {
				printf("block %d instruction %d at %04x: %02x %02x %02x differs:%s\n pc %04x/%04x psl %02x/%02x (before %02x) psu %02x/%02x cycles %d/%d\n", b, k, pc, op, ma.m[(pc + 1) & 0x7fff], ma.m[(pc + 2) & 0x7fff], bad.c_str(),
					Q(page) << 13 | hp, R.m_page + R.m_iar, Q(psl), R.m_psl, psl0, Q(psu), R.m_psu, cy * 3, want); return 1; }
			if (halted) { halts++; if (R.m_psu & 0x20) dead = true; else { R.m_irq_state = 1; t->irq = 1; R.vec = rnd() & 0xff; } }
		}
	}
	int un = 0; ull lo = ~0ull; for (int i = 0; i < 256; i++) { if (!seen[i]) un++; if (seen[i] < lo) lo = seen[i]; }
	printf("equal: %llu instructions, %llu interrupts, %llu halts, codes never run %d, each code at least %llu times, longest %d cycles\n", n, irqs, halts, un, lo, maxcy);
}
