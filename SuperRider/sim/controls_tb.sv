// Every pad button, one at a time, through controls.sv: is it the bit that the
// game reads (port bits as in MAME's suprridr.cpp, up and down as in the program)?
//   verilator --binary --timing -Wno-fatal --top controls_tb controls_tb.sv ../rtl/controls.sv && obj_dir/Vcontrols_tb
module controls_tb;

reg  [10:0] joy = 0;
wire  [7:0] j, s;
wire        p;
controls controls (.joy(joy), .in_joy(j), .in_system(s), .pause(p));

integer bad = 0;

task check(input [87:0] name, input [10:0] keys, input [7:0] want_j, input [7:0] want_s, input want_p);
begin
	joy = keys; #1;
	$display("%s  A000=%02X A800=%02X pause=%0d  %s", name, j, s, p, (j == want_j && s == want_s && p == want_p) ? "ok" : "WRONG");
	if (j != want_j || s != want_s || p != want_p) bad = bad + 1;
end
endtask

initial begin
	check("nothing",    11'h000, 8'h00, 8'h03, 0);
	check("right",      11'h001, 8'h02, 8'h03, 0);
	check("left",       11'h002, 8'h01, 8'h03, 0);
	check("down",       11'h004, 8'h04, 8'h03, 0);
	check("up",         11'h008, 8'h08, 8'h03, 0);
	check("accelerate", 11'h010, 8'h10, 8'h03, 0);
	check("jump",       11'h020, 8'h20, 8'h03, 0);
	check("start 1",    11'h040, 8'h00, 8'h07, 0);
	check("start 2",    11'h080, 8'h00, 8'h0B, 0);
	check("coin",       11'h100, 8'h00, 8'h02, 0);
	check("service",    11'h200, 8'h00, 8'h01, 0);
	check("pause",      11'h400, 8'h00, 8'h03, 1);
	$display("%0d wrong", bad);
	$finish;
end

endmodule
