// Pictures as 15 bit dots: a hash for every frame, and every new picture packed with zlib
#pragma once
#include <cstdio>
#include <cstdint>
#include <vector>
#include <string>
#include <zlib.h>
struct Pix {
	FILE *ix, *pz; uint64_t last = 0; long pos = 0, start = 0; std::vector<unsigned char> z;
	Pix(const std::string &p) { ix = fopen((p + ".idx").c_str(), "w"); pz = fopen((p + ".pic").c_str(), "wb"); z.resize(compressBound(512 * 236 * 2)); }
	void put(const std::vector<uint16_t> &v) {
		uint64_t h = 1469598103934665603ull; for (auto x : v) h = (h ^ x) * 1099511628211ull;
		if (h != last || !pos) { uLongf n = z.size(); compress2(z.data(), &n, (const Bytef *)v.data(), v.size() * 2, 1); start = pos; fwrite(z.data(), 1, n, pz); pos += n; last = h; }
		fprintf(ix, "%016lx %ld\n", h, start);
	}
	~Pix() { fclose(ix); fclose(pz); }
};
