// Every button of both sticks and every key alone, pressed and released, and all pairs: only the right bits of the ports may go low
#include "Vcontrols.h"
#include <cstdio>
#include <vector>
struct K { int joy, bit, key, p, sys, pause; };     // joy 1, 2 or 0 = key; expected bits
int main()
{
	std::vector<K> k;
	for (int j = 1; j < 3; j++) { for (int i = 0; i < 4; i++) k.push_back({j, 4 + i, 0, (j == 1 ? 0x80 : 8) >> i, 0, 0}); k.push_back({j, 8, 0, 0, 8, 0}); k.push_back({j, 9, 0, 0, 2, 0}); k.push_back({j, 10, 0, 0, 4, 0}); k.push_back({j, 11, 0, 0, 0, 1}); for (int i = 0; i < 4; i++) k.push_back({j, i, 0, 0, 0, 0}); }
	int c[12][3] = {{0x14,0x80,0},{0x11,0x40,0},{0x29,0x20,0},{0x12,0x10,0},{0x1c,8,0},{0x1b,4,0},{0x15,2,0},{0x1d,1,0},{0x16,0,8},{0x1e,0,4},{0x2e,0,2},{0x4d,0,0}};
	for (auto &x : c) k.push_back({0, 0, x[0], x[1], x[2], x[0] == 0x4d}); k.push_back({0, 0, 0x33, 0, 0, 0});
	auto *t = new Vcontrols; int n = 0, bad = 0; auto tick = [&] { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	auto set = [&](const K &x, bool on) { if (x.joy == 1) t->joy1 = on ? t->joy1 | 1u << x.bit : t->joy1 & ~(1u << x.bit); else if (x.joy == 2) t->joy2 = on ? t->joy2 | 1u << x.bit : t->joy2 & ~(1u << x.bit); else t->ps2_key = (~t->ps2_key & 0x400) | (on ? 0x200 : 0) | x.key; tick(); tick(); tick(); };
	auto check = [&](int p, int s, int z) { n++; if (t->in_p != (~p & 255) || t->in_sys != (~s & 255) || t->pause != z) { bad++; printf("wrong: %02X %02X %d, expected %02X %02X %d\n", t->in_p, t->in_sys, t->pause, ~p & 255, ~s & 255, z); } };
	tick(); tick(); tick(); check(0, 0, 0);
	for (auto &x : k) { set(x, 1); check(x.p, x.sys, x.pause); set(x, 0); check(0, 0, 0); }
	for (auto &x : k) for (auto &y : k) if (&x != &y) { set(x, 1); set(y, 1); check(x.p | y.p, x.sys | y.sys, x.pause | y.pause); set(x, 0); check(y.p, y.sys, y.pause); set(y, 0); check(0, 0, 0); }
	printf("controls: %d checks, %d wrong\n", n, bad); return bad != 0;
}
