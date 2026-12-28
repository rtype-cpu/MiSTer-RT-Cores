// MAME's picture (544 x 466, 32 bit, every dot twice both ways) to the 256 x 212 dots of the display, 24 bit.  shrink [x y of the first dot]
#include <stdio.h>
#include <stdlib.h>
static unsigned char in[466][544][4], out[212 * 256 * 3];
int main(int c, char **v)
{
	int x0 = c > 2 ? atoi(v[1]) : 16, y0 = c > 2 ? atoi(v[2]) : 22;
	while (fread(in, 1, sizeof in, stdin) == sizeof in) {
		unsigned char *o = out;
		for (int y = 0; y < 212; y++) for (int x = 0; x < 256; x++) { unsigned char *p = in[y0 + 2 * y][x0 + 2 * x]; *o++ = p[2]; *o++ = p[1]; *o++ = p[0]; }
		fwrite(out, 1, sizeof out, stdout);
	}
	return 0;
}
