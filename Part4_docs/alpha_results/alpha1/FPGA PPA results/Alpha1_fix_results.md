# Alpha 1 fix attempts - PPA results (Quartus Prime 20.1 Lite, EP4CGX150DF31I7AD, 10 ns clock)

Power (activity-based): gate-level simulation of the part1 layer (real activations, 80% zeros) -> VCD -> Power Analyzer, confidence High.
Power (vectorless): default 20% toggle rate, for reference only (cannot see data-dependent gating).

| Design | LE | Comb. | Registers | Fmax (MHz) | Core dynamic, activity (mW) | Total, activity (mW) | Core dynamic, vectorless (mW) |
|---|---|---|---|---|---|---|---|
| Baseline | 17,149 | 12,063 | 12,098 | 111.26 | 120.97 | 338.48 | 350.51 |
| Alpha1 (team: zero operands) | 18,404 | 13,287 | 12,098 | 100.88 | 132.10 | 350.43 | 368.55 |
| Alpha1b (hold operand reg + psum bypass) | 17,754 | 12,521 | 12,386 | 109.87 | 124.87 | 340.92 | 360.91 |
| Alpha1d (hold a_q + 1-bit flag + product gating) | 17,958 | 12,817 | 12,162 | 109.59 | 126.68 | 344.44 | 362.20 |

Baseline core dynamic breakdown (activity): clock network 65.2 mW, registers 32.8 mW, combinational 21.1 mW; whole mac_array 21.1 mW.
Verdict: no Alpha 1 variant improves area, Fmax or power over the baseline on this FPGA.
