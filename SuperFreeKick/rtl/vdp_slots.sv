// Places in a line of 1368 clocks where the V9938 lets the processor or a command use its memory.
// Measured by the openMSX project (doc/internal/vdp-vram-timing). q is valid one clock after h
//
// q[0] SCREEN 5, sprites on   q[1] SCREEN 5, sprites off   q[2] characters
// q[3] sprites off: only 6 clocks after the place before    q[4] picture off
//
// SPDX-License-Identifier: GPL-3.0-or-later

module vdp_slots
(
	input             clk,
	input      [10:0] h,
	output reg  [4:0] q
);
reg [4:0] tab[0:1375];
integer i;
initial begin
	for (i = 0; i < 1376; i = i + 1) tab[i] = 5'd0;
	tab[0] = 16; tab[6] = 2; tab[8] = 16; tab[14] = 2; tab[16] = 16; tab[22] = 2; tab[24] = 16; tab[28] = 1; tab[30] = 2;
	tab[32] = 20; tab[38] = 2; tab[40] = 16; tab[46] = 2; tab[48] = 16; tab[54] = 2; tab[56] = 16; tab[62] = 2;
	tab[64] = 16; tab[70] = 2; tab[72] = 16; tab[78] = 2; tab[80] = 16; tab[86] = 2; tab[88] = 16; tab[92] = 1;
	tab[94] = 2; tab[96] = 20; tab[102] = 2; tab[104] = 16; tab[110] = 2; tab[112] = 16; tab[118] = 2; tab[120] = 16;
	tab[162] = 3; tab[164] = 16; tab[166] = 4; tab[170] = 3; tab[172] = 16; tab[174] = 4; tab[180] = 16; tab[182] = 2;
	tab[188] = 31; tab[196] = 16; tab[204] = 16; tab[212] = 16; tab[214] = 2; tab[220] = 31; tab[228] = 16; tab[236] = 16;
	tab[244] = 16; tab[246] = 2; tab[252] = 31; tab[260] = 16; tab[268] = 16; tab[276] = 16; tab[278] = 2; tab[292] = 16;
	tab[300] = 16; tab[308] = 16; tab[310] = 2; tab[316] = 31; tab[324] = 16; tab[332] = 16; tab[340] = 16; tab[342] = 2;
	tab[348] = 31; tab[356] = 16; tab[364] = 16; tab[372] = 16; tab[374] = 2; tab[380] = 31; tab[388] = 16; tab[396] = 16;
	tab[404] = 16; tab[406] = 2; tab[420] = 16; tab[428] = 16; tab[436] = 16; tab[438] = 2; tab[444] = 31; tab[452] = 16;
	tab[460] = 16; tab[468] = 16; tab[470] = 2; tab[476] = 31; tab[484] = 16; tab[492] = 16; tab[500] = 16; tab[502] = 2;
	tab[508] = 31; tab[516] = 16; tab[524] = 16; tab[532] = 16; tab[534] = 2; tab[548] = 16; tab[556] = 16; tab[564] = 16;
	tab[566] = 2; tab[572] = 31; tab[580] = 16; tab[588] = 16; tab[596] = 16; tab[598] = 2; tab[604] = 31; tab[612] = 16;
	tab[620] = 16; tab[628] = 16; tab[630] = 2; tab[636] = 31; tab[644] = 16; tab[652] = 16; tab[660] = 16; tab[662] = 2;
	tab[676] = 16; tab[684] = 16; tab[692] = 16; tab[694] = 2; tab[700] = 31; tab[708] = 16; tab[716] = 16; tab[724] = 16;
	tab[726] = 2; tab[732] = 31; tab[740] = 16; tab[748] = 16; tab[756] = 16; tab[758] = 2; tab[764] = 31; tab[772] = 16;
	tab[780] = 16; tab[788] = 16; tab[790] = 2; tab[804] = 16; tab[812] = 16; tab[820] = 16; tab[822] = 2; tab[828] = 31;
	tab[836] = 16; tab[844] = 16; tab[852] = 16; tab[854] = 2; tab[860] = 31; tab[868] = 16; tab[876] = 16; tab[884] = 16;
	tab[886] = 2; tab[892] = 31; tab[900] = 16; tab[908] = 16; tab[916] = 16; tab[918] = 2; tab[932] = 16; tab[940] = 16;
	tab[948] = 16; tab[950] = 2; tab[956] = 31; tab[964] = 16; tab[972] = 16; tab[980] = 16; tab[982] = 2; tab[988] = 31;
	tab[996] = 16; tab[1004] = 16; tab[1012] = 16; tab[1014] = 2; tab[1020] = 31; tab[1028] = 16; tab[1036] = 16;
	tab[1044] = 16; tab[1046] = 2; tab[1060] = 16; tab[1068] = 16; tab[1076] = 16; tab[1078] = 2; tab[1084] = 31;
	tab[1092] = 16; tab[1100] = 16; tab[1108] = 16; tab[1110] = 2; tab[1116] = 31; tab[1124] = 16; tab[1132] = 16;
	tab[1140] = 16; tab[1142] = 2; tab[1148] = 31; tab[1156] = 16; tab[1164] = 16; tab[1172] = 16; tab[1174] = 2;
	tab[1188] = 16; tab[1196] = 16; tab[1204] = 16; tab[1206] = 2; tab[1212] = 31; tab[1220] = 16; tab[1228] = 16;
	tab[1264] = 1; tab[1266] = 2; tab[1268] = 20; tab[1274] = 2; tab[1276] = 16; tab[1282] = 2; tab[1284] = 16;
	tab[1290] = 2; tab[1292] = 16; tab[1298] = 2; tab[1300] = 16; tab[1306] = 2; tab[1308] = 16; tab[1314] = 2;
	tab[1316] = 16; tab[1322] = 2; tab[1324] = 16; tab[1330] = 1; tab[1332] = 2; tab[1334] = 20; tab[1342] = 2;
	tab[1344] = 16; tab[1350] = 2; tab[1352] = 16; tab[1358] = 2; tab[1360] = 16; tab[1366] = 2;
end
always @(posedge clk) q <= tab[h];
endmodule
