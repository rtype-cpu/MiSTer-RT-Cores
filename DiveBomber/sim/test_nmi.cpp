// T80s alone: length of the NMI and INT answers, and no INT inside an NMI handler, with NMIs at every distance
// verilator --cc --exe --build -Wno-fatal -Mdir obj_nmi -o test_nmi --top-module T80s obj/t80s.v test_nmi.cpp
#include "VT80s.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <map>
static unsigned char m[65536]; static VT80s *t; static long now = 0;
static void clk() {
	t->DI = !t->IORQ_n && !t->M1_n ? 0xff : m[t->A]; t->CLK = 0; t->eval();
	if (!t->MREQ_n && !t->WR_n) m[t->A] = t->DO;
	t->CLK = 1; t->eval(); now++;
}
static void start() { t->RESET_n = 0; t->NMI_n = t->INT_n = 1; for (int i = 0; i < 9; i++) clk(); t->RESET_n = 1; }
static void put(int a, std::initializer_list<int> b) { for (int x : b) m[a++] = x; }
int main() {
	t = new VT80s; t->CEN = t->WAIT_n = t->BUSRQ_n = 1; srand(1);
	// 1: a row of NOPs, one NMI or INT now and then: clocks from the start of the answer to the first fetch of the handler
	for (int irq = 0; irq < 2; irq++) {
		memset(m, 0, sizeof m); put(0, {0x31, 0, 0x80, 0xed, 0x56, 0xfb, 0xc3, 0, 1}); put(0x38, {0xfb, 0xed, 0x4d}); put(0x66, {0xed, 0x45});
		for (int a = 0x100; a < 0x400; a++) m[a] = 0; put(0x400, {0xc3, 0, 1}); start(); std::map<long, int> len; long last = 0, req = 0; bool om = 1; int at = irq ? 0x38 : 0x66;
		for (int i = 0; i < 400000; i++) {
			if (i > 100 && i % 397 == 0) { req = now; (irq ? t->INT_n : t->NMI_n) = 0; }
			bool ack = !t->IORQ_n && !t->M1_n; clk(); if (irq ? ack : now - req > 8) t->INT_n = t->NMI_n = 1;
			if (!t->M1_n && om) { if (t->A == at) len[now - last]++; last = now; } om = t->M1_n;
		}
		printf("%s answer:", irq ? "INT" : "NMI"); for (auto &x : len) printf(" %ld clocks x%d", x.first, x.second); puts(irq ? " (a Z80 takes 13)" : " (a Z80 takes 11)");
	}
	// 2: INT is always asked for, its handler is EI, RETI as in the game; NMIs at random distances
	memset(m, 0, sizeof m); put(0, {0x31, 0, 0x80, 0xed, 0x56, 0xfb, 0xc3, 0, 1}); put(0x38, {0xfb, 0xed, 0x4d}); put(0x66, {0, 0, 0, 0, 0, 0, 0xed, 0x45}); put(0x100, {0, 0xfb, 0, 0x18, 0xfb});
	start(); t->INT_n = 0; bool in = false, om = 1; long nmi = 0, fault = 0, next = 200;
	for (long i = 0; i < 4000000; i++) {
		if (i == next) { t->NMI_n = 0; next += 60 + rand() % 120; } else if (i == next - 40) t->NMI_n = 1;
		clk();
		if (!t->M1_n && om) { if (t->A == 0x66) { in = true; nmi++; } else if (t->A == 0x6c) in = false; else if (t->A == 0x38 && in) { fault++; in = false; } } om = t->M1_n;
	}
	printf("%ld NMIs, INT taken inside the NMI handler %ld times\n", nmi, fault); return fault != 0;
}