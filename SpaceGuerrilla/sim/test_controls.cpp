// Every single button of both controllers, in both cabinets, against the list of the board's inputs.
#include "Vcontrols.h"
#include <cstdio>
int main()
{
	// buttons: 0 right, 1 left, 2 down, 3 up, 4 fire, 5 start 1, 6 start 2, 7 coin, 8 pause
	auto *t = new Vcontrols; int n = 0, bad = 0;
	for (int up = 0; up < 2; up++) for (int pl = 0; pl < 2; pl++) for (int b = 0; b < 9; b++) {
		t->upright = up; t->joy_0 = pl ? 0 : 1 << b; t->joy_1 = pl ? 1 << b : 0; t->eval();
		int e9801 = 0, e9802 = 0, e9805 = 0, e9806 = 0, ep = 0; bool one = up || !pl, two = up || pl;
		if (b == 0) { e9805 = one ? 2 : 0; e9806 = two ? 2 : 0; }
		if (b == 1) { e9805 = one ? 1 : 0; e9806 = two ? 1 : 0; }
		if (b == 4) { e9801 = one ? 4 : 0; e9802 = two ? 4 : 0; }
		if (b == 5) e9802 = 8;
		if (b == 6) e9802 = 16;
		if (b == 7) e9801 = 1;
		if (b == 8) ep = 1;
		bool ok = t->in9801 == e9801 && t->in9802 == e9802 && t->in9805 == e9805 && t->in9806 == e9806 && t->pause == ep;
		n++; if (!ok) { bad++; printf("wrong: upright %d controller %d button %d\n", up, pl + 1, b); }
	}
	printf("controls: %d of %d cases right\n", n - bad, n); return bad != 0;
}
