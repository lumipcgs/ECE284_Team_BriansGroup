# Alpha 5 - OFIFO read/write overlap
Idea: the original testbench reads the OFIFO only after the MAC execution of a kernel position (kij) finishes.
Alpha 5 drains the OFIFO into pmem while execution is still running.
There is no RTL change: the OFIFO already supports a read and a write in the same cycle, so only the testbench schedule changes (core_tb_alpha5.v).
Hardware PPA is therefore identical to the baseline.

## How to run
Replace `core_tb.v` in `Part2, Verilog and Tb/.../part1` (the part1 folder) with `core_tb_alpha5.v` (rename it to core_tb.v). Then run:
    iverilog -g2012 -o sim -c filelist && vvp sim

## Results (features[27], 8x8 array)
| Metric | Original | Alpha 5 |
|---|---|---|
| (A) Latency per kernel position (exec + readout) | 87 cycles | 55 cycles (-36.8%) |
| (B) Throughput | 0.414 rows/cycle | 0.655 rows/cycle (+58.2%) |
| (D) Peak OFIFO occupancy | 36 rows | 10 rows (-72.2%) |
| Min. OFIFO depth needed | 64 | 16 |
| Total cycles (whole layer) | 2,188 | 1,837 (-16.0%) |
| Correctness | No error detected | No error detected |

Note: the log reports 56 cycles and execute cycle 18 because it counts from 0. The table uses the same start point as the original, which gives 55 and 19.

| File | Content |
|---|---|
| core_tb_alpha5.v | Alpha 5 testbench |
| Alpha5_overlap.png/pdf | timeline: execution vs. OFIFO readout, original vs. Alpha 5 |
| Alpha5_metrics.png/pdf | metrics table above |
| Alpha5_tb.log / Baseline_tb_for_comparison.log | simulation outputs (1,837 vs 2,188 cycles, both pass) |
