// The sound board alone, with a small program in place of its ROM that writes the sound chips once.
// For noise and tones with very short periods: level, and what comes back into hearing at 48 kHz.
//
//   ts <seconds> <out.s16>  chip:register=value ... [raw]     (numbers in hex, registers in the order given)
//
// Prints the level of the output (rms), the strongest frequency below 20 kHz and its level.
#include "Vsound_board.h"
#include "verilated.h"
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <vector>

int main(int argc, char **argv)
{
	if (argc < 4) { fprintf(stderr, "ts seconds out.s16 chip:reg=value ... [raw]\n"); return 2; }
	std::vector<unsigned char> rom(0x4000, 0);
	size_t n = 0; bool raw = false;
	auto put = [&](int a, int d) { for (int b : {0x3e, d, 0x32, a & 255, a >> 8}) rom[n++] = b; };   // LD A,d  LD (a),A
	rom[n++] = 0xf3;                                                                                  // DI
	// port pins as outputs, full volume, no capacitors
	auto wr = [&](int c, int r, int d) { put(0x4400 + c * 2, r); put(0x4401 + c * 2, d); };
	for (int i = 3; i < argc; i++) {
		unsigned c, r, d;
		if (!strcmp(argv[i], "raw")) raw = true;
		else if (sscanf(argv[i], "%x:%x=%x", &c, &r, &d) == 3) wr(c, r, d);
	}
	rom[n++] = 0x18; rom[n++] = 0xfe;                                                                 // JR to itself

	auto *t = new Vsound_board;
	long clk = 0; int div = 0;
	auto tick = [&]() {
		t->cen_p = (div & 15) == 0; t->cen_n = (div & 15) == 8; t->cen_1m5 = (div & 31) == 0; div++;
		t->rom_data = rom[t->rom_addr & 0x3fff];
		t->clk = 0; t->eval(); t->clk = 1; t->eval(); clk++;
	};
	t->raw = raw; t->mute = 0; t->stop = 0; t->cmd_wr = 0; t->cmd = 0; t->reset = 1;
	for (int i = 0; i < 1000; i++) tick();
	t->reset = 0; clk = 0;
	long N = atof(argv[1]) * 48000;
	std::vector<double> s;
	FILE *f = fopen(argv[2], "wb");
	for (long i = 0; i < N; i++) {
		for (int k = 0; k < 1000; k++) tick();
		short v = (short)t->audio; fwrite(&v, 2, 1, f); s.push_back(v);
	}
	fclose(f);
	// the last half second, after the level has settled
	long M = 24000; if ((long)s.size() < M) return 1;
	std::vector<double> x(s.end() - M, s.end());
	double m = 0, e = 0, pk = 0; for (double v : x) m += v; m /= M;
	for (double &v : x) { v -= m; e += v * v; pk = fmax(pk, fabs(v)); }
	double best = 0, bf = 0;
	for (int q = 25; q < 10000; q += 1) {                                                             // 2 Hz steps
		double w = 2 * M_PI * q * 2 / 48000, c = 2 * cos(w), a = 0, b = 0;
		for (long i = 0; i < M; i++) { double z = x[i] * (0.5 - 0.5 * cos(2 * M_PI * i / M)) + c * a - b; b = a; a = z; }
		double p = sqrt(fmax(0, a * a + b * b - c * a * b)) * 4 / M;
		if (p > best) { best = p; bf = q * 2; }
	}
	printf("rms %8.1f  peak %7.0f  strongest %6.0f Hz, amplitude %8.1f\n", sqrt(e / M), pk, bf, best);
	return 0;
}
