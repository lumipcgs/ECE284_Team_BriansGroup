# Alpha 4 (Block-RAM FIFO) - FPGA PPA results
Quartus Prime 20.1 Lite, Cyclone IV GX EP4CGX150DF31I7AD, 10 ns clock, 20% toggle-rate power (same flow as the baseline).

| Design | LE | Registers | Memory bits | Fmax (MHz) | Core dyn. (mW) | Total (mW) |
|---|---|---|---|---|---|---|
| Baseline | 17,149 | 12,098 | 0 | 111.26 | 350.51 | 702.56 |
| Alpha4 | 4,658 (-72.8%) | 2,338 (-80.7%) | 10,240 (M9K) | 125.41 (+12.7%) | 131.34 (-62.5%) | 482.09 (-31.4%) |

Files: Alpha4_PPA.pdf, area/timing/power screenshots, raw Quartus fit/sta/pow summaries.
Note: L0 also uses fifo_depth64 (synchronous block-RAM read), so the part1 testbench needs a 1-cycle realignment of the L0 read.
