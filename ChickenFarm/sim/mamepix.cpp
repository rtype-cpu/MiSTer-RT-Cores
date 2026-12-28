// mamepix <prefix> : reads MAME's 32 bit pictures of 512 x 236 from stdin
#include "pix.h"
int main(int c, char **v) { Pix p(v[1]); std::vector<uint32_t> b(512 * 236); std::vector<uint16_t> o(512 * 236);
	while (fread(b.data(), 4, b.size(), stdin) == b.size()) { for (size_t i = 0; i < b.size(); i++) o[i] = (b[i] >> 9 & 0x7c00) | (b[i] >> 6 & 0x3e0) | (b[i] >> 3 & 0x1f); p.put(o); } }
