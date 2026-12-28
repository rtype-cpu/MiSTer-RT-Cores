#!/bin/sh
# all 2^25 inputs of the instruction table: GHDL's gates against the case statements
cd "$(dirname "$0")/obj/cpu" || exit 1
P=$(sed -n '/module mcode_old/,/);/p' two.v | grep output | sed 's/.*output *//; s/[,);]//g'); O=""; W=0
{ echo "module eq(input [24:0] i, output [80:0] a, b);"; for m in old new; do v=a; [ $m = new ] && v=b; L=""; C=""
	echo "$P" | while read -r l; do :; done
	for n in $(echo "$P" | sed 's/.*\] *//'); do r=$(echo "$P" | grep -w "$n" | grep -o '\[[0-9]*:0\]'); echo "wire $r ${v}_$n;"; L="$L, .$n(${v}_$n)"; C="$C, ${v}_$n"; done
	echo "mcode_$m u_$m(.ir(i[7:0]), .iset(i[9:8]), .mcycle(i[12:10]), .f(i[20:13]), .nmicycle(i[21]), .intcycle(i[22]), .xy_state(i[24:23])$L); assign $v = {${C#,}};"; done; echo endmodule; } > eq.v
cat > eq.cpp <<'C'
#include "Veq.h"
#include <cstdio>
int main() { Veq t; long bad = 0; for (long i = 0; i < 1L << 25; i++) { t.i = i; t.eval(); bool d = false; for (int k = 0; k < 3; k++) d |= t.a[k] != t.b[k]; if (d && bad++ < 5) printf("differs at %lx\n", i); } printf("%ld of 33554432 inputs differ\n", bad); }
C
verilator --cc --exe --build -j 2 -O3 -Wno-fatal -Wno-lint -Wno-style --top-module eq -Mdir eq -o eq -CFLAGS -O2 two.v eq.v eq.cpp > eq.log 2>&1 && ./eq/eq
