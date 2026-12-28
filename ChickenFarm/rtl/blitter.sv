//============================================================================
//  Picture drawing chip: copies rectangles from the picture ROMs to the page
//  that is not on screen
//
//  Eight registers of 16 bits; a write to the last one starts the work:
//    1 first line on screen (signed)     5 width - 1
//    2 first column in the ROM           6 first column on screen
//    3 line in the ROM, minus 1          7 height - 1
//  A dot of 0 is transparent. A start with 2 in registers 6 and 7 changes the
//  pages instead. INT1 comes when the work is done and stays until register 0
//  is written.
//
//  The ROM picture is 1024 dots wide and 3072 lines high. The real speed is
//  not known; as in MAME a dot takes a period of 32 MHz. Here the drawing is
//  a little ahead of that, and INT1 waits for the time.
//
//  SPDX-License-Identifier: GPL-3.0-or-later
//============================================================================

module blitter
(
	input             clk,
	input             reset,
	input             ce32,         // 32 MHz pace

	input             wr,           // one clock
	input       [2:0] reg_no,
	input      [15:0] din,
	output reg        irq,
	output reg        page,         // page on screen

	// picture ROM: groups of 8 dots, at most 4 on their way
	output            rom_rd,       // stays until rom_take
	output     [18:0] rom_addr,     // group
	input             rom_take,     // one clock
	input             rom_done,     // one clock, for each group that is complete in the buffer
	input             clk_mem,
	input             buf_we,
	input       [4:0] buf_wa,
	input      [15:0] buf_wd,

	output reg        vram_we,
	output reg [17:0] vram_wa,      // page, line, column
	output reg [14:0] vram_wd
);

reg [15:0] r [0:7];
reg        go = 0;
always @(posedge clk) begin
	go <= 0;
	if (wr) begin
		r[reg_no] <= din;
		go <= (reg_no == 7);
	end
	if (reset) go <= 0;
end

wire       flip = (r[6] == 16'd2) && (r[7] == 16'd2);

// ---- time ----
reg [33:0] left;
reg        run = 0;                 // time not over
reg        go_d = 0, go_2 = 0;
reg [33:0] area;
wire       f_busy, d_busy;
always @(posedge clk) begin
	area <= ({1'b0, r[5]} + 17'd1) * ({1'b0, r[7]} + 17'd1);
	go_d <= go; go_2 <= go_d;
	if (go) run <= 1;
	if (go_2) left <= area;
	else if (run & ~go_d) begin
		if (left > 34'd1) begin if (ce32) left <= left - 1'd1; end
		else if (~f_busy & ~d_busy & ce32) begin run <= 0; irq <= 1; end
	end
	if (wr && reg_no == 0) irq <= 0;
	if (go_d & flip) page <= ~page;
	if (reset) begin run <= 0; irq <= 0; page <= 0; end
end

// line of the ROM picture, modulo 3072
wire [16:0] src0 = {1'b0, 16'(r[3] + 16'd1)};
function [1:0] mod3(input [5:0] n);
	mod3 = 2'(n % 6'd3);
endfunction
reg  [11:0] first_line;
always @(posedge clk) first_line <= {mod3(src0[15:10]), src0[9:0]};

// ---- reading ----
reg         f_run = 0, f_new;
reg  [11:0] f_src;
reg  [15:0] f_dst;
reg  [15:0] f_rows;                 // rows left - 1
reg   [6:0] f_grp;
reg  [13:0] f_cnt;                  // groups left - 1
reg   [2:0] room = 4;
wire [16:0] last_dot  = {1'b0, r[5]} + {14'd0, r[2][2:0]};
wire        d_free;
wire        f_vis = (f_dst[15:8] == 0);
wire [11:0] f_next = (f_src == 12'd3071) ? 12'd0 : f_src + 1'd1;
assign f_busy   = f_run;
assign rom_rd   = f_run & ~f_new & f_vis & (room != 0);
assign rom_addr = {f_src, f_grp};
always @(posedge clk) begin
	room <= room - {2'd0, rom_take} + {2'd0, d_free};
	if (f_run) begin
		if (f_new) begin
			f_new <= 0; f_grp <= r[2][9:3]; f_cnt <= last_dot[16:3];
		end else if (~f_vis | (rom_take & (f_cnt == 0))) begin
			f_new <= 1; f_src <= f_next; f_dst <= f_dst + 1'd1; f_rows <= f_rows - 1'd1;
			if (f_rows == 0) f_run <= 0;
		end else if (rom_take) begin
			f_grp <= f_grp + 1'd1; f_cnt <= f_cnt - 1'd1;
		end
	end
	if (go_d & ~flip) begin f_run <= 1; f_new <= 1; f_src <= first_line; f_dst <= r[1]; f_rows <= r[7]; end
	if (reset) begin f_run <= 0; room <= 4; end
end

// ---- buffer of 4 groups ----
(* ramstyle = "MLAB, no_rw_check" *) reg [15:0] buffer [0:31];
always @(posedge clk_mem) if (buf_we) buffer[buf_wa] <= buf_wd;

// ---- drawing ----
reg         d_run = 0, d_new;
reg  [15:0] d_dst;
reg  [15:0] d_rows, d_cnt;
reg   [8:0] d_x;
reg   [2:0] d_dot;
reg   [1:0] d_grp = 0;
reg   [2:0] have = 0;
wire        d_vis  = (d_dst[15:8] == 0);
wire        d_step = d_run & ~d_new & d_vis & (have != 0);
wire        d_last = (d_cnt == 0);
wire [15:0] dot    = buffer[{d_grp, d_dot}];
assign d_busy = d_run;
assign d_free = d_step & (d_last | (d_dot == 7));
always @(posedge clk) begin
	have <= have + {2'd0, rom_done} - {2'd0, d_free};
	if (d_free) d_grp <= d_grp + 1'd1;
	if (d_run) begin
		if (d_new) begin
			d_new <= 0; d_x <= r[6][8:0]; d_dot <= r[2][2:0]; d_cnt <= r[5];
		end else if (~d_vis | (d_step & d_last)) begin
			d_new <= 1; d_dst <= d_dst + 1'd1; d_rows <= d_rows - 1'd1;
			if (d_rows == 0) d_run <= 0;
		end else if (d_step) begin
			d_x <= d_x + 1'd1; d_dot <= d_dot + 1'd1; d_cnt <= d_cnt - 1'd1;
		end
	end
	vram_we <= d_step & (dot != 0);
	vram_wa <= {~page, d_dst[7:0], d_x};
	vram_wd <= dot[14:0];
	if (go_d & ~flip) begin d_run <= 1; d_new <= 1; d_dst <= r[1]; d_rows <= r[7]; end
	if (reset) begin d_run <= 0; have <= 0; d_grp <= 0; vram_we <= 0; end
end

`ifdef VERILATOR
always @(posedge clk) if (go & run & ~reset) $display("blitter: started while busy");
`endif

endmodule
