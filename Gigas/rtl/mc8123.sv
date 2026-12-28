//============================================================================
//  Sega MC-8123 (Z80 with encrypted code), the decryption part
//
//  One table number is picked from the address, the key memory turns it into
//  a key byte, and that byte selects how the ROM byte is unscrambled. Opcodes
//  and data use different halves of the key.
//
//  Follows MAME's mc8123.cpp by Nicola Salmoria and David Widel.
//
//  SPDX-License-Identifier: BSD-3-Clause
//============================================================================

module mc8123
(
	input             clk,
	input      [15:0] addr,
	input             opcode,

	output     [12:0] key_addr,
	input       [7:0] key_data,     // one clock after key_addr
	input       [7:0] rom_data,     // one clock after addr

	output reg  [7:0] dout          // two clocks after addr
);

assign key_addr = {~opcode, addr[15:10], addr[8], addr[6], addr[4], addr[2:0]};

function automatic [7:0] type0(input [7:0] din, input [3:0] param, input [1:0] swap);
	reg [7:0] val;
	val = din;
	if (swap == 0) val = {val[7], val[5], val[3], val[1], val[2], val[0], val[6], val[4]};
	if (swap == 1) val = {val[5], val[3], val[7], val[2], val[1], val[0], val[4], val[6]};
	if (swap == 2) val = {val[0], val[3], val[4], val[6], val[7], val[1], val[5], val[2]};
	if (swap == 3) val = {val[0], val[7], val[3], val[2], val[6], val[4], val[1], val[5]};
	if (param[3] && val[7])
		val = val ^ 8'h29;
	if (param[2] && val[6])
		val = val ^ 8'h86;
	if (val[6]) val = val ^ 8'h80;
	if (param[1] && val[7])
		val = val ^ 8'h40;
	if (val[2]) val = val ^ 8'h21;
	val = val ^ 8'h1A;
	if (param[2]) val = val ^ 8'h25;
	if (param[1]) val = val ^ 8'hC0;
	if (param[0]) val = val ^ 8'h21;
	if (param[0]) val = {val[7], val[6], val[5], val[1], val[4], val[3], val[2], val[0]};
	return val;
endfunction

function automatic [7:0] type1a(input [7:0] din, input [3:0] param, input [1:0] swap);
	reg [7:0] val;
	val = din;
	if (swap == 0) val = {val[4], val[2], val[6], val[5], val[3], val[7], val[1], val[0]};
	if (swap == 1) val = {val[6], val[0], val[5], val[4], val[3], val[2], val[1], val[7]};
	if (swap == 2) val = {val[2], val[3], val[6], val[1], val[4], val[0], val[7], val[5]};
	if (swap == 3) val = {val[6], val[5], val[1], val[3], val[2], val[7], val[0], val[4]};
	if (param[2]) val = {val[7], val[6], val[1], val[5], val[3], val[2], val[4], val[0]};
	if (val[1]) val = val ^ 8'h01;
	if (val[6]) val = val ^ 8'h08;
	if (val[7]) val = val ^ 8'h48;
	if (val[2]) val = val ^ 8'h4A;
	if (val[4]) val = val ^ 8'hC4;
	if (val[7] ^ val[2])
		val = val ^ 8'h10;
	val = val ^ 8'h4B;
	if (param[3]) val = val ^ 8'h84;
	if (param[1]) val = val ^ 8'h48;
	if (param[0]) val = {val[7], val[6], val[1], val[4], val[3], val[2], val[5], val[0]};
	return val;
endfunction

function automatic [7:0] type1b(input [7:0] din, input [3:0] param, input [1:0] swap);
	reg [7:0] val;
	val = din;
	if (swap == 0) val = {val[1], val[0], val[3], val[2], val[5], val[6], val[4], val[7]};
	if (swap == 1) val = {val[2], val[0], val[5], val[1], val[7], val[4], val[6], val[3]};
	if (swap == 2) val = {val[6], val[4], val[7], val[2], val[0], val[5], val[1], val[3]};
	if (swap == 3) val = {val[7], val[1], val[3], val[6], val[0], val[2], val[5], val[4]};
	if (val[2] && val[0])
		val = val ^ 8'h90;
	if (val[7]) val = val ^ 8'h04;
	if (val[5]) val = val ^ 8'h84;
	if (val[1]) val = val ^ 8'h20;
	if (val[6]) val = val ^ 8'h02;
	if (val[4]) val = val ^ 8'h60;
	if (val[0]) val = val ^ 8'h46;
	if (val[3]) val = val ^ 8'hC7;
	val = val ^ 8'h51;
	if (param[3]) val = val ^ 8'h12;
	if (param[2]) val = val ^ 8'hC9;
	if (param[1]) val = val ^ 8'h18;
	if (param[0]) val = val ^ 8'h47;
	return val;
endfunction

function automatic [7:0] type2a(input [7:0] din, input [3:0] param, input [1:0] swap);
	reg [7:0] val;
	val = din;
	if (swap == 0) val = {val[0], val[1], val[4], val[3], val[5], val[6], val[2], val[7]};
	if (swap == 1) val = {val[6], val[3], val[0], val[5], val[7], val[4], val[1], val[2]};
	if (swap == 2) val = {val[1], val[6], val[4], val[5], val[0], val[3], val[7], val[2]};
	if (swap == 3) val = {val[4], val[6], val[7], val[5], val[2], val[3], val[1], val[0]};
	if (val[3] || (param[1] && val[2]))
		val = {val[6], val[0], val[7], val[4], val[3], val[2], val[1], val[5]};
	if (val[5]) val = val ^ 8'h80;
	if (val[6]) val = val ^ 8'h20;
	if (val[0]) val = val ^ 8'h40;
	if (val[4]) val = val ^ 8'h09;
	if (val[1]) val = val ^ 8'h04;
	val = val ^ 8'hF2;
	if (param[2]) val = val ^ 8'h1F;
	if (param[3]) begin
		if (param[0])
			val = {val[7], val[6], val[5], val[3], val[4], val[1], val[2], val[0]};
		else
			val = {val[7], val[6], val[5], val[1], val[2], val[4], val[3], val[0]};
	end
	else if (param[0]) begin
		val = {val[7], val[6], val[5], val[2], val[1], val[3], val[4], val[0]};
	end
	return val;
endfunction

function automatic [7:0] type2b(input [7:0] din, input [3:0] param, input [1:0] swap);
	reg [7:0] val;
	val = din;
	if (swap == 0) val = {val[1], val[3], val[4], val[6], val[5], val[7], val[0], val[2]};
	if (swap == 1) val = {val[0], val[1], val[5], val[4], val[7], val[3], val[2], val[6]};
	if (swap == 2) val = {val[3], val[5], val[4], val[1], val[6], val[2], val[0], val[7]};
	if (swap == 3) val = {val[5], val[2], val[3], val[0], val[4], val[7], val[6], val[1]};
	if (val[7] && val[3])
		val = val ^ 8'h51;
	if (val[7]) val = val ^ 8'h04;
	if (val[5]) val = val ^ 8'h88;
	if (val[1]) val = val ^ 8'h20;
	if (val[4]) val = val ^ 8'hAA;
	if (val[7] && val[5])
		val = val ^ 8'h11;
	if (val[5] && val[1])
		val = val ^ 8'h11;
	if (val[6]) val = val ^ 8'hA0;
	if (val[3]) val = val ^ 8'hE2;
	if (val[2]) val = val ^ 8'h0A;
	val = val ^ 8'h8E;
	if (param[3]) val = val ^ 8'h4A;
	if (param[2]) val = val ^ 8'hEE; 
	if (param[1]) val = val ^ 8'h80;
	if (param[0]) val = val ^ 8'h24;
	return val;
endfunction

function automatic [7:0] type3a(input [7:0] din, input [3:0] param, input [1:0] swap);
	reg [7:0] val;
	val = din;
	if (swap == 0) val = {val[5], val[3], val[1], val[7], val[0], val[2], val[6], val[4]};
	if (swap == 1) val = {val[3], val[1], val[2], val[5], val[4], val[7], val[0], val[6]};
	if (swap == 2) val = {val[5], val[6], val[1], val[2], val[7], val[0], val[4], val[3]};
	if (swap == 3) val = {val[5], val[6], val[7], val[0], val[4], val[2], val[1], val[3]};
	if (val[2]) val = val ^ 8'hB0;
	if (val[3]) val = val ^ 8'h01;
	if (param[0]) val = {val[7], val[2], val[5], val[4], val[3], val[1], val[0], val[6]};
	if (val[1]) val = val ^ 8'h41;
	if (val[3]) val = val ^ 8'h16;
	if (param[3]) val = val ^ 8'h18;
	if (val[3]) val = {val[5], val[6], val[7], val[4], val[3], val[2], val[1], val[0]};
	if (val[5]) val = val ^ 8'h06;
	val = val ^ 8'h78;
	if (param[2]) val = val ^ 8'h80;
	if (param[1]) val = val ^ 8'h10;
	if (param[0]) val = val ^ 8'h01;
	return val;
endfunction

function automatic [7:0] type3b(input [7:0] din, input [3:0] param, input [1:0] swap);
	reg [7:0] val;
	val = din;
	if (swap == 0) val = {val[3], val[7], val[5], val[4], val[0], val[6], val[2], val[1]};
	if (swap == 1) val = {val[7], val[5], val[4], val[6], val[1], val[2], val[0], val[3]};
	if (swap == 2) val = {val[7], val[4], val[3], val[0], val[5], val[1], val[6], val[2]};
	if (swap == 3) val = {val[2], val[6], val[4], val[1], val[3], val[7], val[0], val[5]};
	if (val[2]) val = val ^ 8'h80;
	if (val[7]) val = {val[7], val[6], val[3], val[4], val[5], val[2], val[1], val[0]};
	if (param[3]) val = val ^ 8'h80;
	if (val[4]) val = val ^ 8'h40;
	if (val[1]) val = val ^ 8'h54;
	if (val[7] && val[6])
		val = val ^ 8'h02;
	if (val[7]) val = val ^ 8'h02;
	if (param[3]) val = val ^ 8'h80;
	if (param[2]) val = val ^ 8'h01;
	if (param[3]) val = {val[4], val[6], val[3], val[2], val[5], val[0], val[1], val[7]};
	if (val[4]) val = val ^ 8'h02;
	if (val[5]) val = val ^ 8'h10;
	if (val[7]) val = val ^ 8'h04;
	val = val ^ 8'h2C;
	if (param[1]) val = val ^ 8'h80;
	if (param[0]) val = val ^ 8'h08;
	return val;
endfunction

wire [7:0] k = ~key_data;

reg [2:0] mode;
reg [1:0] swap;
reg [3:0] param;
always @(*) begin
	mode[0]  = k[0] ^ k[2];
	mode[1]  = k[0] ^ k[1] ^ k[2] ^ k[4];
	mode[2]  = k[4] ^ k[5];
	swap[0]  = k[0] ^ k[1];
	swap[1]  = k[2] ^ k[3];
	param[0] = k[0];
	param[1] = k[0] ^ k[2] ^ k[3];
	param[2] = k[0] ^ k[1] ^ k[6];
	param[3] = k[1] ^ k[6] ^ k[7];
	if (!opcode) begin
		param[0] = ~param[0];
		mode[0]  = ~mode[0];
	end
end

always @(posedge clk) begin
	if (k == 0) dout <= rom_data;
	else case (mode)
		3'd0, 3'd1: dout <= type0 (rom_data, param, swap);
		3'd2:       dout <= type1a(rom_data, param, swap);
		3'd3:       dout <= type1b(rom_data, param, swap);
		3'd4:       dout <= type2a(rom_data, param, swap);
		3'd5:       dout <= type2b(rom_data, param, swap);
		3'd6:       dout <= type3a(rom_data, param, swap);
		3'd7:       dout <= type3b(rom_data, param, swap);
	endcase
end

endmodule
