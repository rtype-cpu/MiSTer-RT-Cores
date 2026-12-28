// made by tools/sndconst.py from the values of the parts
function [15:0] bg_inc(input [3:0] n); case (n) 4'd0: bg_inc = 16'd13179; 4'd1: bg_inc = 16'd12539; 4'd2: bg_inc = 16'd11817; 4'd3: bg_inc = 16'd11177; 4'd4: bg_inc = 16'd10270; 4'd5: bg_inc = 16'd9629; 4'd6: bg_inc = 16'd8908; 4'd7: bg_inc = 16'd8268; 4'd8: bg_inc = 16'd6778; 4'd9: bg_inc = 16'd6138; 4'd10: bg_inc = 16'd5416; 4'd11: bg_inc = 16'd4776; 4'd12: bg_inc = 16'd3869; 4'd13: bg_inc = 16'd3229; 4'd14: bg_inc = 16'd2507; 4'd15: bg_inc = 16'd1867; endcase endfunction
localparam signed [24:0] BG_TOP = 25'sd3495253;
localparam signed [24:0] BG_BOT = 25'sd1747627;
localparam signed [17:0] CV_GAIN = 18'sd93424;
localparam signed [24:0] CV_OFS = 25'sd1115506;
localparam signed [20:0] V0_UP = 21'sd960;
localparam signed [20:0] V0_DN = 21'sd1160;
localparam signed [20:0] V1_UP = 21'sd1272;
localparam signed [20:0] V1_DN = 21'sd1656;
localparam signed [20:0] V2_UP = 21'sd1704;
localparam signed [20:0] V2_DN = 21'sd2480;
localparam signed [24:0] V_5 = 25'sd5242880;
localparam signed [24:0] BG_ON = 25'sd1572864;
localparam signed [17:0] BG_LP = 18'sd2032;
// volume 0: 0.4459 0.6689 0.0000 V, background 0.7213
localparam signed [17:0] TA0 = 18'sd2435;
localparam signed [17:0] TC0 = 18'sd3652;
localparam signed [17:0] TD0 = 18'sd0;
localparam signed [17:0] TB0 = 18'sd94544;
// volume 1: 0.3260 1.5647 0.0000 V, background 0.5273
localparam signed [17:0] TA1 = 18'sd1780;
localparam signed [17:0] TC1 = 18'sd8545;
localparam signed [17:0] TD1 = 18'sd0;
localparam signed [17:0] TB1 = 18'sd69118;
// volume 2: 0.3581 0.5371 0.7878 V, background 0.5793
localparam signed [17:0] TA2 = 18'sd1955;
localparam signed [17:0] TC2 = 18'sd2933;
localparam signed [17:0] TD2 = 18'sd4302;
localparam signed [17:0] TB2 = 18'sd75924;
// volume 3: 0.2764 1.3268 0.6081 V, background 0.4472
localparam signed [17:0] TA3 = 18'sd1509;
localparam signed [17:0] TC3 = 18'sd7246;
localparam signed [17:0] TD3 = 18'sd3321;
localparam signed [17:0] TB3 = 18'sd58609;
localparam signed [24:0] HIT_V = 25'sd3460301;
localparam signed [17:0] HIT_K = 18'sd231;
localparam signed [17:0] BP_D = 18'sd2321;
localparam signed [17:0] BP_W = 18'sd504;
localparam signed [17:0] BP_G = 18'sd1818;
localparam signed [24:0] BP_LO = -25'sd2097152;
localparam signed [24:0] BP_HI = 25'sd1572864;
localparam signed [17:0] F_RC = 18'sd845;
localparam signed [24:0] F_4V = 25'sd4194304;
localparam signed [24:0] F_NOISE = 25'sd756350;
localparam signed [17:0] F_MIX = 18'sd107436;
localparam signed [20:0] F_UP = 21'sd16928;
localparam signed [20:0] F_DN = 21'sd24536;
localparam signed [24:0] F_QTR = 25'sd262144;
localparam signed [17:0] F_CAP = 18'sd874;
localparam signed [17:0] M_T = 18'sd17040;
localparam signed [17:0] M_H = 18'sd65838;
localparam signed [17:0] M_F = 18'sd39503;
localparam signed [17:0] M_FC = 18'sd32880;
localparam signed [17:0] M_AC = 18'sd8736;
