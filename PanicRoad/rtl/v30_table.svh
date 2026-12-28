// Clocks of the V30 for each instruction: without memory, more with memory, more for a word at an odd address.
// Made by a program from the counts in MAME (necinstr.hxx, Bryan McPhail, BSD-3-Clause).
`ifdef MAME_RULES
// MAME runs the game on a V20, so this is for the comparison
function automatic [15:0] v30_table(input [7:0] op);
	case (op)
	8'h60: v30_table = {6'd67, 6'd0, 4'd0};
	8'h61: v30_table = {6'd75, 6'd0, 4'd0};
	8'h62: v30_table = {6'd20, 6'd0, 4'd0};
	8'h6A: v30_table = {6'd11, 6'd0, 4'd0};
	8'h84: v30_table = {6'd2, 6'd8, 4'd0};
	8'h86: v30_table = {6'd3, 6'd13, 4'd0};
	8'h87: v30_table = {6'd3, 6'd21, 4'd0};
	8'h88: v30_table = {6'd2, 6'd7, 4'd0};
	8'h89: v30_table = {6'd2, 6'd11, 4'd0};
	8'h8F: v30_table = {6'd21, 6'd0, 4'd0};
	8'hA1: v30_table = {6'd14, 6'd0, 4'd0};
	8'hC3: v30_table = {6'd19, 6'd0, 4'd0};
	8'hC6: v30_table = {6'd4, 6'd7, 4'd0};
	8'hC7: v30_table = {6'd4, 6'd11, 4'd0};
	8'hC8: v30_table = {6'd23, 6'd0, 4'd0};
	8'hCA: v30_table = {6'd32, 6'd0, 4'd0};
	8'hCE: v30_table = {6'd52, 6'd0, 4'd0};
	8'hCF: v30_table = {6'd51, 6'd0, 4'd0};
	8'hD0: v30_table = {6'd6, 6'd10, 4'd0};
	8'hD1: v30_table = {6'd6, 6'd18, 4'd0};
	8'hEA: v30_table = {6'd27, 6'd0, 4'd0};
	8'h80, 8'h82: v30_table = {6'd4, 6'd14, 4'd0};
	8'h81, 8'h83: v30_table = {6'd4, 6'd22, 4'd0};
	8'h85, 8'h8C: v30_table = {6'd2, 6'd12, 4'd0};
	8'h9A, 8'hCB: v30_table = {6'd29, 6'd0, 4'd0};
	8'hA3, 8'hE5: v30_table = {6'd13, 6'd0, 4'd0};
	8'hC0, 8'hD2: v30_table = {6'd7, 6'd12, 4'd0};
	8'hC1, 8'hD3: v30_table = {6'd7, 6'd20, 4'd0};
	8'hC2, 8'hE8: v30_table = {6'd24, 6'd0, 4'd0};
	8'hC4, 8'hC5: v30_table = {6'd26, 6'd0, 4'd0};
	8'hCC, 8'hCD: v30_table = {6'd50, 6'd0, 4'd0};
	8'hD4, 8'hE9: v30_table = {6'd15, 6'd0, 4'd0};
	8'h37, 8'h3F, 8'hD5: v30_table = {6'd7, 6'd0, 4'd0};
	8'hA2, 8'hD7, 8'hE4: v30_table = {6'd9, 6'd0, 4'd0};
	8'hC9, 8'hE6, 8'hEC, 8'hEE: v30_table = {6'd8, 6'd0, 4'd0};
	8'h9B, 8'hE0, 8'hE1, 8'hE2, 8'hE3: v30_table = {6'd5, 6'd0, 4'd0};
	8'h01, 8'h09, 8'h11, 8'h19, 8'h21, 8'h29, 8'h31: v30_table = {6'd2, 6'd22, 4'd0};
	8'h00, 8'h08, 8'h10, 8'h18, 8'h20, 8'h28, 8'h30, 8'hFE: v30_table = {6'd2, 6'd14, 4'd0};
	8'h02, 8'h0A, 8'h12, 8'h1A, 8'h22, 8'h2A, 8'h32, 8'h38, 8'h3A, 8'h8A: v30_table = {6'd2, 6'd9, 4'd0};
	8'h03, 8'h0B, 8'h13, 8'h1B, 8'h23, 8'h2B, 8'h33, 8'h39, 8'h3B, 8'h8B, 8'h8E: v30_table = {6'd2, 6'd13, 4'd0};
	8'h63, 8'h66, 8'h67, 8'hA0, 8'hD9, 8'hDA, 8'hDB, 8'hDC, 8'hDD, 8'hDE, 8'hDF, 8'hF1: v30_table = {6'd10, 6'd0, 4'd0};
	8'h27, 8'h2F, 8'h90, 8'h91, 8'h92, 8'h93, 8'h94, 8'h95, 8'h96, 8'h97, 8'h9E, 8'h9F, 8'hD6: v30_table = {6'd3, 6'd0, 4'd0};
	8'h0F, 8'h6C, 8'h6D, 8'h6E, 8'h6F, 8'hA4, 8'hA5, 8'hA6, 8'hA7, 8'hAA, 8'hAB, 8'hAC, 8'hAD, 8'hAE, 8'hAF: v30_table = {6'd0, 6'd0, 4'd0};
	8'h06, 8'h07, 8'h0E, 8'h16, 8'h17, 8'h1E, 8'h1F, 8'h50, 8'h51, 8'h52, 8'h53, 8'h54, 8'h55, 8'h56, 8'h57, 8'h58, 8'h59, 8'h5A, 8'h5B, 8'h5C, 8'h5D, 8'h5E, 8'h5F, 8'h68, 8'h9C, 8'h9D, 8'hE7, 8'hEB, 8'hED, 8'hEF: v30_table = {6'd12, 6'd0, 4'd0};
	8'h26, 8'h2E, 8'h36, 8'h3E, 8'h40, 8'h41, 8'h42, 8'h43, 8'h44, 8'h45, 8'h46, 8'h47, 8'h48, 8'h49, 8'h4A, 8'h4B, 8'h4C, 8'h4D, 8'h4E, 8'h4F, 8'h64, 8'h65, 8'h69, 8'h6B, 8'h98, 8'hD8, 8'hF0, 8'hF2, 8'hF3, 8'hF4, 8'hF5, 8'hF6, 8'hF7, 8'hF8, 8'hF9, 8'hFA, 8'hFB, 8'hFC, 8'hFD, 8'hFF: v30_table = {6'd2, 6'd0, 4'd0};
	default: v30_table = {6'd4, 6'd0, 4'd0};
	endcase
endfunction
`else
function automatic [15:0] v30_table(input [7:0] op);
	case (op)
	8'h60: v30_table = {6'd35, 6'd0, 4'd0};
	8'h61: v30_table = {6'd43, 6'd0, 4'd0};
	8'h62: v30_table = {6'd20, 6'd0, 4'd0};
	8'h6A: v30_table = {6'd7, 6'd0, 4'd4};
	8'h84: v30_table = {6'd2, 6'd8, 4'd0};
	8'h86: v30_table = {6'd3, 6'd15, 4'd0};
	8'h87: v30_table = {6'd3, 6'd13, 4'd8};
	8'h88: v30_table = {6'd2, 6'd7, 4'd0};
	8'h89: v30_table = {6'd2, 6'd7, 4'd4};
	8'h8F: v30_table = {6'd21, 6'd0, 4'd0};
	8'h9A: v30_table = {6'd21, 6'd0, 4'd8};
	8'hA1: v30_table = {6'd10, 6'd0, 4'd4};
	8'hC3: v30_table = {6'd19, 6'd0, 4'd0};
	8'hC6: v30_table = {6'd4, 6'd7, 4'd0};
	8'hC7: v30_table = {6'd4, 6'd11, 4'd0};
	8'hC8: v30_table = {6'd23, 6'd0, 4'd0};
	8'hCA: v30_table = {6'd32, 6'd0, 4'd0};
	8'hCB: v30_table = {6'd29, 6'd0, 4'd0};
	8'hCE: v30_table = {6'd52, 6'd0, 4'd0};
	8'hCF: v30_table = {6'd39, 6'd0, 4'd0};
	8'hEA: v30_table = {6'd27, 6'd0, 4'd0};
	8'hEB: v30_table = {6'd12, 6'd0, 4'd0};
	8'h80, 8'h82: v30_table = {6'd4, 6'd14, 4'd0};
	8'h81, 8'h83: v30_table = {6'd4, 6'd14, 4'd8};
	8'h85, 8'h8C: v30_table = {6'd2, 6'd8, 4'd4};
	8'hA3, 8'hE5: v30_table = {6'd9, 6'd0, 4'd4};
	8'hC2, 8'hE8: v30_table = {6'd24, 6'd0, 4'd0};
	8'hC4, 8'hC5: v30_table = {6'd18, 6'd0, 4'd8};
	8'hCC, 8'hCD: v30_table = {6'd50, 6'd0, 4'd0};
	8'hD0, 8'hD1: v30_table = {6'd6, 6'd10, 4'd0};
	8'hD4, 8'hE9: v30_table = {6'd15, 6'd0, 4'd0};
	8'h37, 8'h3F, 8'hD5: v30_table = {6'd7, 6'd0, 4'd0};
	8'hA2, 8'hD7, 8'hE4: v30_table = {6'd9, 6'd0, 4'd0};
	8'h68, 8'hE7, 8'hED, 8'hEF: v30_table = {6'd8, 6'd0, 4'd4};
	8'hC0, 8'hC1, 8'hD2, 8'hD3: v30_table = {6'd7, 6'd12, 4'd0};
	8'h9B, 8'hE0, 8'hE1, 8'hE2, 8'hE3: v30_table = {6'd5, 6'd0, 4'd0};
	8'h01, 8'h09, 8'h11, 8'h19, 8'h21, 8'h29, 8'h31: v30_table = {6'd2, 6'd14, 4'd8};
	8'h00, 8'h08, 8'h10, 8'h18, 8'h20, 8'h28, 8'h30, 8'hFE: v30_table = {6'd2, 6'd14, 4'd0};
	8'h02, 8'h0A, 8'h12, 8'h1A, 8'h22, 8'h2A, 8'h32, 8'h38, 8'h3A, 8'h8A: v30_table = {6'd2, 6'd9, 4'd0};
	8'h03, 8'h0B, 8'h13, 8'h1B, 8'h23, 8'h2B, 8'h33, 8'h39, 8'h3B, 8'h8B, 8'h8E: v30_table = {6'd2, 6'd9, 4'd4};
	8'h63, 8'h66, 8'h67, 8'hA0, 8'hD9, 8'hDA, 8'hDB, 8'hDC, 8'hDD, 8'hDE, 8'hDF, 8'hF1: v30_table = {6'd10, 6'd0, 4'd0};
	8'h27, 8'h2F, 8'h90, 8'h91, 8'h92, 8'h93, 8'h94, 8'h95, 8'h96, 8'h97, 8'h9E, 8'h9F, 8'hD6: v30_table = {6'd3, 6'd0, 4'd0};
	8'h0F, 8'h6C, 8'h6D, 8'h6E, 8'h6F, 8'hA4, 8'hA5, 8'hA6, 8'hA7, 8'hAA, 8'hAB, 8'hAC, 8'hAD, 8'hAE, 8'hAF: v30_table = {6'd0, 6'd0, 4'd0};
	8'h06, 8'h07, 8'h0E, 8'h16, 8'h17, 8'h1E, 8'h1F, 8'h50, 8'h51, 8'h52, 8'h53, 8'h54, 8'h55, 8'h56, 8'h57, 8'h58, 8'h59, 8'h5A, 8'h5B, 8'h5C, 8'h5D, 8'h5E, 8'h5F, 8'h9C, 8'h9D, 8'hC9, 8'hE6, 8'hEC, 8'hEE: v30_table = {6'd8, 6'd0, 4'd0};
	8'h26, 8'h2E, 8'h36, 8'h3E, 8'h40, 8'h41, 8'h42, 8'h43, 8'h44, 8'h45, 8'h46, 8'h47, 8'h48, 8'h49, 8'h4A, 8'h4B, 8'h4C, 8'h4D, 8'h4E, 8'h4F, 8'h64, 8'h65, 8'h69, 8'h6B, 8'h98, 8'hD8, 8'hF0, 8'hF2, 8'hF3, 8'hF4, 8'hF5, 8'hF6, 8'hF7, 8'hF8, 8'hF9, 8'hFA, 8'hFB, 8'hFC, 8'hFD, 8'hFF: v30_table = {6'd2, 6'd0, 4'd0};
	default: v30_table = {6'd4, 6'd0, 4'd0};
	endcase
endfunction
`endif
