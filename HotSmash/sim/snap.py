"""snap.py <board.sv> <tb.cpp> <out dir> : simulation with a second picture circuit that sees the memory as it was when the
picture began (as MAME draws it). The pictures of the first go to <prefix>.raw/.idx as always, those of the second to <prefix>u.raw/.idx
Hot Smash: what MAME gives us for picture n has the tiles and sprites of picture n - 1 and the colours of picture n, so the second circuit does the same."""
import sys, re, os
b, t, o = sys.argv[1:4]; s = open(b).read(); c = open(t).read(); os.makedirs(o, exist_ok=True); hs = 'hotsmash' in b
i = s.index('////////////////////   PICTURE   ////////////////////'); j = s.index('endmodule', i); v = s[s.index('video', i + 60) if 0 else re.search(r'^video ', s[i:], re.M).start() + i:j].rstrip()
v = re.sub(r'(#\(AS_MAME\) )?video\n', lambda m: (m.group(1) or '') + 'video_s\n', v, 1)
if hs:
    v = v.replace('.flip(ctl[5])', '.flip(ctl_s[5])').replace('.mem_wr(wr_one & in_ram)', ".mem_wr(1'b0)").replace('.pal_wr(iow_one & io_pal & ~a[9])', ".pal_wr(1'b0)")
    v = re.sub(r'\.vbl_start\(\w+\), \.in_vbl\(\w+\)', '.vbl_start(), .in_vbl()', v); extra = ''
else:
    v = re.sub(r'ctl\[', 'ctl_s[', v).replace('.vram_a(vram_a), .vram_d(vram_d)', '.vram_a(va_s), .vram_d(vd_s)').replace('.h(h), .v(v), .vbl_start(vbl_start), .vbl_end(vbl_end)', '.h(), .v(), .vbl_start(), .vbl_end()')
    extra = "wire [10:0] va_s; wire [15:0] vd_s;\ndpram #(11) vs0(.clk(clk), .a_addr(11'd0), .a_din(8'd0), .a_we(1'b0), .a_dout(), .b_addr(va_s), .b_dout(vd_s[15:8]));\ndpram #(11) vs1(.clk(clk), .a_addr(11'd0), .a_din(8'd0), .a_we(1'b0), .a_dout(), .b_addr(va_s), .b_dout(vd_s[7:0]));\n"
v = re.sub(r'\.rgb\(rgb\).*', '.rgb(rgb_s), .hblank(hb_s), .vblank(vb_s), .hsync(), .vsync()', v)
s = s[:j] + 'reg [7:0] ctl_s = 0; wire [23:0] rgb_s; wire hb_s, vb_s;\n' + extra + v + '\n\n' + s[j:]
open(o + '/board.sv', 'w').write(s)
def rep(a, b):
    global c
    assert c.count(a) == 1, (a, c.count(a)); c = c.replace(a, b)
rep('bytes img, last;', 'bytes img, last, img2, last2, sn, sp; long pics2 = 0; int sctl = 0, sctl2 = 0; FILE *ix2 = fopen((p + "u.idx").c_str(), "w"), *rw2 = fopen((p + "u.raw").c_str(), "wb");')
rep('if (pic) { if (fr > first + 1 &&', 'if (pic) { img2.resize(256 * 224 * 4); if (img2 != last2) { fwrite(img2.data(), 1, img2.size(), rw2); last2 = img2; pics2++; } img2.clear(); fprintf(ix2, "%ld\\n", pics2 - 1); }\n' +
 ('if (sp.size()) { B(ctl_s) = sctl2; for (int i = 0; i < 0x400; i++) { B(video_s__DOT__tile_code__DOT__mem)[i] = sp[0x800 + i]; B(video_s__DOT__tile_attr__DOT__mem)[i] = sp[0xc00 + i]; } for (int i = 0; i < 64; i++) { B(video_s__DOT__spr0__DOT__mem)[i] = sp[4 * i]; B(video_s__DOT__spr1__DOT__mem)[i] = sp[4 * i + 1]; B(video_s__DOT__spr2__DOT__mem)[i] = sp[4 * i + 2]; B(video_s__DOT__spr3__DOT__mem)[i] = sp[4 * i + 3]; } memcpy(&B(video_s__DOT__palette__DOT__mem)[0], &sn[0x2000], 0x200); }\n' if hs else
  'if (sn.size()) { B(ctl_s) = sctl; for (int i = 0; i < 0x800; i++) { B(vs0__DOT__mem)[i] = sn[0x800 + 2 * i]; B(vs1__DOT__mem)[i] = sn[0x801 + 2 * i]; } }\n') + 'if (pic) { if (fr > first + 1 &&')
rep('fprintf(lg, "%ld frame', 'sp = sn; sn = ram; sctl2 = sctl; sctl = B(ctl); fprintf(lg, "%ld frame')
rep('img.push_back(0); }', 'img.push_back(0); }\nif (!B(hb_s) && !B(vb_s)) { unsigned q = B(rgb_s); img2.push_back(q); img2.push_back(q >> 8); img2.push_back(q >> 16); img2.push_back(0); }')
rep('fclose(ix);', 'fclose(ix); fclose(ix2); fclose(rw2);')
open(o + '/tb.cpp', 'w').write(c)
w = open(os.path.dirname(t) + '/tb.vlt').read(); n = 'hotsmash_board' if hs else 'arkanoid_board'
w = w.replace('lint_off', ''.join(f'public_flat_rw -module "{n}" -var "{x}"\n' for x in ('ctl_s', 'rgb_s', 'hb_s', 'vb_s') + (('ctl',) if hs else ())) + 'lint_off')
open(o + '/tb.vlt', 'w').write(w)
