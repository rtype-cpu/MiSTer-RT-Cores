// YM2413 alone: writes as the Z80 makes them, one note of patch 3 and the rhythm; pcen every DIV clocks
#include "VIKAOPLL.h"
#include <cstdio>
#include <cstdlib>
int main(int c, char **v) {
	int DIV = atoi(v[1]); auto *t = new VIKAOPLL; long n = 0; int peak = 0; long edges = 0;
	auto clk = [&] { t->i_phiM_PCEN_n = (n % DIV) != 0; n++; t->i_XIN_EMUCLK = 0; t->eval(); t->i_XIN_EMUCLK = 1; t->eval(); int s = (short)t->o_ACC_SIGNED; if (abs(s) > peak) peak = abs(s); };
	auto M = [&](int k) { for (int i = 0; i < k * DIV; i++) clk(); };
	t->i_ACC_SIGNED_MOVOL = 2; t->i_ACC_SIGNED_ROVOL = 3; t->i_CS_n = 1; t->i_WR_n = 1; t->i_IC_n = 0; M(atoi(v[2])); t->i_IC_n = 1; M(2000);
	int gap = atoi(v[3]);
	auto wr = [&](int a, int d) { for (int k = 0; k < 2; k++) { t->i_A0 = k; t->i_D = k ? d : a; M(1); t->i_CS_n = 0; t->i_WR_n = 0; M(2); t->i_CS_n = 1; t->i_WR_n = 1; M(k ? 100 : gap); } };
	wr(0x30, 0x30); wr(0x10, 0x80); wr(0x20, 0x15); peak = 0; M(200000); printf("div %d reset %d gap %d: note peak %d", DIV, atoi(v[2]), gap, peak);
	wr(0x20, 0x05); M(3000000); peak = 0; wr(0x16, 0x20); wr(0x26, 5); wr(0x0e, 0x30); M(100000); printf(", bass drum peak %d\n", peak);
}
