#!/usr/bin/env python3
"""mcode_v.py T80_MCode.vhd T80pa.v : simulation only. GHDL turns the instruction table of the T80 into 14000 lines of
gates, which is slow. This writes the table as Verilog case statements in their place. eq/ checks that both are equal."""
import re, sys
s = open(sys.argv[1], encoding='latin1').read(); net = open(sys.argv[2]).read()
s = re.sub(r'--[^\n]*', '', s); b = s[s.index('process (IR'):]; b = b[b.index('begin') + 5:b.rindex('end process')].lower()
b = re.sub(r'to_bitvector\(ir\(5 downto 3\)\)', 'ir(5 downto 3)', b); b = b.replace('irb := to_bitvector(ir);', '').replace('irb', 'ir').replace('dpair', 'dpair')
b = re.sub(r'to_integer\(unsigned\((\w+(?:\([^)]*\))?)\)\)', r'\1', b)
b = re.sub(r'(\w+)\((\d) downto (\d)\)', r'\1[\2:\3]', b); b = re.sub(r'\b(ir|f|set_bus[ab]_to|incdec_16|alu_op)\((\d)\)', r'\1[\2]', b)
b = re.sub(r"'([01])'", r"1'b\1", b); b = re.sub(r'"([01]+)"', lambda m: f"{len(m[1])}'b{m[1]}", b)
b = re.sub(r'\bf\(flag_(\w)\)', lambda m: f"f[{'cnpxhyzs'.index(m[1])}]", b)
out = []; i = 0; first = []
for tok in re.finditer(r'case\s+(.*?)\s+is\b|end\s+case\s*;|when\s+(.*?)\s*=>|elsif\s+(.*?)\s+then|if\s+(.*?)\s+then|end\s+if\s*;|else\b|null\s*;|([\w\[\]:]+)\s*(?:<=|:=)\s*(.*?);', b, re.S):
    gap = b[i:tok.start()].strip(); assert not gap, gap; i = tok.end(); t = tok[0]
    ex = lambda e: re.sub(r'\s+', ' ', re.sub(r'\bmode\b', '0', e).replace('/=', '!=').replace(' and ', ' && ').replace(' or ', ' || '))
    cond = lambda e: re.sub(r'(?<![!<>=])=(?!=)', '==', ex(e))
    if t.startswith('case'): out.append(f'case ({tok[1]})'); first.append(True)
    elif re.match(r'end\s+case', t): out.append('end endcase'); first.pop()
    elif t.startswith('when'):
        l = 'default' if tok[2].strip() == 'others' else ', '.join(x.strip() for x in tok[2].split('|')); out.append(('' if first[-1] else 'end ') + l + ': begin'); first[-1] = False
    elif t.startswith('elsif'): out.append(f'end else if ({cond(tok[3])}) begin')
    elif t.startswith('if'): out.append(f'if ({cond(tok[4])}) begin')
    elif re.match(r'end\s+if', t): out.append('end')
    elif t.startswith('else'): out.append('end else begin')
    elif t.startswith('null'): pass
    else:
        e = ex(tok[6]).strip()
        if '&' in e.replace('&&', ''): e = '{' + ', '.join(x.strip() for x in e.split('&')) + '}'
        out.append(f'{tok[5]} = {e};')
i = net.index('module t80_mcode_'); j = net.index('endmodule', i); old = net[i:j + 9]; head = old[:old.index(');') + 2]
name = re.match(r'module (\w+)', head)[1]; head = re.sub(r'\boutput (\[\d:0\] )?', lambda m: 'output reg ' + (m[1] or ''), head)
new = head + '''
localparam [2:0] anone = 3'b111, abc = 3'b000, ade = 3'b001, axy = 3'b010, aioa = 3'b100, asp = 3'b101, azi = 3'b110;
function is_cc_true(input [7:0] f, input [2:0] cc); reg b; begin
	case (cc[2:1]) 0: b = f[6]; 1: b = f[0]; 2: b = f[2]; default: b = f[7]; endcase
	is_cc_true = (b == cc[0]); end endfunction
reg [2:0] ddd, sss; reg [1:0] dpair;
always @* begin
''' + '\n'.join(out) + '\nend\nendmodule'
if len(sys.argv) > 3:                                        # the two tables, for the check
    open(sys.argv[3], 'w').write(old.replace(name, 'mcode_old', 1) + '\n' + new.replace(name, 'mcode_new', 1) + '\n')
open(sys.argv[2], 'w').write(net[:i] + new + net[j + 9:])
