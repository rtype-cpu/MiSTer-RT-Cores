// Runs the board with a ROM image and writes pictures (PPM), sound (s16le mono at 44146 Hz) and a log.
//
//   tb rom.bin frames out_prefix [key=value ...]
//     p1 p2 coin dsw1 dsw2 flip cpu6 short hadj vadj pause    inputs
//     phase fr0           main CPU clocks between the end of the blanking and the start, number of the first frame
//     pauses=N            N pauses at random moments of a run, each up to a second long; they don't count as frames
//     freeze=1            stop the board while a picture is taken
//     first every near    pictures of 'near' frames in a row, every 'every' frames
//     script=FILE         lines "frame key value", late=N: so many frames later (2 is what MAME does)
//     trace=FILE          every bus cycle of the main CPU, 4 bytes: address, data, 1 for a write
//     vbl=FILE            values of the blanking bit (one byte each) for the reads of 9600
//     nmi=FILE            bus cycles, counted from the reset vector, at which a coin comes, and its line
#include "Vprogolf_board.h"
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
	std::map<std::string, long> opt = {{"dsw1", 0x10}, {"first", 0}, {"every", 1}, {"near", 1}};
	std::multimap<long, std::pair<std::string, long>> script;
	std::vector<unsigned char> vbl; std::vector<long> nmi, ncoin; size_t vp = 0, np = 0; bool replay = false;
	FILE *tr = nullptr;
	for (int i = 4; i < argc; i++) {
		std::string a = argv[i]; size_t e = a.find('='); std::string k = a.substr(0, e), v = a.substr(e + 1);
		if (k == "script") {
			std::ifstream f(v); std::string l, n, x; long fr;
			while (std::getline(f, l)) { std::istringstream s(l); if (s >> fr >> n >> x) script.insert({fr, {n, strtol(x.c_str(), 0, 0)}}); }
		}
		else if (k == "trace") tr = fopen(v.c_str(), "wb");
		else if (k == "vbl") { std::ifstream f(v, std::ios::binary); vbl.assign(std::istreambuf_iterator<char>(f), {}); replay = true; }
		else if (k == "nmi") { std::ifstream f(v); long x, y; while (f >> x >> y) { nmi.push_back(x); ncoin.push_back(y); } }
		else opt[k] = strtol(v.c_str(), 0, 0);
	}
	std::vector<unsigned char> rom(0x9060);
	FILE *f = fopen(argv[1], "rb");
	if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) { fprintf(stderr, "bad ROM image\n"); return 2; }
	fclose(f);
	long frames = atol(argv[2]); std::string prefix = argv[3];

	auto *t = new Vprogolf_board;
	auto apply = [&]() {
		t->p1 = opt["p1"]; t->p2 = opt["p2"]; if (nmi.empty()) t->coin = opt["coin"]; t->dsw1 = opt["dsw1"]; t->dsw2 = opt["dsw2"];
		t->osd_flip = opt["flip"]; t->cpu6 = opt["cpu6"]; t->short_frame = opt["short"]; t->narrow = opt["narrow"]; if (!opt["pauses"]) t->pause = opt["pause"];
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
	long pwait = 1000000;
	long hs0 = 0, vs0 = 0, hp = 0, vp0 = 0; bool frozen = false, pvb = false, phb = true, phs = false, pvs = false;
	while (fr < frames) {
		bool ce = t->ce_pix;
		if (opt["pauses"] && --pwait <= 0) {
			t->pause = !t->pause;
			pwait = rand() % (long)(t->pause ? MHZ * 1e6 : 2 * frames / opt["pauses"] * MHZ * 1e6 / 57);
		}
		if (replay) { t->rep_en = vp < vbl.size(); t->rep_vbl = t->rep_en && vbl[vp] >> 7; }
		if (t->dbg_ce) {
			if (cyc >= 0 || t->dbg_ab == 0xfffc) cyc++;
			if (cyc >= 0 && tr) { unsigned d = t->dbg_ab | (t->dbg_we ? t->dbg_do << 16 | 1u << 24 : 0); if (cyc && !last_we) prev |= t->dbg_di << 16; if (cyc) fwrite(&prev, 4, 1, tr); prev = d; last_we = t->dbg_we; }
			if (!t->dbg_we && t->dbg_ab == 0x9600) vp++;
			if (t->dbg_we && (t->dbg_ab >> 12) == 9 && t->dbg_ab != 0x9e00) fprintf(wl, "%ld m %04x %02x\n", fr, (unsigned)t->dbg_ab, (unsigned)t->dbg_do);
			if (!nmi.empty()) {
				t->coin = np < nmi.size() && cyc >= nmi[np] ? ncoin[np] : 0;
				if (np < nmi.size() && cyc > nmi[np] + 13000) { np++; t->coin = 0; }
			}
		}
		if (t->snd_ce && t->snd_we && t->snd_ab >= 0x4000) fprintf(wl, "%ld s %04x %02x %.6f\n", fr, (unsigned)t->snd_ab >> 12, (unsigned)t->snd_do, clk / MHZ / 1e6);
		tick(); clk++;
		if (clk % (long)(MHZ * 1e6 / 44145.833) == 0) { short s = (short)t->audio; fwrite(&s, 2, 1, au); }
		if (!ce) continue;
		if (t->hsync && !phs) { hp = clk - hs0; hs0 = clk; }
		if (t->vsync && !pvs) { vp0 = clk - vs0; vs0 = clk; }
		if (!t->hblank && !t->vblank) { img.push_back(t->rgb >> 16); img.push_back(t->rgb >> 8); img.push_back(t->rgb); w++; }
		if (t->hblank && !phb && !t->vblank) { width = w; w = 0; lines++; }
		if (t->vblank && !pvb) {
			bool pic = fr >= opt["first"] && (fr - opt["first"]) % opt["every"] < opt["near"];
			// freeze: stop the board for one frame and take that picture, so that it shows one moment, as in MAME
			if (opt["pauses"] && t->dbg_stop) { img.clear(); lines = w = 0; }
			else if (pic && opt["freeze"] && !frozen) { frozen = true; t->pause = 1; img.clear(); lines = w = 0; }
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
