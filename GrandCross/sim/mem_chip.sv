// rtl/mem.sv with a model of the SDRAM chip behind it (CAS 2, bursts of 4).
module mem_chip (
	input logic clk, clk2x, init,
	input logic dl_we, input logic [23:0] dl_addr, input logic [15:0] dl_data, output logic dl_busy,
	input logic prg_req, input logic [17:0] prg_ra, output logic prg_ok, output logic [63:0] prg_rd,
	input logic b0_req, b1_req, fg_req, b0_bank, b1_bank, input logic [15:0] b0_ra, b1_ra, input logic [13:0] fg_ra,
	output logic b0_ok, b1_ok, fg_ok, output logic [63:0] tile_rd,
	input logic snd_req, input logic [18:0] snd_ra, output logic snd_ok,
	input logic sp_req, input logic [17:0] sp_ra, output logic sp_ok, output logic [63:0] sp_rd,
	output logic [31:0] refreshes, output logic bad
);
	wire [15:0] DQ; logic [12:0] A; logic [1:0] BA; logic WE, RAS, CAS, DQML, DQMH;
	mem u (.*, .SDRAM_DQ(DQ), .SDRAM_A(A), .SDRAM_BA(BA), .SDRAM_nWE(WE), .SDRAM_nRAS(RAS), .SDRAM_nCAS(CAS), .SDRAM_nCS(), .SDRAM_CKE(), .SDRAM_DQML(DQML), .SDRAM_DQMH(DQMH));
	// the chip's clock is turned 180 degrees
	logic [15:0] m [0:(1<<24)-1] /*verilator public_flat_rw*/; logic [12:0] row [0:3]; logic [3:0] open;
	// Data comes out a clock later than the chip's CAS 2: that is the way through
	// the pins and back, which the controller counts on (see its STATE_READ0).
	logic [15:0] dq, dq0; logic oe, oe0; assign DQ = oe ? dq : 16'bz;
	logic [23:0] ra; logic [2:0] st, left;
	initial begin open = 0; oe = 0; oe0 = 0; st = 0; left = 0; refreshes = 0; bad = 0; end
	always @(negedge clk2x) begin
		oe0 <= 0; oe <= oe0; dq <= dq0;
		case ({RAS, CAS, WE})
			3'b011: begin if (open[BA]) bad <= 1; open[BA] <= 1; row[BA] <= A; end
			3'b100: begin if (!open[BA]) bad <= 1; open[BA] <= 0;
				if (!A[11]) m[{BA, row[BA], A[8:0]}][7:0] <= DQ[7:0];
				if (!A[12]) m[{BA, row[BA], A[8:0]}][15:8] <= DQ[15:8]; end
			3'b101: begin if (!open[BA]) bad <= 1; open[BA] <= 0; ra <= {BA, row[BA], A[8:0]}; st <= 1; left <= 4; end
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
