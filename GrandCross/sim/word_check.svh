// Simulation (WORDCHECK): every program word the 68000 keeps is compared with
// the ROM image, prog.hex in the run's directory (16-bit words). It takes the
// data at every phase of a read until the read ends, so a reset in the middle
// of a read leaves an unfinished word: those are counted apart.
logic [15:0] wc_rom [0:1048575]; initial $readmemh("prog.hex", wc_rom);
logic wc_have = 0; logic [23:0] wc_a; logic [15:0] wc_w; int wc_n = 0, wc_bad = 0, wc_cut = 0;
always_ff @(posedge clk2x)
	if (rst2) begin
		if (wc_have) begin
			wc_cut <= wc_cut + 1;
			$display("read of %06x cut by a reset (read finished: %0d): %04x, the ROM has %04x", wc_a, done, wc_w, wc_rom[wc_a[20:1]]);
		end
		wc_have <= 0;
		if (phi2 && (cpu.excUnit.dataIo.xToIrc || cpu.excUnit.dataIo.xToDbin) && !asn && is_rom && rw && di != wc_rom[a[20:1]])
			$display("at %06x the 68000 looks at %04x with the reset on (read finished: %0d), the ROM has %04x", a, di, done, wc_rom[a[20:1]]);
	end else if (cpu.excUnit.dataIo.enT1) begin
		if (wc_have) begin
			wc_n <= wc_n + 1;
			if (wc_w != wc_rom[wc_a[20:1]]) begin
				wc_bad <= wc_bad + 1;
				if (wc_bad < 100) $display("wrong word at %06x: %04x, the ROM has %04x", wc_a, wc_w, wc_rom[wc_a[20:1]]);
			end
		end
		wc_have <= 0;
	end else if (phi2 && (cpu.excUnit.dataIo.xToIrc || cpu.excUnit.dataIo.xToDbin) && !asn && is_rom && rw) begin
		wc_have <= 1; wc_a <= a; wc_w <= di;
	end
final $display("program words %0d, wrong %0d, cut by a reset %0d", wc_n, wc_bad, wc_cut);
