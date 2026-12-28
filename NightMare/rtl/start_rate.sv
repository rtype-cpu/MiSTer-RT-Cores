// SPDX-License-Identifier: GPL-3.0-or-later
// Many arcade monitors do not hold 50 Hz. MiSTer sends the saved settings after the core has
// started, but before the ROMs, and ends the reset after them. Until then the picture runs
// at the added 60 Hz setting, so a monitor that is set to 60 Hz in the menu never gets 50 Hz.
module start_rate
(
    input  logic       clk,
    input  logic       locked,        // PLL
    input  logic       reset,
    input  logic       download,      // ROMs are being sent
    input  logic [1:0] rate,          // from the menu
    output logic [1:0] rate_o
);
logic seen, done;
initial begin seen = 1'b0; done = 1'b0; rate_o = 2'd2; end
always_ff @(posedge clk) begin
    if (download) seen <= 1'b1;
    if (seen && !download && !reset) done <= 1'b1;
    if (!locked) begin seen <= 1'b0; done <= 1'b0; end
    rate_o <= done ? rate : 2'd2;
end
endmodule
