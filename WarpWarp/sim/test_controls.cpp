// Checks the paddle, stick and switch logic of rtl/controls.sv.
#include "Vcontrols.h"
#include <cstdio>
#include <cstdlib>
Vcontrols *t; int bad = 0, n = 0;
void clk(int k = 1) { while (k--) { t->clk = 0; t->eval(); t->clk = 1; t->eval(); } }
void frames(int k) { while (k--) { t->frame = 1; clk(); t->frame = 0; clk(20); } }
void check(const char *what, int got, int want) { n++; if (got != want) { bad++; printf("FAIL %s: got %02x, want %02x\n", what, got, want); } }
int main() {
	t = new Vcontrols; t->stick_0 = t->stick_1 = 0; t->coin_open = 1; t->upright = 1; t->dip = 0x13; clk(20);
	t->game = 0; frames(2);
	check("gee bee idle switches", t->sw0, 0xff); check("gee bee centre", t->vol, 0x58);
	t->joy = 1; frames(100); check("right end", t->vol, 0x10);
	t->joy = 2; frames(1); check("one step left", t->vol, 0x10 + 5);
	frames(100); check("left end", t->vol, 0xa0);
	t->joy = 0; t->stick_0 = 127; frames(3); check("stick right", t->vol, 0x11);
	t->stick_0 = 0x80; frames(3); check("stick left", t->vol, 0xa0);
	t->stick_0 = 0; frames(3); check("stick centre", t->vol, 0x58);
	t->spinner_0 = 0x100 | 10; clk(6); check("spinner right", t->vol, 0x58 - 10);
	t->spinner_0 = 0x000 | (-20 & 255); clk(6); check("spinner left", t->vol, 0x58 + 10);
	frames(3); check("resting stick does not pull back", t->vol, 0x58 + 10);
	t->spinner_0 = 0x100 | 0x80; clk(6); t->spinner_0 = 0x80; clk(6); check("spinner end stop", t->vol, 0xa0);
	t->paddle_0 = 128; frames(3); check("paddle centre", t->vol, 0x58);
	t->mouse = 1 << 24 | 6 << 8; clk(6); check("mouse", t->vol, 0x58 - 6); t->reverse = 1;
	t->mouse = 6 << 8; clk(6); check("mouse reversed", t->vol, 0x58);
	t->joy = 1; frames(100); check("reversed right", t->vol, 0xa0); t->reverse = 0; t->joy = 0;
	t->game = 4; t->paddle_0 = 255; frames(3); check("bomb bee right", t->vol, 0x15);
	t->paddle_0 = 0; frames(3); check("bomb bee left", t->vol, 0xac);
	t->joy = 0x1f0; t->test_mode = 0; clk(3); check("bomb bee switches", t->sw0, 0xff & ~(1 | 4 | 8 | 0x10 | 0x80)); check("bomb bee dip", t->dsw, 0x13);
	t->upright = 0; t->joy = 0; clk(3); check("cocktail", t->sw0, 0xbf); t->upright = 1;
	t->game = 5; clk(3); check("warp idle", t->vol, 0xff);
	t->joy = 8; clk(4); check("up", t->vol, 0x3f); t->joy = 8 | 1; clk(4); check("newest wins", t->vol, 0x9f);
	t->joy = 8; clk(4); check("back to up", t->vol, 0x3f); t->joy = 4; clk(4); check("down", t->vol, 0x0f); t->joy = 2; clk(4); check("left", t->vol, 0x6f);
	t->joy = 0x10; clk(3); check("fire 1", t->sw0, 0xef); t->flip_latch = 1; clk(3); check("fire 2", t->sw0, 0xfd); t->flip_latch = 0;
	t->game = 1; t->joy = 0x100; clk(3); check("navarone service", t->sw0, 0xdf); t->joy = 1; clk(3); check("navarone right", t->vol, 0x0f); check("navarone dip", t->dsw, 0xd3);
	t->game = 2; t->tokki = 1; t->joy = 0; clk(3); check("tokki sw0", t->sw0, 0xad); check("tokki sw1", t->sw1, 0xbf); check("tokki dsw", t->dsw, 0x93); check("tokki vol", t->vol, 0x80);
	t->joy = 0x92; clk(3); check("tokki coin", t->sw0, 0xac); check("tokki left+button", t->sw1, 0xb9); t->flip_latch = 1; clk(3); check("tokki player 2", t->sw1, 0x8f);
	t->flip_latch = 0; t->tokki = 0; t->game = 0; t->joy = 0; t->coin_open = 0; clk(3);
	t->joy = 0x80; clk(3); check("coin refused", t->sw0, 0xff); t->coin_open = 1; clk(3); check("still refused", t->sw0, 0xff);
	t->joy = 0; clk(3); t->joy = 0x80; clk(3); check("coin accepted", t->sw0, 0xfe); t->coin_open = 0; clk(3); check("coin already in", t->sw0, 0xfe);
	t->joy = 0; t->coin_open = 1; clk(3); t->joy = 0x400; clk(3); check("gee bee coin 2", t->sw0, 0xfd);
	t->joy = 0; t->coin_open = 0; clk(3); t->joy = 0x400; clk(3); check("coin 2 refused", t->sw0, 0xff);
	t->joy = 0; t->coin_open = 1; t->game = 4; clk(3); t->joy = 0x400; clk(3); check("bomb bee coin 2", t->sw0, 0xfd);
	t->game = 5; clk(3); check("warp has no coin 2", t->sw0, 0xff);
	printf("%d of %d passed\n", n - bad, n); return bad != 0;
}
