// Per-lane FIFO scoreboard (verification only, no RTL change).
// Watches one fifo_depth64 instance through hierarchical references:
//  - every accepted write (wr && !full) is pushed into a reference queue
//  - every accepted read  (rd && !empty) pops the expected word; the DUT output is
//    compared on the NEXT cycle (block-RAM FIFO has a registered read)
//  - o_full / o_empty are compared with the reference occupancy every cycle
//  - writes while full and reads while empty are counted (should be 0 in normal use)
module fifo_scoreboard #(parameter BW = 4, parameter [8*16-1:0] NAME = "fifo", parameter LANE = 0)
  (input clk, input reset, input wr, input rd, input full, input empty,
   input [BW-1:0] din, input [BW-1:0] dout);

  reg [BW-1:0] q [0:1023];
  integer head = 0, tail = 0, occ = 0;
  integer n_wr = 0, n_rd = 0, n_err = 0, n_flag_err = 0, n_wr_full = 0, n_rd_empty = 0, max_occ = 0;
  reg chk = 0; reg [BW-1:0] exp_q;

  always @(posedge clk) begin
    // 1) check the word popped in the previous cycle
    if (chk) begin
      if (dout !== exp_q) begin
        n_err = n_err + 1;
        if (n_err <= 5) $display("[SB] %0s lane %0d: read #%0d got %h expected %h at %0t", NAME, LANE, n_rd, dout, exp_q, $time);
      end
    end
    chk = 0;
    if (reset) begin
      head = 0; tail = 0; occ = 0;
    end else begin
      // 2) flag check against reference occupancy (sampled before this edge's update)
      if (full !== (occ == 64) || empty !== (occ == 0)) begin
        n_flag_err = n_flag_err + 1;
        if (n_flag_err <= 5) $display("[SB] %0s lane %0d: flag mismatch full=%b empty=%b occ=%0d at %0t", NAME, LANE, full, empty, occ, $time);
      end
      if (wr && full)  n_wr_full  = n_wr_full + 1;
      if (rd && empty) n_rd_empty = n_rd_empty + 1;
      // 3) read side (uses state before this edge's write, same as the RTL)
      if (rd && !empty) begin
        exp_q = q[head % 1024]; head = head + 1; occ = occ - 1; chk = 1; n_rd = n_rd + 1;
      end
      // 4) write side
      if (wr && !full) begin
        q[tail % 1024] = din; tail = tail + 1; occ = occ + 1; n_wr = n_wr + 1;
      end
      if (occ > max_occ) max_occ = occ;
    end
  end
endmodule
