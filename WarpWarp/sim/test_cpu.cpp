// Counts the clock states of every 8080 instruction in cpu8080.sv and compares
// them with the data sheet. Run by test_cpu.sh.
#include "Vcpu8080.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>

static unsigned char mem[65536];
static Vcpu8080 *t;
static bool inta;

// one clock state: pulse f1, then f2, as warpwarp_board does
static bool state()
{
	bool m1 = false;
	for (int i = 0; i < 24; i++) {
		t->f1 = (i == 2); t->f2 = (i == 12);
		if (t->sync) { inta = t->dout & 1; if (i == 23 && (t->dout & 0x20)) m1 = true; }
		t->din = inta ? 0xff : mem[t->a];
		t->clk = 0; t->eval(); t->clk = 1; t->eval();
		if (!t->wr_n) mem[t->a] = t->dout;
	}
	return m1;                       // the first state of an instruction
}

static int documented(int op, bool taken)
{
	static const char low[] =
		"4,10,7,5,5,5,7,4,4,10,7,5,5,5,7,4,4,10,7,5,5,5,7,4,4,10,7,5,5,5,7,4,"
		"4,10,16,5,5,5,7,4,4,10,16,5,5,5,7,4,4,10,13,5,10,10,10,4,4,10,13,5,5,5,7,4,";
	static const int high[64] = {
		5,10,10,10,11,11,7,11, 5,10,10,10,11,17,7,11, 5,10,10,10,11,11,7,11, 5,10,10,10,11,17,7,11,
		5,10,10,18,11,11,7,11, 5,5,10,4,11,17,7,11, 5,10,10,4,11,11,7,11, 5,5,10,4,11,17,7,11 };
	if (op < 0x40) { const char *p = low; for (int i = 0; i < op; i++) p = strchr(p, ',') + 1; return atoi(p); }
	if (op < 0x80) return op == 0x76 ? 7 : ((op & 7) == 6 || (op & 0x38) == 0x30) ? 7 : 5;
	if (op < 0xc0) return (op & 7) == 6 ? 7 : 4;
	int n = high[op - 0xc0];
	if (taken && ((op & 7) == 0 || (op & 7) == 4)) n += 6;
	return n;
}

// state count of the instruction at 0x110 with the flags f
static int measure(int op, int f, bool irq)
{
	memset(mem, 0, sizeof mem);
	// LXI SP,8002  POP PSW  LXI SP,8000  LXI H,9000  JMP 110
	const unsigned char p[] = {0x31,0x02,0x80, 0xf1, 0x31,0x00,0x80, 0x21,0x00,0x90, 0xc3,0x10,0x01};
	memcpy(mem, p, sizeof p);
	mem[0x8002] = f; mem[0x8003] = 0; mem[0x8000] = 0x00; mem[0x8001] = 0x02;
	if (irq) mem[0x10d] = 0;
	mem[0x110] = irq ? 0xfb : op; mem[0x111] = 0x00; mem[0x112] = 0x02;
	t->irq = 0; t->reset = 1; for (int i = 0; i < 8; i++) state();
	t->reset = 0;
	int n = 0, start = -1, seen = 0;
	for (n = 0; n < 400; n++) {
		bool m1 = state();
		if (irq && start < 0 && m1 && t->a == 0x111) t->irq = 1;
		if (!m1) continue;
		if (start >= 0) return n - start;
		if (irq ? inta : t->a == 0x110) start = n;
		seen = 1;
	}
	return op == 0x76 && seen ? -1 : 0;
}

int main()
{
	t = new Vcpu8080; t->ready = 1;
	t->irq = 0;
	int bad = 0;
	for (int op = 0; op < 256; op++) {
		if (op == 0x76) continue;        // HLT does not end
		for (int k = 0; k < 2; k++) {
			int f = k ? 0xd7 : 0x02;
			int cc = (op >> 3) & 7, bit = (cc >> 1) == 0 ? 0x40 : (cc >> 1) == 1 ? 1 : (cc >> 1) == 2 ? 4 : 0x80;
			bool cond = op >= 0xc0 && ((op & 7) == 0 || (op & 7) == 4);
			bool taken = cond && (((f & bit) != 0) == ((cc & 1) != 0));
			int got = measure(op, f, false), want = documented(op, taken);
			if (got != want) { printf("op %02x flags %02x: %d states, data sheet %d\n", op, f, got, want); bad++; }
		}
	}
	int n = measure(0, 2, true);
	printf("interrupt RST 7: %d states, data sheet 11\n", n);
	if (n != 11) bad++;
	printf("%d differences\n", bad);
	return bad != 0;
}
