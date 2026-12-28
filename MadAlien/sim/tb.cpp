// Runs the board with a ROM image and writes pictures (PPM), sound (s16le mono at about 48000 Hz) and a log.
//
//   tb rom.bin frames out_prefix [key=value ...]
//     p1 p2 coin dsw flip hadj vadj pause    inputs, active high, bits as in MAME's ports; coin is the coin or service switch
//     mix=1               mix the sound as MAME does, not as the schematic shows
//     phase fr0           main CPU clocks between the end of the blanking and the start, number of the first frame
//     freeze=1            stop the board while a picture is taken
//     first every near    pictures of 'near' frames in a row, every 'every' frames
//     script=FILE         lines "frame key value", late=N: so many frames later
//     trace=FILE          every bus cycle of the main CPU, 4 bytes: address, data, 1 for a write
//     vbl=FILE            values of 9001 bit 7 (one byte each) for its reads
//     l1=FILE l2=FILE     values of the two sound latches (one byte each) for the reads of the sound and the main CPU
//     nmi=FILE            bus cycles, counted from the reset vector, at which a coin comes
//     i1=FILE i2=FILE     values of 9000 and 9002 (one byte each) for their reads: the inputs come from this list
#include "Vmadalien_board.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <fstream>
#include <map>
#include <sstream>
#include <string>
#include <vector>

#ifdef SIM_FAST
const double MHZ = 21.19;
#else
const double MHZ = 42.38;
#endif

int main(int argc, char **argv)
{
	if (argc < 4) { fprintf(stderr, "usage: tb rom frames prefix [key=value]\n"); return 2; }
	std::map<std::string, long> opt = {{"first", 0}, {"every", 1}, {"near", 1}};
	std::multimap<long, std::pair<std::string, long>> script;
	std::vector<unsigned char> vbl, l1, l2, i1, i2; size_t p1 = 0, p2 = 0, n1 = 0, n2 = 0; std::vector<long> nmi; size_t vp = 0, np = 0; bool replay = false;
	FILE *tr = nullptr;
	for (int i = 4; i < argc; i++) {
		std::string a = argv[i]; size_t e = a.find('='); std::string k = a.substr(0, e), v = a.substr(e + 1);
		if (k == "script") {
			std::ifstream f(v); std::string l, n, x; long fr;
			while (std::getline(f, l)) { std::istringstream s(l); if (s >> fr >> n >> x) script.insert({fr, {n, strtol(x.c_str(), 0, 0)}}); }
		}
		else if (k == "trace") tr = fopen(v.c_str(), "wb");
		else if (k == "vbl") { std::ifstream f(v, std::ios::binary); vbl.assign(std::istreambuf_iterator<char>(f), {}); replay = true; }
		else if (k == "l1" || k == "l2") { std::ifstream f(v, std::ios::binary); (k == "l1" ? l1 : l2).assign(std::istreambuf_iterator<char>(f), {}); }
		else if (k == "i1" || k == "i2") { std::ifstream f(v, std::ios::binary); (k == "i1" ? i1 : i2).assign(std::istreambuf_iterator<char>(f), {}); }
		else if (k == "nmi") { std::ifstream f(v); long x; while (f >> x) nmi.push_back(x); }
		else opt[k] = strtol(v.c_str(), 0, 0);
	}
	std::vector<unsigned char> rom(0x8820);
	FILE *f = fopen(argv[1], "rb");
	if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) { fprintf(stderr, "bad ROM image\n"); return 2; }
	fclose(f);
	long frames = atol(argv[2]); std::string prefix = argv[3];

	auto *t = new Vmadalien_board;
	auto apply = [&]() {
		t->p1 = ~opt["p1"]; t->p2 = ~opt["p2"] & 0x1f; if (nmi.empty()) t->coin = opt["coin"]; t->dsw = opt["dsw"] & 0x7f;
		t->osd_flip = opt["flip"]; t->mame_mix = opt["mix"]; t->pause = opt["pause"];
		t->h_adj = opt["hadj"] & 15; t->v_adj = opt["vadj"] & 15;
	};
	auto tick = [&]() { t->clk = 0; t->eval(); t->clk = 1; t->eval(); };
	auto start = script.equal_range(0);
	for (auto i = start.first; i != start.second; ++i) opt[i->second.first] = i->second.second;
	apply(); t->reset = 1;
	for (size_t i = 0; i < rom.size(); i++) { t->rom_wr = 1; t->rom_addr = i; t->rom_data = rom[i]; tick(); }
	t->rom_wr = 0;
	while (!t->vblank) tick();
	while (t->vblank) tick();
	for (long i = opt["phase"] * (long)(MHZ * 1e6 / 1324375 + 0.5); i > 0; i--) tick();
	t->reset = 0;

	FILE *au = fopen((prefix + ".s16").c_str(), "wb"), *wl = fopen((prefix + ".wr").c_str(), "w");
	std::vector<unsigned char> img; long fr = opt["fr0"], clk = 0, cyc = -1, w = 0, width = 0, lines = 0;
	unsigned prev = 0; bool last_we = false;
	long asum = 0, hs0 = 0, vs0 = 0, hp = 0, vp0 = 0; bool frozen = false, pvb = false, phb = true, phs = false, pvs = false;
	while (fr < frames) {
		bool ce = t->ce_pix;
		if (replay) { t->rep_en = vp < vbl.size(); t->rep_vbl = t->rep_en && vbl[vp] >> 7; }
		if (p2 < l2.size()) { t->latch2_en = 1; t->latch2_in = l2[p2]; } else t->latch2_en = 0;
		if (p1 < l1.size()) { t->latch_en = 1; t->latch_in = l1[p1]; } else t->latch_en = 0;
		if (n1 < i1.size()) t->p1 = i1[n1];
		if (n2 < i2.size()) t->p2 = i2[n2] & 0x1f;
		if (t->dbg_ce) {
			if (cyc >= 0 || t->dbg_ab == 0xfffc) cyc++;
			if (cyc >= 0 && tr) { unsigned d = t->dbg_ab | (t->dbg_we ? t->dbg_do << 16 | 1u << 24 : 0); if (cyc && !last_we) prev |= t->dbg_di << 16; if (cyc) fwrite(&prev, 4, 1, tr); prev = d; last_we = t->dbg_we; }
			if (!t->dbg_we && t->dbg_ab == 0x9001) vp++;
			if (!nmi.empty()) {
				t->coin = np < nmi.size() && cyc >= nmi[np];
				if (np < nmi.size() && cyc > nmi[np] + (i2.empty() ? 60000 : 1000) && (n2 >= i2.size() || i2[n2] >> 7 || (np + 1 < nmi.size() && cyc > nmi[np + 1] - 3000))) { np++; t->coin = 0; }
			}
			if (!t->dbg_we && t->dbg_ab == 0x9000) n1++;
			if (!t->dbg_we && t->dbg_ab == 0x9002) n2++;
			if (!t->dbg_we && t->dbg_ab == 0x8006) p2++;
			if (t->dbg_we && (t->dbg_ab >> 12) == 8) fprintf(wl, "%ld m %04x %02x\n", fr, (unsigned)t->dbg_ab, (unsigned)t->dbg_do);
		}
		if (t->snd_ce && !t->snd_we && (t->snd_ab & 0xe003) == 0x8000) p1++;
		if (t->snd_ce && t->snd_we && (t->snd_ab & 0xe000) == 0x8000) fprintf(wl, "%ld s %d %02x %.6f\n", fr, t->snd_ab & 3, (unsigned)t->snd_do, clk / MHZ / 1e6);
		tick(); clk++;
		asum += (short)t->audio;                       // the mean of the sample, or ultrasonic tones fold back
		if (const long n = (long)(MHZ * 1e6 / 48000.0 + 0.5); clk % n == 0) { short s = (short)(asum / n); fwrite(&s, 2, 1, au); asum = 0; }
		if (!ce) continue;
		if (t->hsync && !phs) { hp = clk - hs0; hs0 = clk; }
		if (t->vsync && !pvs) { vp0 = clk - vs0; vs0 = clk; }
		if (!t->hblank && !t->vblank) { img.push_back(t->rgb >> 16); img.push_back(t->rgb >> 8); img.push_back(t->rgb); w++; }
		if (t->hblank && !phb && !t->vblank) { width = w; w = 0; lines++; }
		if (t->vblank && !pvb) {
			bool pic = fr >= opt["first"] && (fr - opt["first"]) % opt["every"] < opt["near"];
			// freeze: stop the board for one frame and take that picture, so that it shows one moment, as in MAME
			if (pic && opt["freeze"] && !frozen) { frozen = true; t->pause = 1; img.clear(); lines = w = 0; }
			else {
				if (pic && width * lines * 3 == (long)img.size()) {
					char name[600]; snprintf(name, sizeof name, "%s_%05ld.ppm", prefix.c_str(), fr);
					FILE *o = fopen(name, "wb"); fprintf(o, "P6 %ld %ld 255\n", width, lines); fwrite(img.data(), 1, img.size(), o); fclose(o);
				}
				frozen = false; img.clear(); lines = w = 0; fr++;
				auto r = script.equal_range(fr - opt["late"]);
				for (auto i = r.first; i != r.second; ++i) opt[i->second.first] = i->second.second;
				apply();
			}
		}
		phs = t->hsync; pvs = t->vsync; pvb = t->vblank; phb = t->hblank;
	}
	fclose(au); fclose(wl); if (tr) { fwrite(&prev, 4, 1, tr); fclose(tr); }
	printf("hsync %.3f kHz, vsync %.3f Hz, %ld lines, width %ld, %ld cycles\n", MHZ * 1000 / hp, MHZ * 1e6 / vp0, vp0 / hp, width, cyc);
}
