// model rom.bin x.ram x.mod [board] : pictures from the memories saved for every frame
#include "model.h"
#include <cstdio>
#include <vector>
int main(int argc, char **argv)
{
	std::vector<uint8_t> rom(0x8220), m(0x1820); FILE *f = fopen(argv[1], "rb"); if (fread(rom.data(), 1, rom.size(), f) != rom.size()) return 1; fclose(f);
	Model M(rom.data()); FILE *i = fopen(argv[2], "rb"), *o = fopen(argv[3], "wb"); bool board = argc > 4;
	while (fread(m.data(), 1, m.size(), i) == m.size()) {
		bool flip = m[0x1813] & 1; const uint8_t *c = &m[0], *a = &m[0x800], *s = &m[0x1800]; Obj ob[8]; Bul bu[16];
		for (int k = 0; k < 8; k++) { int n = Model::slot(k, flip); ob[k] = {c[2 * n], c[2 * n + 1], a[2 * n], a[2 * n + 1]};
			for (int j = 0; j < 2; j++) { int q = 2 * n + j; bu[2 * k + j] = {c[32 + q], a[32 + q], s[q & 15]}; } }
		for (int y = 16; y < 240; y++) {
			uint8_t t[256], ol[256], bl[256], out[256];
			for (int q = 0; q < 32; q++) { int p = Model::tile_addr(q, y, flip); M.tile(c[p], a[p], q, y, flip, t + 8 * q); }
			M.objects(ob, bu, y, flip, board, ol, bl, !board);
			for (int x = 0; x < 256; x++) out[x] = Model::mix(t[x], ol[x], bl[x]);
			fwrite(out, 1, 256, o);
		}
	}
}
