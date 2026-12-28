// Runs the whole board with a ROM image.
// usage: tb <image> <outdir> <frames> [frq=N] [mod=N] [in1=HEX] [turn=1] [pix=F,F,..] [in=frame:port:mask:len;...] [every=N] [all=1] [nv=file] [nvout=file] [phase=N] [writes=1] [pre=1] [pauses=SEED] [flips=SEED]
#include "Vequites_board.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <map>
#include <set>
#include <string>
#include <vector>
static Vequites_board *t;
static uint64_t ticks = 0;
static inline void clk() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); ticks++; }
int main(int argc, char **argv) {
	std::map<std::string, std::string> o;
	for (int i = 4; i < argc; i++) { std::string s = argv[i]; auto p = s.find('='); o[s.substr(0, p)] = s.substr(p + 1); }
	auto num = [&](const char *k, int d, int b = 10) { return o.count(k) ? (int)strtol(o[k].c_str(), 0, b) : d; };
	std::vector<uint8_t> rom(0x40000); FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) return 1; fclose(f);
	std::string out = argv[2]; int frames = atoi(argv[3]);
	std::set<int> want; { std::string s = o["pix"]; for (char *p = strtok(&s[0], ","); p; p = strtok(0, ",")) want.insert(atoi(p)); }
	struct In { int f, port, mask, len; }; std::vector<In> in;
	{ std::string s = o["in"]; for (char *p = strtok(&s[0], ";"); p; p = strtok(0, ";")) { In i; if (sscanf(p, "%d:IN%d:%x:%d", &i.f, &i.port, &i.mask, &i.len) == 4) in.push_back(i); } }
	int every = num("every", 0), base1 = num("in1", 0, 16);
	t = new Vequites_board;
	t->reset = 1; t->pause = 0; t->gekisou = num("mod", 0) == 2; t->frq = num("frq", 25); t->turn = num("turn", 0);
	t->in0 = 0; t->in1 = base1; t->h_adj = 0; t->v_adj = 0; t->nv_we = 0; t->nv_a = 0;
	for (int i = 0; i < 0x40000; i++) { t->rom_wr = 1; t->rom_a = i; t->rom_d = rom[i]; clk(); }
	t->rom_wr = 0; for (int i = 0; i < 64; i++) clk();
	// battery RAM: loaded in reset, read back at the end, as the HPS does it
	if (o.count("nv")) { FILE *n = fopen(o["nv"].c_str(), "rb"); int c; for (int i = 0; n && (c = fgetc(n)) >= 0 && i < 4096; i++) { t->nv_a = i; t->nv_d = c; t->nv_we = 1; clk(); } t->nv_we = 0; if (n) fclose(n); clk(); }
	if (o.count("phase")) for (long i = atol(o["phase"].c_str()); i > 0; i--) clk();     // let go of reset elsewhere in the picture
	t->reset = 0; ticks = 0;
	FILE *regs = fopen((out + "/regs.txt").c_str(), "w"), *snd = fopen((out + "/snd.txt").c_str(), "w"), *wav = fopen((out + "/snd.raw").c_str(), "wb");
	FILE *wr = o.count("writes") ? fopen((out + "/wr.txt").c_str(), "w") : 0;       // every write but work RAM and watchdog; work RAM at the end
	std::vector<uint8_t> ram(4096);
	FILE *all = o.count("all") ? fopen((out + "/pics.rgb").c_str(), "wb") : 0;     // every picture
	std::vector<uint8_t> pic(256 * 208 * 3);
	int frame = 0, x = 0, y = -1, vb = 1, hb = 1; bool undoc = false; uint64_t lasths = 0; int hs = 0, vs = 0, lines = 0; uint64_t lastvs = 0;
	// pre=1: colour, blanks and syncs as they are before the clock edge that sees ce_pix, as MiSTer's video part takes them
	// pauses=SEED: pause at random moments; pictures shown while the game stands still are not counted
	const bool pre = num("pre", 0); const int H = 3072, STOP = 8 * H; srand(num("pauses", 1)); uint64_t vbt = 0, next = o.count("pauses") ? 100 * 811008ull : ~0ull; bool stop = false; int npause = 0, nstop = 0;
	uint64_t nturn = o.count("flips") ? 100 * 811008ull : ~0ull; if (nturn != ~0ull) srand(num("flips", 1));     // flips=SEED: Flip Screen on and off at random moments
	while (frame < frames) {
		if (ticks >= nturn) { t->turn = !t->turn; nturn = ticks + 5000000 + rand() % 100000000; }
		struct { int ce, hb, vb, hs, vs, rgb; } v = { t->ce_pix, t->hblank, t->vblank, t->hsync, t->vsync, t->rgb };
		if (ticks >= next && (ticks - vbt < STOP - 100 || ticks - vbt > STOP + 100)) { t->pause = !t->pause; npause += t->pause; next = ticks + (t->pause ? 1000 + rand() % 4000000 : 500000 + rand() % 60000000); }
		clk();
		if (ticks - vbt == STOP) stop = t->pause;
		if (!pre) v = { t->ce_pix, t->hblank, t->vblank, t->hsync, t->vsync, t->rgb };
		if (t->dbg_wr && t->dbg_a >= 0x180000 && t->dbg_a != 0x780000) fprintf(regs, "%d %06X %04X\n", frame, t->dbg_a, t->dbg_d);
		if (t->dbg_wr && wr) {
			int a = t->dbg_a, b = t->dbg_be, d = t->dbg_d & ((b & 2 ? 0xff00 : 0) | (b & 1 ? 0xff : 0));
			if ((a & 0xfff000) == 0x40000) { if (b & 2) ram[a & 0xffe] = d >> 8; if (b & 1) ram[(a & 0xffe) | 1] = d; }
			else if (a >= 0x80000 && (a & 0xfc0000) != 0x780000) fprintf(wr, "%d %06X %d %04X\n", frame, a & ~1, b, d);
		}
		if (t->dbg_swr) {
			int a = t->dbg_sa;
			if (t->dbg_sio) fprintf(snd, "%.7f io %04X %02X\n", ticks / 48e6, a & 255, t->dbg_sd);
			else if ((a & 0xff00) == 0xc000) fprintf(snd, "%.7f w %04X %02X\n", ticks / 48e6, a, t->dbg_sd);
		}
		if (t->dbg_undoc && !undoc) { undoc = true; printf("undocumented 8085 instruction near %04X\n", t->dbg_sa); }
		if (ticks % 1000 == 0) { int16_t s = t->audio; fwrite(&s, 2, 1, wav); }
		if (v.ce) {
			if (v.hs && !hs) { if (frame == 3 && lines == 10) printf("line %.3f us\n", (ticks - lasths) / 48.0); lasths = ticks; lines++; }
			if (v.vs && !vs) { if (frame == 3) printf("picture %.4f ms, %d lines\n", (ticks - lastvs) / 48e3, lines); lastvs = ticks; lines = 0; }
			hs = v.hs; vs = v.vs;
			if (!v.hb && !v.vb) { if (hb) { x = 0; y = vb ? 0 : y + 1; vb = 0; }
				if (x < 256 && y < 208) { uint8_t *p = &pic[(y * 256 + x) * 3]; int c = v.rgb; p[0] = (c >> 8) * 17; p[1] = (c >> 4 & 15) * 17; p[2] = (c & 15) * 17; } x++; }
			hb = v.hb;
			if (v.vb && !vb) {
				vb = 1; vbt = ticks; if (stop) { nstop++; hb = v.hb; continue; } frame++;
				if (all) fwrite(pic.data(), 1, pic.size(), all);
				if (want.count(frame) || (every && frame % every == 0)) {
					char n[64]; snprintf(n, 64, "/f%05d.ppm", frame); FILE *p = fopen((out + n).c_str(), "wb"); fprintf(p, "P6 256 208 255\n"); fwrite(pic.data(), 1, pic.size(), p); fclose(p); }
				int i0 = 0, i1 = base1;
				for (auto &i : in) if (frame >= i.f && frame < i.f + i.len) (i.port ? i1 : i0) |= i.port ? i.mask >> 8 : i.mask;
				t->in0 = i0; t->in1 = i1;
			}
		}
	}
	if (o.count("nvout")) { FILE *n = fopen(o["nvout"].c_str(), "wb"); t->pause = 1; for (int i = 0; i < 4096; i++) { t->nv_a = i; for (int k = 0; k < 4; k++) clk(); fputc(t->nv_q, n); } fclose(n); }
	if (wr) { fclose(wr); FILE *n = fopen((out + "/ram.bin").c_str(), "wb"); fwrite(ram.data(), 1, 4096, n); fclose(n); }
	fclose(regs); fclose(snd); fclose(wav);
	if (npause) printf("%d pauses, %d pictures standing still\n", npause, nstop);
	printf("done %d pictures, sound CPU at %04X, main at %06X\n", frame, t->dbg_sa, t->dbg_a);
}
