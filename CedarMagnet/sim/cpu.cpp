// The processor model for fast.sv
#include "Vcpu.h"
#include "verilated.h"
#include <vector>
static std::vector<Vcpu *> cpus;
extern "C" int cpu_new() { static VerilatedContext c; auto *m = new Vcpu(&c, ""); m->CLK = 0; m->RESET_n = 0; m->eval(); cpus.push_back(m); return cpus.size() - 1; }
extern "C" int cpu_step(int id, int in)
{
	auto *m = cpus[id];
	m->DI = in; m->BUSRQ_n = in >> 8 & 1; m->NMI_n = in >> 9 & 1; m->INT_n = in >> 10 & 1; m->WAIT_n = in >> 11 & 1;
	m->CEN_n = in >> 12 & 1; m->CEN_p = in >> 13 & 1; m->RESET_n = in >> 14 & 1;
	m->CLK = 1; m->eval(); m->CLK = 0; m->eval();
	return m->BUSAK_n << 29 | m->M1_n << 28 | m->MREQ_n << 27 | m->IORQ_n << 26 | m->RD_n << 25 | m->WR_n << 24 | m->A << 8 | m->DO;
}
