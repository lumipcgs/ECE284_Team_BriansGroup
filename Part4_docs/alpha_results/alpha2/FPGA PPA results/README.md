# Alpha 2 (MAC pipelining) - FPGA PPA results
Quartus Prime 20.1 Lite, Cyclone IV GX EP4CGX150DF31I7AD, 10 ns clock, 20% toggle-rate power (same flow as the baseline).

| Design | LE | Registers | Fmax (MHz) | Core dyn. (mW) | Total (mW) |
|---|---|---|---|---|---|
| Baseline | 17,149 | 12,098 | 111.26 | 350.51 | 702.56 |
| Alpha2 | 18,150 | 13,635 | 121.29 (+9.0%) | 363.50 | 715.20 |

Files: Alpha2_PPA.pdf, area/timing/power screenshots, raw Quartus fit/sta/pow summaries.
