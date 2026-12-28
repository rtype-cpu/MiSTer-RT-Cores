// The processor with an NMI at every moment, also right after EI, while INT is held: no INT may come inside the NMI routine, and none of them may be lost
#include "VT80pa.h"
#include <cstdio>
#include <cstring>
int main() {
	unsigned char m[65536]; long bad = 0, runs = 0, afterei = 0, lost = 0, dead = 0;
	for (int at = 0; at < 400; at++) {
		memset(m, 0, sizeof m); const unsigned char a[] = {0x31, 0x00, 0x90, 0xED, 0x56, 0xF3, 0x3C, 0xFB, 0x04, 0x00, 0x18, 0xF9}; memcpy(m, a, sizeof a); // LD SP; IM 1; L: DI; INC A; EI; INC B; NOP; JR L
		const unsigned char i[] = {0xF5, 0xF1, 0xFB, 0xC9}; memcpy(m + 0x38, i, 4); const unsigned char n[] = {0xF5, 0x00, 0x00, 0x00, 0xF1, 0xED, 0x45}; memcpy(m + 0x66, n, 7); // INT: PUSH POP EI RET; NMI: PUSH NOPs POP RETN
		auto *t = new VT80pa; t->RESET_n = 0; t->WAIT_n = t->INT_n = t->NMI_n = t->BUSRQ_n = 1; t->DIRSet = 0; t->SS_WZ_i = 0; t->SS_NMI_i = 0; t->OUT0 = 0; t->DI = 0; t->CLK = 0; t->eval();
		int in = 0, nmis = 0; long after = 0; bool om1 = 1; int last = 0, op = 0;
		for (long c = 0; c < 3000; c++) for (int h = 0; h < 2; h++) {
			if (c == 20) { t->RESET_n = 1; t->INT_n = 1; } if (c == 100) t->INT_n = 0; t->NMI_n = !(c >= 400 + at && c < 500 + at);
			t->CEN_p = !h; t->CEN_n = h; t->CLK = 0; t->eval(); t->CLK = 1; t->eval(); if (!t->MREQ_n && !t->WR_n) m[t->A] = t->DO; t->DI = (!t->IORQ_n && !t->M1_n) ? 0xff : m[t->A];
			bool f = !t->M1_n && !t->MREQ_n && !t->RD_n; if (f && om1 == 0) { int p = t->A; if (p == 0x66) { nmis++; in = 1; if (op == 0xFB) afterei++; } if (p == 0x38) { if (in) { bad++; } if (nmis) after++; } if (p == 0x6C) in = 0; op = m[p]; } om1 = f;
		}
		runs++; if (nmis != 1) lost++; if (after < 5) dead++; delete t;
	}
	printf("NMI at %ld moments, %ld right after EI: INT inside the NMI routine %ld, NMI not taken once %ld, no INT afterwards %ld\n", runs, afterei, bad, lost, dead); return bad || lost || dead || !afterei;
}
