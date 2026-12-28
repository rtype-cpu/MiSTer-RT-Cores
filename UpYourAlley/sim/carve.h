// Narrow Picture, second step, as retime.sv must do it: picture of 320 x 240 in, 320 x 230 out. turned: the dots of a line are looked at from the other end
#include <cstring>
static void carve(const unsigned char *in, unsigned char *out, bool turned)
{
	static const int F[10] = {1, 13, 25, 87, 104, 121, 149, 181, 221, 233}; static const int order[5] = {2, 1, 3, 0, 4};
	static unsigned char gone[10][320];
	for (int n = 0; n < 10; n++) {
		static bool ok[5][321], flat[320]; static int run[5][321];
		for (int i = 0; i < 320; i++) { int x = turned ? 319 - i : i; bool e[6]; flat[i] = true;
			for (int k = 0; k < 6; k++) { e[k] = !((in[(F[n] - 1 + k) * 320 + x] ^ in[(F[n] + k) * 320 + x]) & 0xBF); flat[i] &= e[k]; }
			for (int k = 0; k < 5; k++) ok[k][i] = e[k] || e[k + 1]; }
		for (int k = 0; k < 5; k++) { run[k][320] = 0; for (int i = 319; i >= 0; i--) run[k][i] = ok[k][i] ? (run[k][i + 1] < 16 ? run[k][i + 1] + 1 : 16) : 0; }
		int s = 2;
		for (int i = 0; i < 320; i++) {
			if (flat[i] || !ok[s][i]) { int b = s; for (int k : order) if (run[k][i] > run[b][i]) b = k; if (run[b][i]) s = b; }
			gone[n][turned ? 319 - i : i] = F[n] + s;
		}
	}
	for (int x = 0; x < 320; x++) { int o = 0, n = 0; for (int y = 0; y < 240; y++) { if (n < 10 && y == gone[n][x]) { n++; continue; } out[o++ * 320 + x] = in[y * 320 + x]; } }
}
