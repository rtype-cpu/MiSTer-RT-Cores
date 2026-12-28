// Stress test of the real emu module (framework parts are stubs, stubs.sv).
//
//   stress warm  rom game dsw script frames save          run to picture <frames>, save the state
//   stress pos   rom game dsw script frames save seed n   n changes of H/V Position
//   stress pause rom game dsw script frames save seed n   n pauses
//   stress menu  rom game dsw script frames save seed n   n changes of Flip Screen, menu open/closed, H/V Position
//
// Two copies of the core run side by side. The second one (reference) gets the same
// controls, but no pause and no menu changes, and stands still while the first is paused.
// Every sync edge is measured in clocks against the blanking, which gives the line grid.
#include "Vemu.h"
#include "Vemu___024root.h"
#include "verilated.h"
#include "verilated_save.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <deque>
#include <fstream>
#include <map>
#include <random>
#include <set>
#include <sstream>
#include <string>
#include <vector>
#define B_(t, x) (t)->rootp->emu__DOT__board__DOT__##x
#define B(t, x) B_(t, x)
#define H(t, x) (t)->rootp->emu__DOT__hps_io__DOT__##x
#ifndef HOLD
#define HOLD hold
#endif
typedef long long ll;
const ll LINE = 1536, FRAME = 405504;

static void tick(Vemu *t) { t->CLK_50M = 0; t->eval(); t->CLK_50M = 1; t->eval(); }

struct Script {                                     // ports of the old scripts, turned back into a pad
	std::multimap<ll, std::pair<std::string, int>> m; int p1 = 255, p2 = 255;
	Script(const char *f) { std::ifstream i(f); std::string l; if (!i) { perror(f); exit(2); }
		while (std::getline(i, l)) { std::istringstream s(l); ll a; std::string n; int v; if (s >> a >> n >> v) m.insert({a, {n, v}}); } }
	unsigned at(ll fr) { auto q = m.equal_range(fr); for (auto i = q.first; i != q.second; ++i) { if (i->second.first == "p1") p1 = i->second.second; if (i->second.first == "p2") p2 = i->second.second; } return pad(); }
	unsigned pad() { int a = ~p1 & 255; unsigned j = 0; const int to[8] = {0, 4, 8, 9, 5, 7, 6, 1};
		for (int b = 0; b < 8; b++) if (a >> b & 1) j |= 1u << to[b];
		if (~p2 & 8) j |= 1u << 10; return j; }
};

struct Sync {                                       // everything about the picture's timing
	ll clk = 0, line0 = -1, frame0 = -1, hs_up = -1, vs_up = -1, hb_up = -1, vb_up = -1, hs_prev = -1, vs_prev = -1;
	bool hs = 0, vs = 0, hb = 0, vb = 0, begun = false, vbegun = false; int in_line = 0, in_frame = 0, hpos_pic = -1; ll hpos_old = -1, vpos_old = -1;
	ll lines = 0, frames = 0, nh = 0, nv = 0, h_width = 0, v_width = 0, h_space = 0, v_space = 0, h_space_bad = 0, v_space_bad = 0, line_not1 = 0, frame_not1 = 0,
	   line_len = 0, frame_len = 0, hb_len = 0, vb_len = 0, h_place = 0, v_place = 0, h_moves = 0, v_moves = 0, move_seen = 0, v_no_h = 0, v_unknown = 0, v_unknown_nr = 0;
	std::set<ll> widths, vwidths, hplaces, vplaces; ll hmin = 1 << 30, hmax = 0;
	void step(bool nhs, bool nvs, bool nhb, bool nvb) {
		clk++; bool hsup = nhs && !hs;
		if (!nhb && hb) {                           // a line begins
			if (line0 >= 0) { lines++; if (clk - line0 != LINE) line_len++; if (begun && in_line != 1) line_not1++; begun = true; }
			line0 = clk; in_line = 0;
			if (hb_up >= 0 && clk - hb_up != 512) hb_len++;
		}
		if (nhb && !hb) hb_up = clk;
		if (nvb && !vb) vb_up = clk;
		if (!nvb && vb) {                           // a picture begins
			if (frame0 >= 0) { frames++; if (clk - frame0 != FRAME) frame_len++; if (vbegun && in_frame != 1) frame_not1++; vbegun = true; }
			frame0 = clk; in_frame = 0;
			if (vb_up >= 0 && clk - vb_up != 40 * LINE) vb_len++;
		}
		if (hsup) {
			nh++; in_line++; ll pos = clk - line0;
			if (line0 >= 0) { hplaces.insert(pos); }
			if (hs_prev >= 0) {
				ll d = clk - hs_prev; if (d < hmin) hmin = d; if (d > hmax) hmax = d;
				if (d != LINE) { h_space++; bool step_ok = hpos_old >= 0 && d == LINE + pos - hpos_old && llabs(d - LINE) <= 120 && nvb && !nvs; if (!step_ok) h_space_bad++; }
			}
			if (hpos_old >= 0 && pos != hpos_old) h_moves++;
			hpos_old = pos; hs_prev = clk; hs_up = clk;
		}
		if (!nhs && hs && hs_up >= 0) { widths.insert(clk - hs_up); if (clk - hs_up != 120) h_width++; }
		if (nvs && !vs) {
			nv++; in_frame++; if (!hsup) v_no_h++;
			ll ln = frame0 >= 0 ? (clk - frame0) / LINE : -1;
			if (frame0 >= 0) vplaces.insert(ln);
			if (vs_prev >= 0 && clk - vs_prev != FRAME) { v_space++; ll want = FRAME + (clk - frame0) - vpos_old; if (vpos_old < 0) { v_unknown++; v_unknown_nr = nv; } else if (clk - vs_prev != want || llabs(clk - vs_prev - FRAME) > 15 * LINE + 120) v_space_bad++; }
			if (vpos_old >= 0 && clk - frame0 != vpos_old) v_moves++;
			vpos_old = frame0 >= 0 ? clk - frame0 : -1; vs_prev = clk; vs_up = clk;
		}
		if (!nvs && vs && vs_up >= 0) { vwidths.insert(clk - vs_up); if (clk - vs_up != 4 * LINE) v_width++; }
		hs = nhs; vs = nvs; hb = nhb; vb = nvb;
	}
	ll bad() { return h_width + v_width + h_space_bad + v_space_bad + line_not1 + frame_not1 + line_len + frame_len + hb_len + vb_len + v_no_h; }
	static std::string show(const std::set<ll> &s) { std::string r; int n = 0; for (ll v : s) { if (n++ == 12) { r += " ... (" + std::to_string(s.size()) + ")"; break; } r += (r.size() ? " " : "") + std::to_string(v); } return r; }
	void print() {
		printf("  hsync pulses %lld: wrong width %lld (widths seen, clocks: %s)\n", nh, h_width, show(widths).c_str());
		printf("  hsync spacing: %lld not 1536 clocks (shortest %lld, longest %lld), of these not a single clean step in the blanking %lld\n", h_space, hmin, hmax, h_space_bad);
		printf("  lines %lld: without exactly one hsync %lld, wrong length %lld, wrong blanking %lld\n", lines, line_not1, line_len, hb_len);
		printf("  vsync pulses %lld: wrong width %lld (widths seen: %s), not starting with an hsync %lld\n", nv, v_width, show(vwidths).c_str(), v_no_h);
		printf("  vsync spacing: %lld not 405504 clocks, of these not a clean step %lld, not judged because the test began in between %lld (pulse number %lld)\n", v_space, v_space_bad, v_unknown, v_unknown_nr);
		printf("  pictures %lld: without exactly one vsync %lld, wrong length %lld, wrong blanking %lld\n", frames, frame_not1, frame_len, vb_len);
		printf("  places used: hsync %zu, vsync %zu\n", hplaces.size(), vplaces.size());
	}
};

struct Tap {                                        // writes and sound bytes since the last tick
	int pp2 = 255; bool wr = false; int a = 0, d = 0; bool sn = false; int s = 0;
	void before(Vemu *t) { wr = B(t, mwr); a = B(t, ma); d = B(t, mdo); }
	void after(Vemu *t) { int p2 = B(t, p2); sn = false; if (p2 != pp2) for (int c = 0; c < 3; c++) if ((pp2 >> (6 - c) & 1) && !(p2 >> (6 - c) & 1)) { sn = true; s = c << 8 | B(t, p1); } pp2 = p2; }
};

int main(int argc, char **argv)
{
	if (argc < 8) { fprintf(stderr, "see the head of stress.cpp\n"); return 2; }
	std::string mode = argv[1]; int game = atoi(argv[3]), dsw = strtol(argv[4], 0, 0); Script script(argv[5]); ll warm = atoll(argv[6]); std::string save = argv[7];
	auto *t = new Vemu("a");
	if (mode == "warm") {
		std::vector<unsigned char> rom(0x8000); FILE *f = fopen(argv[2], "rb"); if (!f || fread(rom.data(), 1, rom.size(), f) != rom.size()) { perror(argv[2]); return 2; } fclose(f);
		for (int i = 0; i < 100; i++) tick(t);
		auto put = [&](int index, int a, int d) { H(t, s_dl) = 1; H(t, s_index) = index; H(t, s_addr) = a; H(t, s_data) = d; H(t, s_wr) = 1; tick(t); };
		put(1, 0, game); put(254, 0, dsw); for (int i = 0; i < 0x8000; i++) put(0, i, rom[i]);
		H(t, s_wr) = 0; tick(t);
		while (!B(t, vblank)) tick(t); while (B(t, vblank)) tick(t); while (!B(t, vblank)) tick(t);
		H(t, s_dl) = 0;
		for (ll c = 0; c < warm * FRAME; c++) { if (c % FRAME == 0) H(t, s_joy) = script.at(c / FRAME); tick(t); }
		VerilatedSave o; o.open(save.c_str()); o << *t; o.close();
		return 0;
	}
	unsigned seed = atoi(argv[8]); int todo = atoi(argv[9]); const int asked = todo;
	auto *q = new Vemu("b");
	for (auto *x : {t, q}) { VerilatedRestore i; i.open(save.c_str()); i >> *x; i.close(); }
	for (ll k = 0; k < warm; k++) script.at(k);
	std::mt19937 rng(seed); auto R = [&](ll a, ll b) { return a + (ll)(rng() % (unsigned long)(b - a + 1)); };

	Sync sy; Tap ta, tb; ta.pp2 = B(t, p2); tb.pp2 = B(q, p2);
	unsigned status = 0, pad = script.pad(), pausebtn = 0; ll game_clk = 0, clk = 0, tail = 0;
	ll wrong_write = 0, writes = 0, wrong_sn = 0, sns = 0, wrong_audio = 0, first_wrong = -1; int events_at_wrong = -1;
	std::deque<int> qa, qb; ll seq_wrong = 0; std::deque<int> sa, sb; ll sseq_wrong = 0;
	std::vector<unsigned char> pa, pb, still; std::deque<std::vector<unsigned char>> refs; ll pics = 0, pics_wrong = 0, pics_size = 0, pics_turned = 0, held_pics = 0, held_moved = 0, held_sound = 0, held_clk = 0;
	bool in_hold = false; int held_n = 0; ll holds = 0, holds_pic = 0, hold_not_whole = 0, hold_start = 0, max_hold = 0; bool pic_mixed = true, qpic_mixed = false;
	std::vector<unsigned char> last_run, live; ll moving = 0, copy_differs = 0;
	// what happens next
	int done = 0; bool osd = false, button = false, want_pause = false; ll next = clk + R(1000, FRAME), until = 0, release = 0; int target = 0; ll n_osd = 0, n_btn = 0, n_flip = 0, n_h = 0, n_v = 0, in_hs = 0, in_vs = 0, late = 0;
	std::set<int> hv, vv;
	bool pvb = B(t, vblank), pq = B(q, vblank); sy.hs = B(t, hsync); sy.vs = B(t, vsync); sy.hb = B(t, hblank); sy.vb = B(t, vblank);
	auto set = [&]() { H(t, s_status) = status; H(t, s_joy) = pad | (pausebtn ? 1u << 11 : 0); t->OSD_STATUS = osd; H(q, s_joy) = pad; H(q, s_status) = 0; q->OSD_STATUS = 0; };
	set();
	auto pos_change = [&]() {
		int k = R(0, 2); if (k != 1) { int v = R(0, 15); while (v == (int)(status >> 16 & 15)) v = R(0, 15); status = (status & ~0xF0000u) | v << 16; n_h++; hv.insert(v); }
		if (k != 0) { int v = R(0, 15); while (v == (int)(status >> 20 & 15)) v = R(0, 15); status = (status & ~0xF00000u) | v << 20; n_v++; vv.insert(v); }
		if (B(t, hsync)) in_hs++; if (B(t, vsync)) in_vs++;
	};
	while (done < asked || want_pause || osd || button || tail < 3 * FRAME) {
		if (done >= asked && !want_pause && !osd && !button) tail++;
		// ---------------- the menu and the pause button
		if (mode == "pos" && done < asked && clk >= next) {
			bool go = target == 0 || (target == 1 && B(t, hsync)) || (target == 2 && B(t, vsync)) || clk > next + 2 * FRAME;
			if (go) { pos_change(); set(); done++; next = clk + R(1, 2 * FRAME); if (R(0, 9) == 0) next = clk + R(1, 200); int z = R(0, 9); target = z < 4 ? 1 : z < 6 ? 2 : 0; if (target == 1) next += 0; }
		}
		if (mode == "pause") {
			if (!want_pause && done < asked && clk >= next) {
				want_pause = true; if (R(0, 1)) { osd = true; n_osd++; } else { button = true; pausebtn = 1; release = clk + R(100, FRAME); n_btn++; }
				ll len = R(0, 3) == 0 ? R(1000, FRAME) : R(FRAME, 14 * FRAME); until = clk + len; set();
			}
			if (button && pausebtn && clk >= release && clk < until) { pausebtn = 0; set(); }
			if (want_pause && clk >= until) {
				if (osd) { osd = false; want_pause = false; }
				else if (pausebtn) { pausebtn = 0; until = clk + 50; }
				else { pausebtn = 1; want_pause = false; release = clk + R(100, 5000); until = 1LL << 60; }
				set(); if (!want_pause) { done++; next = clk + R(FRAME / 2, 14 * FRAME); if (button) { button = false; late = release; } }
			}
			if (late && clk >= late) { pausebtn = 0; late = 0; set(); }
			if (late && next < late + 100) next = late + 100;
		}
		if (mode == "menu" && clk >= next) {
			if (done < asked) { int z = R(0, 9); if (z < 4) { status ^= 1u << 7; n_flip++; } else if (z < 7) { osd = !osd; n_osd++; } else pos_change(); done++; }
			else osd = false;
			set(); next = clk + R(1, FRAME * 3 / 2);
		}
		// ---------------- one clock
		bool held = B(t, HOLD);
		if (!held) {
			if (game_clk % FRAME == 0) { pad = script.at(warm + game_clk / FRAME); set(); }
			tb.before(q);
		}
		bool ce = B(t, ce_pix), qce = B(q, ce_pix); ta.before(t);
		tick(t); clk++; ta.after(t);
		sy.step(B(t, hsync), B(t, vsync), B(t, hblank), B(t, vblank));
		if (!held) {
			tick(q); tb.after(q); game_clk++;
			bool w = ta.wr != tb.wr || (ta.wr && (ta.a != tb.a || ta.d != tb.d)), s = ta.sn != tb.sn || (ta.sn && ta.s != tb.s);
			writes += ta.wr; sns += ta.sn; wrong_write += w; wrong_sn += s;
			if ((w || s) && first_wrong < 0) { first_wrong = game_clk; events_at_wrong = done; }
			if (!B(t, HOLD) && B(t, audio) != B(q, audio)) wrong_audio++;
			// the same without looking at the time
			if (tb.wr) qb.push_back(tb.a << 8 | tb.d); if (tb.sn) sb.push_back(tb.s);
			if (qce) {
				if (!B(q, hblank) && !B(q, vblank)) pb.push_back(B(q, rgb));
				if (B(q, vblank) && !pq) { refs.push_back(pb); pb.clear(); }
				pq = B(q, vblank);
			}
		}
		if (ta.wr) qa.push_back(ta.a << 8 | ta.d); if (ta.sn) sa.push_back(ta.s);
		while (qa.size() && qb.size()) { if (qa.front() != qb.front()) seq_wrong++; qa.pop_front(); qb.pop_front(); }
		while (sa.size() && sb.size()) { if (sa.front() != sb.front()) sseq_wrong++; sa.pop_front(); sb.pop_front(); }
		bool now = B(t, HOLD);
		if (now) { held_clk++; if (B(t, audio) != 0) held_sound++; }
		if (now && !in_hold) { in_hold = true; holds++; held_n = 0; still.clear(); live.clear(); if (pa.size() == 256 * 224) live = pa; hold_start = clk; pic_mixed = true; }
		if (!now && in_hold) { in_hold = false; if (held_n) holds_pic++; ll n = clk - hold_start; if (n > max_hold) max_hold = n; if (n % FRAME) hold_not_whole++; pic_mixed = true; }
		if (ce) {
			if (!B(t, hblank) && !B(t, vblank)) pa.push_back(B(t, rgb));
			if (B(t, vblank) && !pvb) {
				if (clk > FRAME && pa.size() != 256 * 224) pics_size++;
				std::vector<unsigned char> turned(pa.rbegin(), pa.rend());
				if (now && !pic_mixed) {            // a picture that was drawn wholly in pause
					held_pics++; if (held_n++ == 0) still = pa; else if (pa != still && !(mode == "menu" && std::vector<unsigned char>(pa.rbegin(), pa.rend()) == still)) held_moved++;
				}
				else if (!now) {
					// the picture of the reference with the same number
					if (live.size()) { if (refs.size() && pa != refs.front()) copy_differs++; pa = live; turned.assign(pa.rbegin(), pa.rend()); live.clear(); }
					if (refs.size()) { pics++; if (pa == refs.front()) ; else if (mode == "menu" && turned == refs.front()) pics_turned++; else if (clk > FRAME) pics_wrong++; if (pa != last_run) moving++; last_run = pa; refs.pop_front(); }
				}
				pa.clear(); pic_mixed = !now;
			}
			pvb = B(t, vblank);
		}
		if (refs.size() > 3) refs.pop_front();
	}
	printf("%s %s seed %u: %d events, %.1f pictures\n", mode.c_str(), save.c_str(), seed, asked, clk / (double)FRAME);
	if (mode != "pause") printf("  changes: H Position %lld (%zu values), V Position %lld (%zu values), made while hsync was on %lld, while vsync was on %lld; Flip Screen %lld, menu opened or closed %lld\n", n_h, hv.size(), n_v, vv.size(), in_hs, in_vs, n_flip, n_osd);
	else printf("  pauses: by the menu %lld, by the button %lld\n", n_osd, n_btn);
	sy.print();
	printf("  the core stood still %lld times, %.1f pictures in all, longest %.1f; not a whole number of pictures %lld\n", holds, held_clk / (double)FRAME, max_hold / (double)FRAME, hold_not_whole);
	printf("  pictures wholly in pause %lld (in %lld pauses): changed %lld; clocks with sound in pause %lld\n", held_pics, holds_pic, held_moved, held_sound);
	printf("  against the run without pause and menu: %lld CPU writes, %lld at another time or different; %lld sound bytes, %lld at another time or different; clocks with other sound %lld\n", writes, wrong_write, sns, wrong_sn, wrong_audio);
	printf("  the same by order only: writes different %lld, sound bytes different %lld\n", seq_wrong, sseq_wrong);
	if (first_wrong >= 0) printf("  first difference after %.3f pictures of play, after %d events\n", first_wrong / (double)FRAME, events_at_wrong);
	printf("  pictures compared %lld (%lld of them turned, %lld not like the one before): different %lld, wrong size %lld\n  (last picture drawn in pause unlike the last one before the pause, because the game changed its memory while that one was drawn: %lld)\n", pics, pics_turned, moving, pics_wrong, pics_size, copy_differs);
	printf("RESULT %s sync_bad=%lld write_bad=%lld sound_bad=%lld audio_bad=%lld pic_bad=%lld size_bad=%lld still_bad=%lld heldsound_bad=%lld\n", mode.c_str(), sy.bad(), wrong_write, wrong_sn, wrong_audio, pics_wrong, pics_size, held_moved, held_sound);
	return 0;
}
