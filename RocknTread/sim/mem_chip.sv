// rtl/mem.sv with a model of the SDRAM chip behind it. The chip does what its mode register says: bursts of 4 and CAS 2 are
// demanded; with A9 = 0 a write goes on for the whole burst, as in the real chip, with A9 = 1 it is one word.
module mem_chip (
	input logic clk, clk2x, init,
	input logic dl_we, input logic [23:0] dl_addr, input logic [15:0] dl_data, output logic dl_busy,
	input logic prg_req, input logic [16:0] prg_ra, output logic prg_ok, output logic [63:0] prg_rd,
	input logic fg_req, input logic [16:0] fg_ra, output logic fg_ok,
	input logic bg_req, input logic [17:0] bg_ra, output logic bg_ok,
	input logic ro_req, input logic [17:0] ro_ra, output logic ro_ok, output logic [63:0] tile_rd,
	input logic sp_req, input logic [18:0] sp_ra, output logic sp_ok, output logic [63:0] sp_rd,
	output logic [31:0] refreshes, output logic bad
);
	wire [15:0] DQ; logic [12:0] A; logic [1:0] BA; logic WE, RAS, CAS, DQML, DQMH;
	mem u (.*, .SDRAM_DQ(DQ), .SDRAM_A(A), .SDRAM_BA(BA), .SDRAM_nWE(WE), .SDRAM_nRAS(RAS), .SDRAM_nCAS(CAS), .SDRAM_nCS(), .SDRAM_CKE(), .SDRAM_DQML(DQML), .SDRAM_DQMH(DQMH));
	// the chip's clock is turned 180 degrees
	logic [15:0] m [0:(1<<24)-1]; logic [12:0] row [0:3]; logic [3:0] open;
	// Data comes out a clock later than the chip's CAS 2: that is the way through
	// the pins and back, which the controller counts on (see its STATE_READ0).
	logic [15:0] dq, dq0; logic oe, oe0; assign DQ = oe ? dq : 16'bz;
	logic [23:0] ra; logic [2:0] st, left;
	wire mode_bad = mode[8:0] != 9'b00_010_0_010;
	logic [12:0] mode; logic [23:0] wa; logic [2:0] wleft;      // the rest of a write burst
	initial begin mode = 0; wleft = 0; open = 0; oe = 0; oe0 = 0; st = 0; left = 0; refreshes = 0; bad = 0; end
	always @(negedge clk2x) begin
		oe0 <= 0; oe <= oe0; dq <= dq0;
		if (wleft != 0) begin
			if (!DQML) m[wa][7:0] <= DQ[7:0];
			if (!DQMH) m[wa][15:8] <= DQ[15:8];
			wa[1:0] <= wa[1:0] + 2'd1; wleft <= wleft - 3'd1;
		end
		case ({RAS, CAS, WE})
			3'b000: mode <= A;
			3'b011: begin if (open[BA]) bad <= 1; open[BA] <= 1; row[BA] <= A; end
			3'b100: begin if (!open[BA] || mode_bad) bad <= 1; open[BA] <= 0;
				if (!A[11]) m[{BA, row[BA], A[8:0]}][7:0] <= DQ[7:0];
				if (!A[12]) m[{BA, row[BA], A[8:0]}][15:8] <= DQ[15:8];
				wa <= {BA, row[BA], A[8:2], A[1:0] + 2'd1}; wleft <= mode[9] ? 3'd0 : 3'd3; end
			3'b101: begin if (!open[BA] || mode_bad) bad <= 1; open[BA] <= 0; ra <= {BA, row[BA], A[8:0]}; st <= 1; left <= 4; end
			3'b001: begin refreshes <= refreshes + 1; if (open != 0) bad <= 1; end
			default: ;
		endcase
		if (st != 0) begin
			// CAS 2: first word two clocks after the command
			dq0 <= m[{ra[23:2], ra[1:0]}]; oe0 <= 1; ra[1:0] <= ra[1:0] + 1; left <= left - 1;
			if (left == 1) st <= 0;
		end
	end
endmodule
