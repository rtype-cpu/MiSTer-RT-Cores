// Runs the board. tb <rom image> <out folder> <frames> [key=value ...]
// keys: swat=frame swto=view (change of the shown station), flip=1, saveat=frame (state.bin), load=state file, view, shots=every n frames (0 none), from=frame, log=1, dsw=hex, wav=1, nv=file, script=file
// script lines: <seconds> <btn hex 32> <stick hex 32> [switches hex]   (sticks as position codes)
#include "Vboard.h"
#include "verilated.h"
#ifdef CHK
#include "Vboard___024root.h"
#define F68(x) t->rootp->board__DOT__cpu__DOT__excUnit__DOT__dataIo__DOT__##x
#endif
#include "verilated_save.h"
#ifdef AV
#include "Vav.h"
#endif
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <map>
#include <string>
#include <vector>
#include <sys/stat.h>
using namespace std;
typedef unsigned char u8;
int main(int argc, char **argv) {
	map<string,string> o; for (int i = 4; i < argc; i++) { string s = argv[i]; size_t e = s.find('='); o[s.substr(0,e)] = s.substr(e+1); }
	auto num = [&](const char *k, long d, int b = 10) { return o.count(k) ? strtol(o[k].c_str(), 0, b) : d; };
	string out = argv[2]; mkdir(out.c_str(), 0777); int frames = atoi(argv[3]);
	vector<u8> rom(0x79C00); FILE *f = fopen(argv[1], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) { puts("rom?"); return 1; } fclose(f);
	struct Ev { double fr; unsigned b, s; int d; }; vector<Ev> ev;
	if (o.count("script")) { f = fopen(o["script"].c_str(), "r"); if (!f) { puts("script?"); return 1; } char l[200]; Ev e; while (fgets(l, 200, f)) { e.d = -1; if (sscanf(l, "%lf %x %x %x", &e.fr, &e.b, &e.s, &e.d) >= 3) ev.push_back(e); } fclose(f); }
	auto *t = new Vboard;
	auto clk = [&] { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	t->reset = 1; t->pause = 0; t->view = num("view", 0); t->flip = num("flip", 0); t->dsw = num("dsw", 0x80, 16); t->stick = 0x77777777; t->btn = 0;
	for (unsigned i = 0; i < rom.size(); i++) { t->ld_wr = 1; t->ld_a = i; t->ld_d = rom[i]; clk(); } t->ld_wr = 0;
	if (o.count("nv")) { f = fopen(o["nv"].c_str(), "rb"); if (f) { u8 b[1024]; if (fread(b, 1, 1024, f) == 1024) for (int i = 0; i < 1024; i++) { t->nv_we = 1; t->nv_a = i; t->nv_d = b[i]; clk(); } fclose(f); } t->nv_we = 0; }
	for (int i = 0; i < 100; i++) clk(); t->reset = 0;
	FILE *lg = num("log", 0) ? fopen((out + "/log.txt").c_str(), "w") : 0, *wv = num("wav", 0) ? fopen((out + "/audio.raw").c_str(), "wb") : 0;
	long trn = num("trace", 0); FILE *tr = trn ? fopen((out + "/trace.txt").c_str(), "w") : 0;
	int lat = num("lat", 6), rc = -1, vc = -1, x = 0, y = 0, fr = 0; bool vbo = 0, hbo = 1; size_t ei = 0; unsigned long n = 0;
	int shots = num("shots", 60), from = num("from", 0); vector<u8> img(388*232*3);
	if (o.count("load")) { VerilatedRestore r; r.open(o["load"].c_str()); r >> *t; uint32_t q[5]; uint64_t m; for (auto &e : q) r >> e; r >> m; fr = q[0]; x = q[1]; y = q[2]; vbo = q[3]; hbo = q[4]; n = m; r.close();  t->view = num("view", 0); t->flip = num("flip", 0); t->dsw = num("dsw", 0x80, 16); }
	int swf = num("swat", -1), swv = num("swto", 0);
	if (num("sync", 0)) {   // every H and V position: widths, periods, and distance between sync and picture
		int bad = 0; t->pause = 1;
		for (int k = 0; k < 256; k++) {
			t->h_adj = k & 15; t->v_adj = k >> 4; long px = 0, hw = 0, hp = 0, vw = 0, vp = 0, over = 0; bool ho = 1, vo = 1; int vn = 0; long hfirst = -1, vfirst = -1, act = 0, hmin = 1e9, hmax = 0, wmin = 1e9, wmax = 0, lastact = -1, fpv = 1e9, bpv = 1e9, fph = 1e9, bph = 1e9, hend = -1, vend = -1;
			for (int i = 0; i < 520 * 512 * 6; i++) clk();
			while (vn < 3) {
				clk(); if (!t->ce_pix) continue; px++; bool a = !t->hblank && !t->vblank;
				if (vn == 0) { if (t->vsync && !vo) { vn = 1; vfirst = px; hfirst = -1; } ho = t->hsync; vo = t->vsync; continue; }
				if (t->hsync && !ho) { if (hfirst >= 0) { hp = px - hfirst; hmin = min(hmin, hp); hmax = max(hmax, hp); } hfirst = px; if (lastact >= 0) fph = min(fph, px - lastact); }
				if (!t->hsync && ho && hfirst >= 0) { hw = px - hfirst; wmin = min(wmin, hw); wmax = max(wmax, hw); hend = px; }
				if (!t->vsync && vo) { vw = px - vfirst; vend = px; }
				if (t->vsync && !vo) { vp = px - vfirst; vn = 3; if (lastact >= 0) fpv = px - lastact; }
				if (a) { act++; if (t->hsync || t->vsync) over++; if (hend >= 0) bph = min(bph, px - hend); if (vend >= 0 && bpv == (long)1e9) bpv = px - vend; lastact = px; }
				ho = t->hsync; vo = t->vsync;
			}
			bool ok = !over && hmin == 512 && hmax == 512 && wmin == 38 && wmax == 38 && vw == 1536 && vp == 133120 && act == 90016 && fph > 4 && bph > 4 && fpv > 256 && bpv > 1024; bad += !ok;
			if (!ok || k % 17 == 0) printf("h %d v %d: line %ld-%ld width %ld-%ld, frame %ld, v sync %ld, picture %ld, overlap %ld, clear h %ld/%ld v %ld/%ld %s\n", (k & 15) - (k & 8) * 2, (k >> 4) - (k >> 7) * 16, hmin, hmax, wmin, wmax, vp, vw, act, over, fph, bph, fpv, bpv, ok ? "ok" : "BAD");
		}
		printf("%d of 256 positions bad\n", bad); return bad != 0;
	}
	if (num("jump", 0)) {   // jump=n: H and V position set to random values at n random moments; every sync pulse must be whole
		srand(num("jseed", 1)); t->pause = 1; long J = num("jump", 0), j = 0, w = 0, px = 0, hs = -1, vs = -1, nh = 0, nv = 0, bh = 0, bv = 0, over = 0, odd = 0, oddv = 0, lh = -1, lv = -1, act = 0, bp = 0, np = 0; bool ho = 1, vo = 1, vbl = 1; int skip = 2;
		while (j < J || w > -2000000) {
			if (--w <= 0 && j < J) { t->h_adj = rand() & 15; t->v_adj = rand() & 15; j++; w = rand() % 1200000; }   // up to 1.5 pictures apart
			clk(); if (!t->ce_pix) continue; px++;
			if (t->hsync && !ho) { hs = px; nh++; if (lh >= 0 && px - lh != 512) { odd++; if (px - lh < 497 || px - lh > 527) { bh++; printf("line of %ld\n", px - lh); } } lh = px; }
			if (!t->hsync && ho && hs >= 0 && px - hs != 38) { if (bh++ < 10) printf("change %ld: line sync of %ld dots\n", j, px - hs); }
			if (t->vsync && !vo) { vs = px; nv++; if (lv >= 0 && px - lv != 133120) { oddv++; if (labs(px - lv - 133120) > 15 * 512 + 15) { bv++; printf("frame of %ld\n", px - lv); } } lv = px; if (!t->hsync || ho) { bv++; puts("frame sync not at a line sync"); } }
			if (!t->vsync && vo && vs >= 0 && px - vs != 1536) { if (bv++ < 10) printf("change %ld: frame sync of %ld dots\n", j, px - vs); }
			if (!t->hblank && !t->vblank) { act++; over += t->hsync || t->vsync; }
			if (t->vblank && !vbl) { if (skip) skip--; else { np++; bp += act != 90016; } act = 0; } vbl = t->vblank;
			ho = t->hsync; vo = t->vsync;
		}
		printf("%ld changes: %ld line syncs, %ld bad; %ld frame syncs, %ld bad; %ld lines and %ld frames of another length; %ld dots of sync in the picture; %ld pictures, %ld not 388 x 232\n", j, nh, bh, nv, bv, odd, oddv, over, np, bp); return bh || bv || over || bp;
	}
	int pre = num("pre", 0); vector<u8> imb(388*232*3); int xb = 0, yb = 0, mxb = 0; bool vb2 = 1, hb2 = 1, ceo = 0; long pf = 0, pbad = 0; string pbuf;   // pre=1: signals as they are just before ce_pix goes high
#ifdef AV
	auto *av = new Vav; vector<u8> ima(388*232*3); int ax = 0, ay = 0, aw = 0, ahl = 0; bool ahs = 0, avs = 0; long af = 0, abad = 0;
#endif
	int pz = num("pauses", 0), pn = 0; long pw = 1000; if (pz) srand(pz);
	double endt = num("secs", 0);
	uint64_t rq = num("rlat", 0); long reqs = 0, late = 0, words = 0, wrong = 0; int most = 0, rdy = num("brk", 0) ? 6 : 2;
#ifdef CHK
	uint8_t cc = F68(chkc); bool act = false, got = false, isrom = false; uint16_t val = 0; uint32_t adr = 0;
#endif
	long savef = num("saveat", -1);
	while (fr < frames && (!endt || n < endt * 48e6)) {
		if (fr == swf) t->view = swv;
		if (fr == savef && rc < 0 && vc < 0) { savef = -1; VerilatedSave w; w.open((out + "/state.bin").c_str()); w << *t; uint32_t q[5] = {(uint32_t)fr, (uint32_t)x, (uint32_t)y, vbo, hbo}; uint64_t m = n; for (auto &e : q) w << e; w << m; w.close(); }
		while (ei < ev.size() && n / 48e6 >= ev[ei].fr) { t->btn = ev[ei].b; t->stick = ev[ei].s; if (ev[ei].d >= 0) t->dsw = ev[ei].d; ei++; }
		// program memory: usable two clocks after rom_ok
		if (t->rom_req) { rc = lat; if (rq) { rq ^= rq << 13; rq ^= rq >> 7; rq ^= rq << 17; if (rq >> 40 & 1) rc += rq >> 20 & 15; if ((rq >> 30) % 64 == 0) rc += (rq >> 44) % 400; } t->rom_ok = 0; reqs++; late += rc > lat; most = max(most, rc - lat); }
		if (rc >= 0) { if (rc == rdy) t->rom_ok = 1; if (rc == 0) { unsigned a = t->rom_addr * 2; t->rom_q = rom[a] << 8 | rom[a+1]; } rc--; }
		t->vec_ok = 0;
		if (t->vec_req && vc < 0) vc = 10;
		if (vc >= 0 && vc-- == 0) { unsigned a = 0x20000 + t->vec_addr * 4; t->vec_q = rom[a] | rom[a+1] << 8 | rom[a+2] << 16 | (unsigned)rom[a+3] << 24; t->vec_ok = 1; }
		if (pz && --pw <= 0) { t->pause = !t->pause; pn += t->pause; pw = 1000 + rand() % (t->pause ? 24000000 : 96000000); }   // pauses up to 0.5 s, play up to 2 s
		int R0 = t->r, G0 = t->g, B0 = t->b; bool H0 = t->hblank, V0 = t->vblank;
#ifdef AV
		// the framework's arcade_video on the same clock: columns, lines and pixels of what goes to the monitor
		av->clk = 0; av->rgb = R0 << 16 | G0 << 8 | B0; av->ce_pix = t->ce_pix; av->hblank = H0; av->vblank = V0; av->hsync = t->hsync; av->vsync = t->vsync; av->eval(); av->clk = 1; av->eval();
		if (av->ce) {
			if (av->de) { if (ax < 388 && ay < 232) { u8 *p = &ima[(ay*388+ax)*3]; p[0] = av->r; p[1] = av->g; p[2] = av->b; } ax++; }
			else if (ax) { if (ax != 388) abad++; ax = 0; ay++; }
			if (av->hs != ahs) { ahs = av->hs; if (ahs) { aw = 0; ahl++; } else if (aw != 38) abad++; } aw++;
			if (av->vs != avs) { avs = av->vs; if (avs) { ahl = 0; if (af++ > 1 && (ay != 232 || ima != img)) { static int shot = 0; if (!shot++) for (int q = 0; q < 2; q++) { FILE *p = fopen((out + (q ? "/board.ppm" : "/monitor.ppm")).c_str(), "wb"); fprintf(p, "P6\n388 232\n255\n"); fwrite(q ? img.data() : ima.data(), 1, img.size(), p); fclose(p); }
				if (abad++ < 5) printf("monitor frame %d: %d lines, %s\n", fr, ay, ima == img ? "same" : "different"); } ay = 0; } else if (ahl != 3 && af > 2) { abad++; printf("frame sync of %d lines\n", ahl); } }
		}
#endif
		clk(); if (t->dbg_run) n++;
		if (pre) { if (t->ce_pix && !ceo) {
			if (!H0 && !V0) { if (xb < 388 && yb < 232) { u8 *p = &imb[(yb*388+xb)*3]; p[0] = R0; p[1] = G0; p[2] = B0; } xb++; mxb = max(mxb, xb); }
			if (H0 && !hb2) { if (!V0 && xb != 388) pbad++; xb = 0; if (!V0) yb++; }
			hb2 = H0; if (V0 && !vb2) { pf++; if (yb != 232 || mxb != 388 || imb != img) { if (pbad++ < 5) printf("frame %d: %d x %d, %s\n", fr, mxb, yb, imb == img ? "same" : "different"); } yb = xb = mxb = 0; } vb2 = V0;
		} ceo = t->ce_pix; }
#ifdef CHK
		if (F68(chkc) != cc) { cc = F68(chkc); val = F68(chkv); adr = t->dbg_ea & 0xfffffe; isrom = adr < 0x20000 && t->dbg_rw; got = true; }
		{ bool now = F68(chka); if (act && !now && got) { got = false; if (isrom) { words++; if (val != (rom[adr] << 8 | rom[adr+1])) { if (wrong++ < 10) printf("wrong word at %06x: %04x, ROM %04x, %.6f s\n", adr, val, rom[adr] << 8 | rom[adr+1], n / 48e6); } } } act = now; }
#endif
		if (tr && t->dbg_as && trn-- > 0) fprintf(tr, "%06x %c %04x\n", t->dbg_ea, t->dbg_rw ? 'r' : 'w', t->dbg_q);
		if (lg && num("rng", 0) && t->dbg_as && !t->dbg_rw) { unsigned a = t->dbg_ea & 0xffffff; if (a == 0xff8652 || a == 0xfffff2 || a == 0xfffff4 || a == 0xff8626 || (a >= 0xff801a && a < 0xff802a)) fprintf(lg, "%.6f R %04x %04x\n", n / 48e6, a & 0xffff, t->dbg_q); }
		if (lg && num("rng", 0) && t->dbg_as && t->dbg_rw) { unsigned a = t->dbg_ea & 0xfffffe; static int old[8] = {-1,-1,-1,-1,-1,-1,-1,-1}; if (a >= 0x800008 && a < 0x800018 && old[(a >> 1) - 4 & 7] != (t->dbg_q & 0xff)) { old[(a >> 1) - 4 & 7] = t->dbg_q & 0xff; fprintf(lg, "%.6f I %02x %02x\n", n / 48e6, a & 0xff, t->dbg_q & 0xff); } }
		if (lg) {
			if (t->dbg_wr) fprintf(lg, "%.6f %d %02x %04x\n", n / 48e6, t->dbg_a >> 1 & 3, t->dbg_a & 0xf0, t->dbg_d);
			if (t->dbg_snd) fprintf(lg, "%.6f S%d %02x\n", n / 48e6, t->dbg_a >> 1 & 7, t->dbg_d & 0xff);
		}
		if (wv && n % 1000 == 0) { short s = t->audio; fwrite(&s, 2, 1, wv); }
		if (t->ce_pix) {
			if (!t->vblank && !t->hblank) { if (x < 388 && y < 232) { u8 *p = &img[(y*388+x)*3]; p[0] = t->r; p[1] = t->g; p[2] = t->b; } x++; }
			if (t->hblank && !hbo) { x = 0; if (!t->vblank) y++; }
			if (t->vblank && !vbo) {
				if (shots && fr >= from && fr % shots == 0) { char b[300]; sprintf(b, "%s/f%05d.ppm", out.c_str(), fr); FILE *p = fopen(b, "wb"); fprintf(p, "P6\n388 232\n255\n"); fwrite(img.data(), 1, img.size(), p); fclose(p); }
				fr++; y = 0; x = 0;
			}
			hbo = t->hblank; vbo = t->vblank;
		}
	}
	if (words) printf("68000 took %ld words from the ROM, %ld wrong; %ld accesses, %ld started late, by up to %d clocks\n", words, wrong, reqs, late, most);
#ifdef AV
	printf("%ld pictures behind arcade_video, %ld bad\n", af - 2, abad);
#endif
	if (pre) printf("%ld pictures read just before ce_pix, %ld bad\n", pf, pbad);
	if (pz) printf("%d pauses\n", pn);
	if (lg) fclose(lg); if (wv) fclose(wv);
	u8 nb[1024]; t->reset = 0; t->pause = 1; for (int i = 0; i < 1024; i++) { t->nv_a = i; clk(); clk(); nb[i] = t->nv_q; } f = fopen((out + "/nv.bin").c_str(), "wb"); fwrite(nb, 1, 1024, f); fclose(f);
	printf("%d frames, %.3f s of game\n", fr, n / 48e6); return 0;
}
