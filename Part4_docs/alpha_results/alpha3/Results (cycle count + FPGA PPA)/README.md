# Alpha 3 - Reset-free kernel switching: cycle count and FPGA PPA

## What changed (teammate's RTL + testbench)
- `mac_tile.v`: new `reload` input. One cycle of `reload` sets `load_ready_q <= 1` and clears `inst_q[0]`, which re-arms weight capture in every PE. Before Alpha 3, this required a global reset.
- `mac_row.v` / `mac_array.v`: pass `reload` to every tile (broadcast, no delay chain).
- `corelet.v`: `reload` is driven by `inst[4]`, the previously unused ififo_rd bit. L0, OFIFO and SFU keep their state.
- `core_tb.v`: between kernel positions, drives a 1-cycle `reload` instead of the 13-cycle reset. With `-DUSE_RESET` the original reset is used, so both runs share the same testbench. The tb also prints the kernel-switch cycle count.

## Cycle count (iverilog, part1 layer features[27], 9 kernel positions, 1 cycle = 1 ns)
| Metric | Baseline (reset) | Alpha 3 (weight_reload) | Change |
|---|---|---|---|
| Kernel-switch cycles / kernel position | 13 | 1 | -92.3% |
| Kernel-switch cycles / layer | 117 | 9 | -92.3% |
| Cycles / kernel position | 191 | 179 | -6.3% |
| Total cycles | 2,188 | 2,080 | -4.9% (-108) |
| Correctness | No error detected | No error detected | identical |

Kernel positions start at t = 50, 241, 432, ... in the reset run (191-cycle spacing) and at t = 50, 229, 408, ... in the reload run (179-cycle spacing).

## FPGA PPA (Quartus Prime 20.1 Lite, EP4CGX150DF31I7AD, 10 ns clock, 20% toggle-rate power)
| Design | LE | Comb. | Registers | Fmax (MHz) | Core dyn. (mW) | Total (mW) |
|---|---|---|---|---|---|---|
| Baseline | 17,149 | 12,063 | 12,098 | 111.26 | 350.51 | 702.56 |
| Alpha 3 | 17,126 (-0.1%) | 12,058 | 12,098 | 112.65 (+1.2%) | 344.41 (-1.7%) | 696.52 (-0.9%) |

Hardware cost is essentially zero: register count is unchanged, and the LE/Fmax/power differences are within normal place-and-route variation (about 1-2%). The benefit of Alpha 3 is latency, not area or power.

## Run
    iverilog -g2012 -o sim -c filelist && vvp sim                 # Alpha 3 (weight_reload)
    iverilog -g2012 -DUSE_RESET -o sim -c filelist && vvp sim     # original reset, same tb
(in a copy of part1 with Alpha 3's mac_tile/mac_row/mac_array/corelet.v and core_tb.v)

## Files
Alpha3_PPA.pdf, Alpha3 area.png, Alpha3_timing.jpg, Alpha3_power.jpg (same format as the other alphas); Alpha3_metrics.pdf/png (cycle table); PPA_all_designs.pdf/png (Baseline + Alpha 1/2/3/4); Alpha3_quartus_*_summary.txt; the two tb logs.
