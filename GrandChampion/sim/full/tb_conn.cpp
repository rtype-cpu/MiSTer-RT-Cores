// The framework's arcade_video alone, fed with the dots that "full pix state pictures file" wrote, 8 clocks a dot with
// ce_pix in the last one, as in the core: is what leaves the connector the same, dot for dot, syncs and blanking too?
//   conn.sh <file with dots>
#include "Varcade_video.h"
#include "verilated.h"
#include <cstdio>
#include <cstdint>
#include <cstdlib>
#include <vector>
int main(int argc, char **argv)
{
	int fails = 0; const size_t P = getenv("LOW") ? 390 * 260 : 384 * 264;
	for (int k = 1; k < argc; k++) {
		std::vector<uint32_t> in, out; FILE *f = fopen(argv[k], "rb"); if (!f) { perror(argv[k]); return 2; } uint32_t x; while (fread(&x, 4, 1, f) == 1) in.push_back(x); fclose(f);
		auto *t = new Varcade_video; t->fx = 0; t->forced_scandoubler = 0;
		for (size_t i = 0; i < in.size(); i++) for (int c = 0; c < 8; c++) {
			t->RGB_in = in[i] & 0xffffff; t->HBlank = in[i] >> 24 & 1; t->VBlank = in[i] >> 25 & 1; t->HSync = in[i] >> 26 & 1; t->VSync = in[i] >> 27 & 1; t->ce_pix = c == 7;
			t->clk_video = 0; t->eval(); bool ce = t->CE_PIXEL;
			if (ce) out.push_back(t->VGA_R << 16 | t->VGA_G << 8 | t->VGA_B | (t->VGA_DE ? 0 : 1u << 24) | t->VGA_HS << 26 | t->VGA_VS << 27);
			t->clk_video = 1; t->eval();
		}
		const size_t skip = P * 2; int delay = -1; long best = -1, dots = 0, rgb = 0, de = 0, hs = 0, vs = 0;   // the delay in dots is what fits best
		auto blank = [](uint32_t a) { return (a >> 24 & 3) != 0; };
		for (int d = 0; d < 12; d++) { long ok = 0; for (size_t i = skip; i + d < out.size() && i < in.size() && i < skip + P; i++) ok += (in[i] & 0xffffff) == (out[i + d] & 0xffffff) && blank(in[i]) == blank(out[i + d]); if (ok > best) { best = ok; delay = d; } }
		for (size_t i = skip; i < in.size() && i + delay < out.size(); i++) { uint32_t a = in[i], b = out[i + delay]; dots++; rgb += (a & 0xffffff) != (b & 0xffffff); de += blank(a) != blank(b); hs += (a ^ b) >> 26 & 1; vs += (a ^ b) >> 27 & 1; }
		bool ok = dots > (long)P && !rgb && !de && !hs && !vs; fails += !ok;
		printf("%s: %ld dots incl. blanking, %d dots later at the connector; other colour %ld, blanking %ld, hsync %ld, vsync %ld  %s\n", argv[k], dots, delay, rgb, de, hs, vs, ok ? "PASS" : "FAIL"); delete t;
	}
	return fails != 0;
}
