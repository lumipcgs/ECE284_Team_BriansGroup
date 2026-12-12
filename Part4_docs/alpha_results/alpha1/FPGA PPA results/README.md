# Alpha 1 (Zero-activation gating) - FPGA PPA results
Same flow as the baseline: Quartus Prime 20.1 Lite, Cyclone IV GX EP4CGX150DF31I7AD, 10 ns clock, 20% toggle-rate power.

Final version = **Alpha1b** (code in `1b/`): hold the last non-zero activation in a register (a_m), and use a zero flag (z_q) that forwards the incoming psum (out = c).
The original version fed zeros into the multiplier. Alpha1b had the best PPA of the variants we tried.

| Design | LE | Registers | Fmax (MHz) | Core dyn. (mW) | Total (mW) |
|---|---|---|---|---|---|
| Baseline | 17,149 | 12,098 | 111.26 | 350.51 | 702.56 |
| Alpha1 original (zero operands) | 18,404 | 12,098 | 100.88 | 368.55 | 720.41 |
| **Alpha1b (final)** | 17,754 | 12,386 | 109.87 | 360.91 | 712.58 |

Activity-based power uses a gate-level simulation of the part1 layer (real activations, ~80% zeros) to produce a VCD for the Power Analyzer, with confidence High. Core dynamic power: Baseline 120.97 mW, Alpha1 original 132.10 mW, Alpha1b 124.87 mW.

Conclusion: on this FPGA, dynamic power is dominated by the clock network (~54%) and registers (~27%), and combinational logic is only ~17%. The extra gating registers cost more power than the gated logic saves. In RTL simulation, multiplier toggles drop 46.8%, but no Alpha 1 variant beats the baseline in FPGA PPA.

| File | Content |
|---|---|
| Alpha1_PPA.pdf + area/timing/power screenshots | Alpha1b (final) PPA |
| Alpha1_FPGA_analysis.pdf | activity-based power analysis (why gating does not help on FPGA) |
| Alpha1_fix_results.md | all variants tried (1b, 1d), activity vs. vectorless power |
| Alpha1b_final_quartus_*_summary.txt / Alpha1_original_quartus_*_summary.txt | raw Quartus reports |
| Alpha1b_part1_tb.log | part1 testbench with Alpha1b mac.v/mac_tile.v: No error detected |
