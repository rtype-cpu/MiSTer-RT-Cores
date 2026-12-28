// 256 x 208 pictures of 32 bit pixels in, 4 bits per pixel (red 4, green 2, blue 1) out
#include <stdio.h>
#include <stdint.h>
static uint32_t in[256 * 208]; static uint8_t out[128 * 208];
int main(void)
{
	while (fread(in, 4, 256 * 208, stdin) == 256 * 208) {
		for (int i = 0; i < 128 * 208; i++) {
			int c = 0;
			for (int k = 0; k < 2; k++) { uint32_t p = in[2 * i + k]; c = c << 4 | (p >> 21 & 4) | (p >> 14 & 2) | (p >> 7 & 1); }
			out[i] = c;
		}
		fwrite(out, 1, sizeof out, stdout);
	}
	return 0;
}
