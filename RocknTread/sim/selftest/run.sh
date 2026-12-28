#!/bin/bash
# Assembles the self test, makes synthetic ROMs and runs it on the board (30 s).
# Needs m68k-linux-gnu binutils and sim/build_board.sh to have been run.
cd "$(dirname "$0")"; mkdir -p ../roms/selftest; R=../roms/selftest
m68k-linux-gnu-as -m68000 -o $R/t.o t.s && m68k-linux-gnu-ld -Ttext=0 -o $R/t.elf $R/t.o 2>/dev/null; m68k-linux-gnu-objcopy -O binary $R/t.elf $R/prg.bin
python3 - $R <<'P'
import sys, random
r = sys.argv[1]; random.seed(1); w = lambda n, b: open(r + "/" + n, "wb").write(b)
p = open(r + "/prg.bin", "rb").read(); w("prg.bin", p + b"\xff" * (0x100000 - len(p)))
q = bytes(random.randrange(1, 256) for _ in range(1 << 17))
w("fg.bin", q * 8); w("bg.bin", q * 16); w("rot.bin", q * 16); w("spr.bin", q * 32); w("snd.bin", q * 256)
P
cp ../simcpu/*.mem $R/; cd $R && ../../obj_board/tb_board . 0 2 60 out 58
python3 - <<'P'
b = open("out/nv.bin", "rb").read(); w = [b[i] | b[i + 1] << 8 for i in range(0, 32, 2)]
print("result %04X, memory areas %d, interrupts 1:%d 2:%d 4:%d" % (w[8], w[6], w[1], w[3], w[5]), "PASS" if w[8] == 0x600d and w[6] == 8 else "FAIL")
P
