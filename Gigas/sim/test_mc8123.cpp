// See test_mc8123.sh
#include "Vmc8123.h"
#include <cstdint>
#include <cstdio>
#include <cstdlib>
typedef uint8_t u8; typedef uint32_t offs_t;
template <typename T> static T BIT(T v, int n) { return (v >> n) & 1; }
template <typename... A> static u8 BITS(A... n) { return u8(((1 << n) | ...)); }
template <int N, typename T, typename... A> static T bitswap(T v, A... b) { T r = 0; ((r = T(r << 1 | ((v >> b) & 1))), ...); return r; }
static u8 m_key[0x2000];
#include "mame.inc"
int main()
{
	auto *t = new Vmc8123; long n = 0, bad = 0;
	auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	for (int k = 0; k < 256; k++) for (int v = 0; v < 256; v++) for (int op = 0; op < 2; op++) {
		t->key_data = k; t->rom_data = v; t->opcode = op; tick();
		n++; if (t->dout != decrypt_internal(v, k, op)) bad++;
	}
	for (int i = 0; i < 0x2000; i++) m_key[i] = i * 7 + (i >> 5) * 13 + (i >> 9);
	for (int a = 0; a < 0x10000; a++) for (int op = 0; op < 2; op++) {
		t->addr = a; t->opcode = op; t->eval(); t->key_data = m_key[t->key_addr]; t->rom_data = a * 5 + (a >> 8); tick();
		n++; if (t->dout != decrypt(a, u8(a * 5 + (a >> 8)), op)) bad++;
	}
	printf("mc8123: %ld of %ld right\n", n - bad, n); return bad != 0;
}
