// An NMI at every moment around EI and RETN, with INT held low all the time: no maskable interrupt
// may come before the NMI handler has returned.
//   verilator --cc --exe --build -Wno-fatal -Mdir obj_nmi -o tbn --top-module T80pa obj/cpu/T80pa.v tb_nmi.cpp && obj_nmi/tbn
#include "VT80pa.h"
#include "verilated.h"
#include <cstdio>
#include <cstring>
int main()
{
	unsigned char m[65536]; memset(m, 0, sizeof m);
	const unsigned char start[] = {0x31,0x00,0x80, 0xED,0x56, 0xFB,0x00,0x00,0x00, 0x18,0xFA};       // LD SP; IM 1; loop: EI, 3 NOP, JR loop
	memcpy(m, start, sizeof start);
	m[0x38] = 0x00; m[0x39] = 0xC9;                                     // INT: NOP, RET, still disabled
	const unsigned char nmi[] = {0,0,0,0,0,0,0,0, 0xED,0x45};            // NMI: 8 NOP, RETN
	memcpy(m + 0x66, nmi, sizeof nmi);
	int inside = 0, runs = 0, nmis = 0, ints = 0, in_nmi = 0;
	for (int gap = 20; gap < 220; gap++) for (int at = 100; at < 180; at++) {      // clocks: two NMIs, the second also around the RETN of the first
		auto *t = new VT80pa; runs++;
		bool old = false, bad = false, nested = false; int last = 0;
		t->RESET_n = 0; t->WAIT_n = 1; t->INT_n = 0; t->NMI_n = 1; t->BUSRQ_n = 1; t->CEN_p = 0; t->CEN_n = 0; t->DI = 0; t->CLK = 0; t->eval();
		for (int c = 0; c < 1100; c++) {
			t->RESET_n = c > 8; int k = c / 2 - 8;
			t->NMI_n = !((k >= at && k < at + 4) || (k >= at + gap && k < at + gap + 4));
			t->CEN_p = !(c & 1); t->CEN_n = c & 1;
			if (!t->MREQ_n && !t->RD_n) t->DI = m[t->A];
			if (!t->IORQ_n && !t->M1_n) t->DI = 0xFF;
			t->CLK = 0; t->eval(); t->CLK = 1; t->eval();
			if (!t->MREQ_n && !t->WR_n) { m[t->A] = t->DO; last = t->A; }
			bool f = !t->M1_n && !t->MREQ_n && !t->RD_n;                // opcode fetch
			if (f && !old) {
				int back = m[last] | m[(last + 1) & 0xffff] << 8;
				if (t->A == 0x66) { nmis++; if (back >= 0x66 && back <= 0x6F) nested = true; }   // its RETN rightly lets INTs into the first handler
				if (t->A == 0x38) { ints++; if (back >= 0x66 && back <= 0x6F && !nested) bad = true; }
			}
			old = f;
		}
		inside += bad; in_nmi += nested; delete t;
	}
	printf("%d runs, %d NMIs, %d INTs; %d runs with an NMI inside an NMI (left out); others with an INT inside the NMI handler: %d\n", runs, nmis, ints, in_nmi, inside);
	return inside != 0;
}
