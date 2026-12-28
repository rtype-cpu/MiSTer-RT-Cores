#!/bin/bash
cd "$(dirname "$0")"; verilator --lint-only -Wall -Wno-fatal -Wno-DECLFILENAME -Wno-UNUSEDSIGNAL -Wno-PINCONNECTEMPTY --top-module tb_top tb_top.sv ../rtl/*.sv 2>&1 | grep -E '^%' | sed 's/:[0-9]*:/:/2' | head -50
