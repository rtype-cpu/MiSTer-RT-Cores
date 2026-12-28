// The start of the core as in Arcade-NightMare.sv: settings and ROMs arrive while the picture runs
module start_top(input logic clk, locked, reset, download, input logic [1:0] rate, input logic rom_we, input logic [14:0] rom_a, input logic [7:0] rom_d,
  input logic [5:0] nv_a, input logic [7:0] nv_din, input logic nv_we, output logic ce_pix, hs, vs, hb, vb, output logic [7:0] r, g, b);
logic [1:0] rate_o;
start_rate sr(.clk, .locked, .reset, .download, .rate, .rate_o);
nightmare_core core(.clk, .reset, .vreset(!locked), .pause(1'b0), .rom_we, .rom_a, .rom_d, .nv_a, .nv_din, .nv_we, .nv_dout(), .nv_written(),
  .in0(8'hff), .in1(8'hff), .service(1'b0), .tilt(1'b0), .flip(1'b0), .rate(rate_o), .h_adj(4'd0), .v_adj(4'd0), .short_pic(2'd0), .ce_pix, .r, .g, .b, .hs, .vs, .hb, .vb, .ic10(), .audio());
endmodule
