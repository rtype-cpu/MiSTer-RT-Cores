// MAME's picture (544 x 466, 32 bit, every dot twice both ways) to the 256 x 212 dots of the display, 9 bit colours
#include <stdio.h>
static unsigned char in[466][544][4], out[212 * 256 * 2];
int main(void)
{
	while (fread(in, 1, sizeof in, stdin) == sizeof in) {
		unsigned char *o = out;
		for (int y = 0; y < 212; y++) for (int x = 0; x < 256; x++) {
			unsigned char *p = in[18 + 2 * y][12 + 2 * x];
			unsigned c = (p[2] >> 5) << 6 | (p[1] >> 5) << 3 | p[0] >> 5;
			*o++ = c; *o++ = c >> 8;
		}
		fwrite(out, 1, sizeof out, stdout);
	}
	return 0;
}
