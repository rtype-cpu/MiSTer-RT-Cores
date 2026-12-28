// The T80 alone: an NMI at every possible clock around EI and around RETN, with
// the interrupt line low from then on. Inside the NMI's handler no interrupt may
// be taken before its RETN, and after it the interrupt has to come.
//   build: see t80_nmi.sh
#include "VT80pa.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <vector>
typedef unsigned char u8;
static int run(int mode, int at, int &taken, int &late)      // 1: interrupt inside the handler
{
	std::vector<u8> m(65536, 0);
	const u8 start[] = {0x31,0x00,0x90, 0xED,0x56};             // LD SP,9000  IM 1
	for (int i = 0; i < 5; i++) m[i] = start[i];
	int p = 5;
	if (mode == 0) for (int i = 0; i < 6; i++) { m[p++] = 0xF3; m[p++] = 0; m[p++] = 0xFB; m[p++] = 0; }   // DI NOP EI NOP
	else m[p++] = 0xFB;
	m[p] = 0x18; m[p + 1] = 0xFE;                               // JR to itself
	m[0x38] = 0x00; m[0x39] = 0x18; m[0x3A] = 0xFE;             // interrupt: stays there
	for (int i = 0x66; i < 0x6C; i++) m[i] = 0;                 // NMI: six NOPs, RETN
	m[0x6C] = 0xED; m[0x6D] = 0x45;
	VT80pa t; t.WAIT_n = 1; t.INT_n = 1; t.NMI_n = 1; t.BUSRQ_n = 1; t.OUT0 = 0; t.DIRSet = 0; t.SS_NMI_i = 0; t.SS_WZ_i = 0; t.RESET_n = 0; t.DI = 0;
	bool in = false, ret = false, oldm1 = true, bad = false; int nmis = 0, first = mode ? 60 : -1; taken = late = 0;
	for (int c = 0; c < 900; c++) {
		if (c == 8) t.RESET_n = 1;
		int T = c / 2;
		if (mode == 0) { t.NMI_n = !(T >= at); t.INT_n = !(T >= at); }
		else { bool one = T >= first && T < first + 4; t.NMI_n = !(one || T >= at); t.INT_n = !(T >= at); }
		t.CEN_p = !(c & 1); t.CEN_n = c & 1;
		t.CLK = 0; t.eval();
		t.DI = !t.IORQ_n ? 0xFF : m[t.A]; t.eval();
		t.CLK = 1; t.eval();
		if (!t.WR_n && !t.MREQ_n) m[t.A] = t.DO;
		bool m1 = t.M1_n;
		if (!m1 && oldm1 && t.IORQ_n) {
			int a = t.A;
			if (getenv("TRACE") && atoi(getenv("TRACE")) == at && mode) printf(" %d:%02X", T, a);
			// after an RETN to 66 (an NMI before the handler's first instruction) this is no
			// new NMI: IFF2 has been copied back, the interrupts are on as on a real Z80
			if (a == 0x66) { in = !ret; nmis += !ret; }
			else if (a == 0x38) { taken = 1; if (in) bad = true; break; }
			else if (a == 0x6D) in = false;
			ret = a == 0x6D;
		}
		oldm1 = m1;
	}
	late = nmis; return bad;
}
int main()
{
	for (int mode = 0; mode < 2; mode++) {
		int n = 0, bad = 0, none = 0, nested = 0; std::vector<int> w;
		for (int at = mode ? 64 : 20; at < (mode ? 160 : 160); at++) {
			int taken, k, b = run(mode, at, taken, k); n++; bad += b; none += !taken; nested += k > 1; if (b) w.push_back(at);
		}
		printf("%s: %d positions, interrupt inside the NMI's handler: %d, interrupt lost: %d, second NMI: %d |", mode ? "around RETN" : "around EI  ", n, bad, none, nested);
		for (int x : w) printf(" %d", x);
		printf("\n");
	}
}
