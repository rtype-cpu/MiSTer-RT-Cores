#include "Vcontrols.h"
#include <cstdio>
// expected bits: 0-7 P1, 8-15 P2, 16-23 START, 24-25 coins, 26 pause; 1 = differs from nothing pressed
static int n = 0;
static void step(Vcontrols &t) { t.vblank = n++ % 10 == 0; t.clk = 0; t.eval(); t.clk = 1; t.eval(); }      // a picture is 10 clocks here
int main()
{
	Vcontrols t; int bad = 0;
	auto get = [&](int a, int b, int table) {
		t.joy_0 = 0; t.joy_1 = 0; for (int i = 0; i < 40; i++) step(t);
		t.joy_0 = a; t.joy_1 = b; t.table_cab = table; step(t); step(t);
		return (unsigned)t.in_p1 | t.in_p2 << 8 | t.in_start << 16 | t.coin << 24 | t.pause << 26;
	};
	const unsigned pad[11] = {8, 4, 2, 1, 16, 32, 1u << 20, 1u << 21, 1u << 24, 1u << 26, 1u << 25};
	unsigned idle = get(0, 0, 0);
	if (idle != 0x00cfffffu) { printf("nothing pressed: %08X\n", idle); bad++; }
	for (int table = 0; table < 2; table++) for (int i = 0; i < 11; i++) {
		unsigned one = pad[i], two = i < 6 ? (pad[i] << 8 | (table ? 0 : pad[i])) : i == 8 ? 1u << 25 : pad[i];
		unsigned a = get(1 << i, 0, table) ^ idle, b = get(0, 1 << i, table) ^ idle;
		if (a != one) { printf("pad 1 bit %d: %08X, expected %08X\n", i, a, one); bad++; }
		if (b != two) { printf("pad 2 bit %d: %08X, expected %08X\n", i, b, two); bad++; }
	}
	// a coin button that is held gives one coin of 2 to 3 pictures, and the next press another one
	for (int b : {8, 10}) for (int start = 0; start < 10; start++) {
		get(0, 0, 0); for (int i = 0; i < start; i++) step(t);
		int on = 0, edges = 0, old = 0;
		for (int i = 0; i < 1000; i++) {
			t.joy_0 = i < 400 || (i >= 500 && i < 505) ? 1 << b : 0; step(t);
			int c = t.coin >> (b == 10) & 1; on += c; edges += c && !old; old = c;
		}
		if (edges != 2 || on < 40 || on > 60) { printf("button %d: %d coins, %d clocks\n", b, edges, on); bad++; }
	}
	printf("%d of 65 checks wrong\n", bad);
	return bad != 0;
}
