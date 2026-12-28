# SPK286 as used here

By Aitor Gomez Garcia, MIT licence (`LICENSE`), github.com/spark2k06/SPK286, commit f1e4089 (22 November 2026).
Used: the generated microcode and the "profiled" variant, which holds every instruction for the clocks of Intel's table.

Changed for this core:
- every register has the clock enable `ce`, so that a pause stops the processor at any clock;
- `spk286_instruction_schedule.sv`, `spk286_profiled.sv`: one clock for each byte of the instruction at the target of a
  jump ("m" in Intel's table).
- `spk286_prefetch_queue.sv`: a shift register in place of a ring, for speed on the chip; same behaviour at its ports.
