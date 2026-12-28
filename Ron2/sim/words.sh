#!/bin/sh
# words.sh <rom image>
cd "$(dirname "$0")" && printf 'public_flat_rd -module "ron2_sound" -var "pos"\npublic_flat_rd -module "ron2_sound" -var "dbit"\n' > obj_words.add && sed '/^lint_off/d' tb.vlt | cat - obj_words.add > obj_words.vlt && verilator --cc --exe --build -j 2 -O3 -Wno-fatal -Wno-lint -Wno-style --x-initial 0 --top-module ron2_sound -GMUL=1 -Mdir obj_words -o tb obj_words.vlt ../rtl/ron2_sound.sv ../rtl/i8035.sv ../rtl/jt49/*.v ../rtl/dpram.sv tb_words.cpp > obj_words.log 2>&1 && obj_words/tb "$1"
