# Baseline - FPGA PPA (Quartus Prime 20.1 Lite)
Device: Intel Cyclone IV GX EP4CGX150DF31I7AD. Constraint: 10 ns clock (corelet.sdc). Power: Power Analyzer, default 20% toggle rate (vectorless).
Every design (Baseline, Alpha1, Alpha2, Alpha4) was compiled with the same tool version and settings.
The original Baseline_PPA.pdf used Quartus 19.1 (113.02 MHz / 706.41 mW). We recompiled it on 20.1 so all designs compare fairly (difference < 2%).

| File | Content |
|---|---|
| Baseline_PPA_Quartus20.1.pdf | PPA table |
| Baseline area.png / _timing.jpg / _power.jpg | Fitter summary, Slow 1200mV 100C Fmax, Power Analyzer screenshots |
| Baseline_quartus_*_summary.txt | raw Quartus fit / sta / pow summary reports |
| PPA_all_designs.pdf | Baseline + Alpha 1/2/4 in one table |
| Alpha_PPA_comparison.pdf | same, with % change vs. baseline |
| Baseline_part1_tb.log | part1 testbench: No error detected, 2,188 cycles |

Result: LE 17,149 | Registers 12,098 | Fmax 111.26 MHz | Core dynamic 350.51 mW | Total 702.56 mW
