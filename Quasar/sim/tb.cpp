// Runs the core against a recording of a patched MAME (made by mame_log.py).
//   tb <rom> <trace> <frames> [flip] [max frames]
// The recording holds every bus access of the processor with its time, the
// inputs the program saw, and for every screen the memories, the picture and
// the collision bits. The interrupt comes at MAME's moment and every screen is
// drawn with the processor stopped, as MAME does; everything else is the core.
#include "Vquasar_board.h"
#include "Vquasar_board___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <vector>
typedef unsigned char u8; typedef unsigned u32; typedef unsigned short u16;
static Vquasar_board *t; static Vquasar_board___024root *r;
#define S(n) r->quasar_board__DOT__##n
static u8 rom[0x8800];
static FILE *ft, *ff;
struct ev { u8 type, data; u16 addr; u32 cyc; };
static ev cur; static bool have; static long evn; static int flip;
static int iop = 0;
static bool getev() { u8 b[8]; have = fread(b, 1, 8, ft) == 8; if (have) { cur = { b[0], b[1], (u16)(b[2] | b[3] << 8), u32(b[4] | b[5] << 8 | b[6] << 16) | u32(b[7]) << 24 }; evn++; } return have; }
static void inputs() { if (have && cur.type == 5) switch (S(io_page)) { case 0: t->in0 = cur.data; break; case 1: t->in1 = cur.data; break; case 2: t->dsw0 = cur.data; break; case 3: t->dsw1 = cur.data; } }
static u32 pic[240][240]; static u32 pens[0x608];
static void half() { t->clk = !t->clk; t->eval(); }   // one clock: rtl1 works on both edges
static void palette() {
	auto P = [](int i) { return u32((i & 1 ? 0xff0000 : 0) | (i & 2 ? 0xff00 : 0) | (i & 4 ? 0xff : 0)); };
	for (int i = 0; i < 0x200; i++) pens[i] = P(rom[0x7800 + i]);
	float level = 0;
	for (int j = 0; j < 4; j++) { for (int i = 0; i < 256; i++) {
			int a = (i >> 5 & 1) << 2 | (i >> 6 & 1) << 1 | i >> 7, b = (i >> 2 & 1) << 2 | (i >> 3 & 1) << 1 | (i >> 4 & 1), c = (i & 1) << 1 | (i >> 1 & 1);
			auto p3 = [](int x) { return x << 5 | x << 2 | x >> 1; };
			pens[0x208 + j * 256 + i] = u32(u8(p3(a) * level)) << 16 | u32(u8(p3(b) * level)) << 8 | u8(c * 0x55 * level); }
		level += 0.2f; }
}
static void draw() {
	t->sim_raster = 1; memset(pic, 0xAA, sizeof pic);
	int n = 0, y = -1; bool hbo = 1;
	do {
		bool ce = t->ce_pix; half();
		if (ce) { if (!t->hblank && !t->vblank) { if (hbo) { y++; n = 0; } if (y >= 0 && y < 240 && n < 240) pic[y][n++] = t->rgb; } hbo = t->hblank | t->vblank; }
	} while (!(S(v) == 256 && S(hc) == 40));
	S(v) = 311; while (!(S(v) == 311 && S(hc) == 1219)) half();
	half(); t->sim_raster = 0;
}
int main(int c, char **v) {
	flip = c > 4 ? atoi(v[4]) : 0; int maxf = c > 5 ? atoi(v[5]) : 1 << 30; int rules = getenv("BOARDRULES") ? 0 : 1;
	FILE *f = fopen(v[1], "rb"); if (!f || fread(rom, 1, sizeof rom, f) != sizeof rom) return 1; fclose(f);
	ft = fopen(v[2], "rb"); ff = fopen(v[3], "rb"); if (!ft || !ff) return 1;
	setvbuf(stdout, 0, _IOLBF, 0);
	t = new Vquasar_board; r = t->rootp; palette();
	t->mame_rules = rules; t->osd_flip = flip; t->reset = 1; t->sim_cpu = 0; t->sim_raster = 1; t->in0 = 0xff; t->in1 = 0xff; t->dsw0 = 0x94; t->dsw1 = 0xc4; t->snd_sw = 0xb;
	for (int i = 0; i < (int)sizeof rom; i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; half(); }
	t->rom_wr = 0; half(); t->reset = 0; for (int i = 0; i < 4; i++) half();
	while (!(S(v) == 311 && S(hc) == 1219)) half();
	half(); t->sim_raster = 0; S(irq) = 0; S(coll) = 0; S(cpu__DOT__state) = 0; S(cpu__DOT__t) = 0;
	long cyc = 0, bad = 0, timebad = 0, frames = 0, pixbad = 0, framebad = 0, membad = 0, collbad = 0, regbad = 0, off = 0; bool offset = false;
	std::vector<u8> before(4 + 768 + 256 + 3072), after(1 + 768 + 232 * 240 * 2);
	auto sense = [&] { while (have && cur.type == 10) { S(sim_sense) = cur.data >> 7; getev(); inputs(); } };
	getev(); inputs();
	const u8 *cpuI = nullptr; (void)cpuI;
	while (have && frames < maxf && bad < 5) {
		if (S(cpu__DOT__state) == 0 && S(cpu__DOT__t) == 0 || S(cpu__DOT__state) == 8 && S(cpu__DOT__t) == 0 || S(cpu__DOT__state) == 9) {
			sense();
			while (have && cur.type == 12) { S(ram__DOT__mem)[cur.addr & 1023] = cur.data; getev(); inputs(); }
			while (have && cur.type == 11) {
				if (fread(before.data(), 1, before.size(), ff) != before.size()) break;
				const u8 *b = before.data(); int mb = 0; static int shown;
				if (S(effect) != b[0]) mb++; if (S(coll) != b[1]) mb++; if (S(page) != b[2]) mb++; if (S(io_page) != (b[3] & 3)) mb++;
				if (mb && shown++ < 5) printf("screen %ld: effect %02x/%02x collision %x/%x page %d/%d io %d/%d\n", frames, S(effect), b[0], S(coll), b[1], S(page), b[2], S(io_page), b[3]);
				b += 4;
				for (int i = 0; i < 0xC0; i++) { if (S(pvi__BRA__0__KET____DOT__chip__DOT__mem)[i] != b[i]) mb++; if (S(pvi__BRA__1__KET____DOT__chip__DOT__mem)[i] != b[256 + i]) mb++; if (S(pvi__BRA__2__KET____DOT__chip__DOT__mem)[i] != b[512 + i]) mb++; }
				b += 768; if (frames > 3) for (int i = 0; i < 256; i++) if (S(shells__DOT__mem)[i] != (b[i] ^ 255)) mb++;
				b += 256; for (int i = 0; i < 1024; i++) { if (S(characters__DOT__mem)[i] != b[i]) mb++; if (S(colours__DOT__mem)[i] != b[1024 + i]) mb++; if (S(effects__DOT__mem)[i] != b[2048 + i]) mb++;
					if (!(b[1024 + i] & 7)) S(sim_rules__DOT__old_chr)[i] = b[i]; }
				if (mb) { if (membad++ < 5) printf("screen %ld: %d memory differences\n", frames, mb); }
				if (getenv("DIAGRAM_PICTURE")) t->mame_rules = 0;      // the picture of the core as built against an unchanged MAME
				draw(); t->mame_rules = rules;
				if (fread(after.data(), 1, after.size(), ff) != after.size()) break;
				if (S(coll) != after[0]) { if (collbad++ < 8) printf("screen %ld: collision %02x, MAME %02x\n", frames, S(coll), after[0]); S(coll) = after[0]; }
				const u8 *q = after.data() + 1; static int ss;
				u8 m[6] = { S(pvi__BRA__0__KET____DOT__chip__DOT__stat_bg), S(pvi__BRA__0__KET____DOT__chip__DOT__stat_obj), S(pvi__BRA__1__KET____DOT__chip__DOT__stat_bg), S(pvi__BRA__1__KET____DOT__chip__DOT__stat_obj), S(pvi__BRA__2__KET____DOT__chip__DOT__stat_bg), S(pvi__BRA__2__KET____DOT__chip__DOT__stat_obj) };
				for (int i = 0; i < 3; i++) if (m[2 * i] != q[256 * i + 0xCA] || m[2 * i + 1] != q[256 * i + 0xCB]) { regbad++; if (ss++ < 5) printf("screen %ld: chip %d status %02x %02x, MAME %02x %02x\n", frames, i, m[2 * i], m[2 * i + 1], q[256 * i + 0xCA], q[256 * i + 0xCB]); }
				for (int i = 0; i < 3; i++) if ((q[256 * i + 0xC6] & 8) || (q[256 * i + 0xC8] | q[256 * i + 0xC9]) ) { static int bb; if (bb++ < 3) printf("screen %ld: chip %d background %02x digits %02x %02x\n", frames, i, q[256 * i + 0xC6], q[256 * i + 0xC8], q[256 * i + 0xC9]); }
				q += 768; long pb = 0;
				for (int y = 0; y < 240; y++) for (int x = 0; x < 232; x++) {
					int pen = q[(y * 232 + x) * 2] | q[(y * 232 + x) * 2 + 1] << 8; u32 want = pens[pen], got = flip ? pic[239 - y][231 - x] : pic[y][x];
					if (want != got) { if (pb == 0 && framebad < 8) printf("screen %ld: x %d y %d is %06x, MAME %06x (pen %03x)\n", frames, x, y + 16, got, want, pen); pb++; }
				}
				if (pb) { framebad++; pixbad += pb; if (framebad < 8) printf("   %ld dots differ\n", pb); }
				if (getenv("SHOT") && frames % atoi(getenv("SHOT")) == 0) {
					char nm[200]; snprintf(nm, 200, "%s_%05ld.ppm", getenv("SHOTNAME"), frames);
					FILE *o = fopen(nm, "wb"); fprintf(o, "P6 232 240\n255\n");
					for (int y = 0; y < 240; y++) for (int x = 0; x < 232; x++) { u32 z = pic[y][x]; u8 e[3] = { u8(z >> 16), u8(z >> 8), u8(z) }; fwrite(e, 1, 3, o); }
					fclose(o);
				}
				S(irq) = 1; frames++; getev(); inputs();
			}
			if (S(irq) && !S(cpu__DOT__ii) && S(cpu__DOT__state) != 8) S(cpu__DOT__state) = 8;
		}
		t->sim_cpu = 1; bool fin = false, sensenow = false;
		do {
			t->eval();
			bool ce = S(ce_cpu), rd = S(cpu_rd), wr = S(cpu_wr); int st = S(cpu__DOT__state);
			int adr = S(cpu__DOT__addr), di = S(cpu_di), doo = S(cpu_do); bool mem = S(cpu_mem), ext = S(cpu_ext), dc = S(cpu_dc);
			int type = -1; if (rd || wr) switch (st) { case 0: type = 0; break; case 3: case 4: type = 1; break; case 8: type = 9; break;
				case 5: type = mem ? (wr ? 2 : 1) : ext ? (wr ? 8 : 5) : (wr ? (dc ? 7 : 6) : (dc ? 4 : 3)); }
			if (type >= 0) {
				sense();
				if (type == 4) S(coll) = 0;
				int d = wr ? doo : type == 9 ? 0xA : di; bool io = type >= 3 && type <= 8;
				bool ok = have && cur.type == type && (type == 9 || cur.data == d) && (io ? ((type == 5 || type == 8) ? (cur.addr & 255) == (adr & 255) : true) : type == 9 || cur.addr == adr);
				if (!ok) { bad++; printf("event %ld (screen %ld, cycle %ld): core type %d addr %04x data %02x, MAME type %d addr %04x data %02x cycle %u\n", evn, frames, cyc, type, adr, d, cur.type, cur.addr, cur.data, cur.cyc); }
				else if (type == 0) { long dt = (long)cur.cyc - (cyc - 2); if (!offset) { off = dt; offset = true; } else if (dt != off) { if (timebad++ < 10) printf("event %ld %04x: %ld cycles later than expected after the last instruction\n", evn, adr, dt - off); cyc += dt - off; } }
				int wasio = type == 8 && (adr & 8) ? (adr & 3) : -1;
				if (wasio >= 0) S(io_page) = wasio;      // so that inputs() sees it at once
				getev(); inputs();
				sensenow = have && cur.type == 10;
			}
			half();
			if (ce) { cyc++; fin = true; }
		} while (!fin);
		t->sim_cpu = 0; half(); half();
		if (sensenow) sense();
	}
	printf("flip %d rules %s: %ld events, %ld wrong; %ld times off; screens %ld: memory %ld, status %ld, collision %ld, picture %ld (%ld dots)\n",
		flip, rules ? "MAME" : "board", evn, bad, timebad, frames, membad, regbad, collbad, framebad, pixbad);
	return bad || framebad || membad;
}
