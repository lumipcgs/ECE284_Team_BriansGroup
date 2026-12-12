# Alpha 4 (block-RAM FIFO): memory verification

## What the professor was most likely asking
Before Alpha 4, every FIFO entry was a set of flip-flops ("bit-to-bit registers") behind a 64:1 mux, so each lane obviously owned its own storage.
Alpha 4 replaces this with a `reg mem[0:63]` array that Quartus infers as M9K block RAM. The questions behind "how do you know the memory is really separated" are:
1. **Did synthesis really move the storage into RAM?** Or is it still flip-flops, or only partly mapped?
2. **Is every lane still an independent memory?** Block RAMs have one write port and one read port. Quartus is allowed to pack several small memories into one RAM or share address logic. L0 reads its 8 rows on different cycles (staggered `rd_en`), so a merged RAM with one address would break it.
3. **Does the RAM behave like the registers, bit for bit, in the real circuit?** The read is now registered (1-cycle latency), and read/write conflicts and full/empty behave differently in a RAM.

## Method (5 levels + fault injection)
| # | Level | What it shows |
|---|---|---|
| 1 | Fitter RAM Summary (synthesis) | 16 separate M9K blocks (8 L0 lanes of 64x4 and 8 OFIFO lanes of 64x16), each at its own physical location. 10,240 RAM bits = 8x64x4 + 8x64x16, which is exactly the FIFO storage. Registers 12,098 -> 2,338. |
| 2 | Fitted netlist structure (`corelet.vo`) | Each `cycloneiv_ram_block` is wired to its own lane's data bits, its own wr_ptr and its own rd_ptr (see gate_level/ram_netlist_table.txt). OFIFO: Quartus merged the 8 read pointers into one. They are provably identical because pop is shared, so this is legal; writes stay per lane. |
| 3 | Scoreboard on the real run (teammate's proposal A) | A per-lane reference queue on every L0 and OFIFO lane, checked at the module output port, plus a flag check and a write-while-full check. Runs during the real features[27] simulation. Also run with Alpha 3: with no reset between kernels the pointers wrap 6x (L0) and 5x (OFIFO). |
| 4 | Lane-tagged stress test (tb_fifo_lanes.v) | Real data is ~80% zeros, so many lanes hold the same value and a lane mix-up can go unseen. This test writes unique data per lane, fills to full, checks that overflow writes are dropped, staggers OFIFO lane writes like the array does, and runs 20,000 random read/write cycles with pointer wrap. |
| 5 | Gate-level simulation of the fitted netlist | The real Quartus netlist with Intel `cycloneiv_ram_block` models, the same testbench and the same golden outputs. |
| 6 | Fault injection | Breaks the memory on purpose to show that the checks above actually catch faults. |

## Results
- Levels 1-5: all **PASS**.
  - Scoreboard on real data: L0 3,168 / OFIFO 2,592 words checked, 0 errors.
  - Scoreboard with Alpha 3: 0 errors.
  - Lane-tagged stress test: 80,263 L0 and 81,176 OFIFO words checked; full reached on 5,249 / 2,735 cycles; 0 errors.
  - Gate-level simulation: 16/16 output maps matched, 0 psum errors.
- Fault injection (logs/6_fault_injection_summary.txt):

| Fault | Golden output check | Scoreboard (real data) | Lane-tagged test |
|---|---|---|---|
| Read address off by one | detected | detected | detected |
| Storage bit 0 stuck at 0 | detected | detected (L0) | detected |
| Lanes 2 and 3 share storage | detected | detected | detected |
| Write accepted while full | **missed** | **missed** | detected |
| Netlist: lane-3 RAM wired to lane-2 data (gate level) | detected (117 psum errors) | - | - |

Notes:
- The real workload never fills the FIFOs (max occupancy 36 of 64). Full/overflow behaviour can therefore only be proven with the directed test, which is why the teammate's monitor alone is not enough.
- With the stuck bit, OFIFO errors stay invisible on real data: L0 already zeroes bit 0 of every activation, so all psums come out even. This is another case where real data masks faults.
- L0 shares one `wr` across lanes, but each lane has its own `full`. If anyone writes while `o_full` is high, lanes can drift apart. This is visible in the random test, where lanes accepted 10,030 to 10,035 writes. The real controller never writes while full (0 events), but the rule "respect o_full" must be stated.
- Utilization: each 256-bit L0 lane occupies a whole 9,216-bit M9K (2.8%).

## Testbench changes for Alpha 4 (RTL untouched)
`core_tb_alpha4.v` adds `-DSYNC_L0`:
- load/execute are delayed by one cycle, because L0 data arrives one cycle after l0_rd.
- The psum SRAM write is delayed by one cycle, because OFIFO data arrives one cycle after the pop.

The result is 2,197 cycles (+9 vs baseline). `-DSB` adds the scoreboards (sb_bind.vh + fifo_scoreboard.v).

## How to run (from a copy of part1 with Alpha 4's fifo_depth64.v / ofifo.v)
    iverilog -g2012 -DSYNC_L0 -DSB -o sim -c filelist   # add ./fifo_scoreboard.v to filelist
    vvp sim
    iverilog -g2012 -o lane tb_fifo_lanes.v fifo_scoreboard.v fifo_depth64.v ofifo.v l0.v && vvp lane
    # fault injection: use fault_injection/*_with_faults.v and add -DM_ADDR_OFF / -DM_STUCK / -DM_SHARE / -DM_NOFULL
    # gate level: python3 extract_atoms.py <quartus>/eda/sim_lib/cycloneiv_atoms.v mini_atoms.v
    #   core.v: instantiate corelet without parameters, then
    iverilog -g2012 -DSYNC_L0 -o gls core_tb_alpha4.v core.v sram_*.v Alpha4/simulation/modelsim/corelet.vo mini_atoms.v <sim_lib>/altera_primitives.v && vvp gls
