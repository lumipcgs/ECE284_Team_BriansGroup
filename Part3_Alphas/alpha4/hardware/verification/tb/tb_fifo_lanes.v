// Directed + random lane-independence test for the Alpha 4 block-RAM FIFOs (L0 and OFIFO).
// Data is lane-tagged so that a lane swap, a shared address, a stuck bit or an
// off-by-one address is always visible (real VGG data is ~80% zeros and can hide these).
`timescale 1ns/1ps
module tb_fifo_lanes;
  reg clk = 0, reset = 1;
  always #0.5 clk = ~clk;

  // ---------------- L0 (8 lanes x 4 b, staggered read) ----------------
  reg  l0_wr = 0, l0_rd = 0;
  reg  [31:0] l0_in = 0;
  wire [31:0] l0_out;
  wire l0_full, l0_ready;
  l0 #(.row(8), .bw(4)) u_l0 (.clk(clk), .in(l0_in), .out(l0_out), .rd(l0_rd), .wr(l0_wr),
                              .o_full(l0_full), .reset(reset), .o_ready(l0_ready));

  // ---------------- OFIFO (8 lanes x 16 b, per-lane write, shared pop) ----------------
  reg  [7:0] of_wr = 0; reg of_rd = 0;
  reg  [127:0] of_in = 0;
  wire [127:0] of_out;
  wire of_full, of_ready, of_valid;
  ofifo #(.col(8), .bw(16)) u_of (.clk(clk), .in(of_in), .out(of_out), .rd(of_rd), .wr(of_wr),
                                  .o_full(of_full), .reset(reset), .o_ready(of_ready), .o_valid(of_valid));

  genvar g;
  generate for (g = 0; g < 8; g = g + 1) begin : sb_l0
    fifo_scoreboard #(.BW(4), .NAME("L0"), .LANE(g)) sb (.clk(clk), .reset(reset),
      .wr(u_l0.row_num[g].fifo_instance.wr), .rd(u_l0.row_num[g].fifo_instance.rd),
      .full(u_l0.row_num[g].fifo_instance.o_full), .empty(u_l0.row_num[g].fifo_instance.o_empty),
      .din(u_l0.row_num[g].fifo_instance.in), .dout(l0_out[4*g +: 4]));
  end endgenerate
  generate for (g = 0; g < 8; g = g + 1) begin : sb_of
    fifo_scoreboard #(.BW(16), .NAME("OFIFO"), .LANE(g)) sb (.clk(clk), .reset(reset),
      .wr(u_of.col_num[g].fifo_instance.wr), .rd(u_of.col_num[g].fifo_instance.rd),
      .full(u_of.col_num[g].fifo_instance.o_full), .empty(u_of.col_num[g].fifo_instance.o_empty),
      .din(u_of.col_num[g].fifo_instance.in), .dout(of_out[16*g +: 16]));
  end endgenerate

  // o_valid must be high exactly one cycle after every accepted 8-lane pop
  reg pop_d = 0; integer valid_err = 0;
  always @(posedge clk) begin
    if (!reset && of_valid !== pop_d) valid_err = valid_err + 1;
    pop_d <= u_of.pop;
  end

  integer i, k, seq, cyc, n_full_seen_l0, n_full_seen_of, n_wrap_l0, n_wrap_of;
  integer seed = 284;
  integer dir_err = 0;

  task tick; begin @(negedge clk); end endtask

  initial begin
    n_full_seen_l0 = 0; n_full_seen_of = 0;
    repeat (3) tick; reset = 0; tick;

    // ===== Test 1: L0 fill to exactly 64 with lane-tagged data, then 2 extra writes (must be dropped) =====
    for (seq = 0; seq < 66; seq = seq + 1) begin
      l0_wr = 1;
      for (i = 0; i < 8; i = i + 1) l0_in[4*i +: 4] = (seq + 3*i) & 4'hF;   // every lane differs from its neighbours
      tick;
      if (seq == 63) begin @(posedge clk); #0.1; if (!l0_full) begin dir_err = dir_err + 1; $display("[T1] L0 not full after 64 writes"); end end
    end
    l0_wr = 0; tick;
    if (!l0_full) begin dir_err = dir_err + 1; $display("[T1] L0 full flag dropped"); end
    // read everything back with the staggered (row-by-row) read enable
    l0_rd = 1; repeat (64 + 8) tick; l0_rd = 0; repeat (3) tick;
    for (i = 0; i < 8; i = i + 1) if (!u_l0.empty[i]) begin dir_err = dir_err + 1; $display("[T1] L0 lane %0d not empty after 64 reads (overflow write was stored)", i); end
    $display("[T1] L0 fill-to-full / overflow-drop / drain: done");

    // ===== Test 2: OFIFO lanes written at different times (like the array's diagonal output) =====
    for (cyc = 0; cyc < 64 + 7; cyc = cyc + 1) begin
      for (i = 0; i < 8; i = i + 1) begin
        of_wr[i] = (cyc >= i) && (cyc - i < 64);                   // lane i starts i cycles later
        of_in[16*i +: 16] = {i[2:0], 1'b0, cyc[11:0] - i[11:0]};    // {lane id, sequence}
      end
      tick;
    end
    of_wr = 0; tick;
    if (!of_full) begin dir_err = dir_err + 1; $display("[T2] OFIFO not full after 64 writes per lane"); end
    // extra write on one lane while full must be dropped
    of_wr = 8'b0000_0100; of_in[16*2 +: 16] = 16'hDEAD; tick; of_wr = 0;
    of_rd = 1; repeat (66) tick; of_rd = 0; repeat (3) tick;
    if (sb_of[2].sb.n_rd != 64) begin dir_err = dir_err + 1; $display("[T2] OFIFO lane 2 popped %0d words", sb_of[2].sb.n_rd); end
    $display("[T2] OFIFO staggered-write / full / overflow-drop / aligned pop: done");

    // ===== Test 3: random traffic, simultaneous read+write, pointer wrap-around (many x 64 entries) =====
    for (cyc = 0; cyc < 20000; cyc = cyc + 1) begin
      l0_wr = ($random(seed) % 100 + 100) % 100 < 55;
      l0_rd = ($random(seed) % 100 + 100) % 100 < 50;
      l0_in = $random(seed);
      for (i = 0; i < 8; i = i + 1) of_wr[i] = ($random(seed) % 100 + 100) % 100 < 52;
      of_in = {$random(seed), $random(seed), $random(seed), $random(seed)};
      of_rd = ($random(seed) % 100 + 100) % 100 < 50;
      if (l0_full) n_full_seen_l0 = n_full_seen_l0 + 1;
      if (of_full) n_full_seen_of = n_full_seen_of + 1;
      tick;
    end
    l0_wr = 0; of_wr = 0; l0_rd = 1; of_rd = 1; repeat (80) tick; l0_rd = 0; of_rd = 0; repeat (3) tick;

    // ===== report =====
    $display("==================================================================");
    $display(" Lane       writes  reads  data_err flag_err  max_occ  ptr_wraps");
    for (k = 0; k < 1; k = k + 1) ;
    `define LROW(G,NM,K) $display(" %-5s %0d  %7d %6d %8d %8d %8d %9d", NM, K, G[K].sb.n_wr, G[K].sb.n_rd, G[K].sb.n_err, G[K].sb.n_flag_err, G[K].sb.max_occ, G[K].sb.n_wr/64);
    `LROW(sb_l0,"L0",0) `LROW(sb_l0,"L0",1) `LROW(sb_l0,"L0",2) `LROW(sb_l0,"L0",3)
    `LROW(sb_l0,"L0",4) `LROW(sb_l0,"L0",5) `LROW(sb_l0,"L0",6) `LROW(sb_l0,"L0",7)
    `LROW(sb_of,"OFIFO",0) `LROW(sb_of,"OFIFO",1) `LROW(sb_of,"OFIFO",2) `LROW(sb_of,"OFIFO",3)
    `LROW(sb_of,"OFIFO",4) `LROW(sb_of,"OFIFO",5) `LROW(sb_of,"OFIFO",6) `LROW(sb_of,"OFIFO",7)
    k = 0;
    for (i = 0; i < 8; i = i + 1) ;
    k = sb_l0[0].sb.n_err+sb_l0[1].sb.n_err+sb_l0[2].sb.n_err+sb_l0[3].sb.n_err+sb_l0[4].sb.n_err+sb_l0[5].sb.n_err+sb_l0[6].sb.n_err+sb_l0[7].sb.n_err
      + sb_of[0].sb.n_err+sb_of[1].sb.n_err+sb_of[2].sb.n_err+sb_of[3].sb.n_err+sb_of[4].sb.n_err+sb_of[5].sb.n_err+sb_of[6].sb.n_err+sb_of[7].sb.n_err
      + sb_l0[0].sb.n_flag_err+sb_l0[1].sb.n_flag_err+sb_l0[2].sb.n_flag_err+sb_l0[3].sb.n_flag_err+sb_l0[4].sb.n_flag_err+sb_l0[5].sb.n_flag_err+sb_l0[6].sb.n_flag_err+sb_l0[7].sb.n_flag_err
      + sb_of[0].sb.n_flag_err+sb_of[1].sb.n_flag_err+sb_of[2].sb.n_flag_err+sb_of[3].sb.n_flag_err+sb_of[4].sb.n_flag_err+sb_of[5].sb.n_flag_err+sb_of[6].sb.n_flag_err+sb_of[7].sb.n_flag_err;
    $display(" cycles with L0 full = %0d, cycles with OFIFO full = %0d (full condition exercised)", n_full_seen_l0, n_full_seen_of);
    $display(" directed-check errors = %0d, o_valid alignment errors = %0d, scoreboard errors = %0d", dir_err, valid_err, k);
    if (dir_err + valid_err + k == 0) $display(" LANE TEST RESULT: PASS (0 errors)"); else $display(" LANE TEST RESULT: FAIL");
    $finish;
  end
endmodule
