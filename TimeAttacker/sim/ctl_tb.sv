// Test of bat_input: verilator --binary ctl_tb.sv ../rtl/controls.sv
module ctl_tb;
reg clk = 0, reset = 1, frame = 0, left = 0, right = 0, rev = 0; reg [8:0] sp = 0; reg [7:0] pd = 0, st = 0; reg [1:0] ss = 0, ps = 0; wire [7:0] pos;
bat_input u(.clk(clk), .reset(reset), .frame(frame), .spinner(sp), .paddle(pd), .stick(st), .left(left), .right(right), .spin_speed(ss), .spin_reverse(rev), .pad_speed(ps), .pos(pos));
integer bad = 0;
task t(input integer n); repeat (n) begin @(negedge clk); end endtask
task fr(input integer n); repeat (n) begin @(negedge clk) frame = 1; @(negedge clk) frame = 0; end endtask
task ck(input [255:0] s, input integer w); begin t(3); if (pos != w) bad = bad + 1; $display("%0s: %0d (%0d) %s", s, pos, w, pos == w ? "ok" : "WRONG"); end endtask
task spin(input integer d); begin @(negedge clk) sp = {~sp[8], d[7:0]}; t(2); end endtask
always #1 clk = ~clk;
initial begin
	t(4); reset = 0; ck("start", 122);
	spin(10); ck("spinner +10", 132); spin(-20); ck("spinner -20", 112); ss = 1; spin(10); ck("half", 117); ss = 3; spin(-5); ck("quadruple", 97); ss = 0; rev = 1; spin(7); ck("reverse", 90); rev = 0;
	spin(-128); ck("low end", 13); spin(127); spin(127); ck("high end", 232);
	pd = 1; t(2); pd = 0; ck("paddle 0", 13); pd = 255; ck("paddle 255", 232); pd = 128; ck("paddle 128", 123);
	st = 127; fr(1); ck("stick right", 232); st = -8'sd127; fr(1); ck("stick left", 13); st = 0; fr(1); ck("stick centre", 122);
	right = 1; fr(10); right = 0; ck("pad right 10 pictures", 157); fr(5); ck("pad released", 157); left = 1; ps = 2; fr(10); left = 0; ck("pad left fast", 97); left = 1; fr(60); ck("pad left end", 13); left = 0;
	spin(3); fr(3); ck("spinner after pad", 16);
	$display("%0d wrong", bad); $finish;
end
endmodule
