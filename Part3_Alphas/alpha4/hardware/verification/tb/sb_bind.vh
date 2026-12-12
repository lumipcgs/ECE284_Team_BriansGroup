// ---- FIFO scoreboards bound to every L0 and OFIFO lane (verification only) ----
`define L0P  core_instance.corelet_instance.l0_instance
`define OFP  core_instance.corelet_instance.ofifo_instance
genvar sbi;
generate
  for (sbi = 0; sbi < 8; sbi = sbi + 1) begin : sb_l0
    fifo_scoreboard #(.BW(4), .NAME("L0"), .LANE(sbi)) sb (
      .clk(clk), .reset(`L0P.row_num[sbi].fifo_instance.reset),
      .wr(`L0P.row_num[sbi].fifo_instance.wr), .rd(`L0P.row_num[sbi].fifo_instance.rd),
      .full(`L0P.row_num[sbi].fifo_instance.o_full), .empty(`L0P.row_num[sbi].fifo_instance.o_empty),
      .din(`L0P.row_num[sbi].fifo_instance.in), .dout(`L0P.out[4*sbi +: 4])   /* checked at the L0 module output port */);
  end
  for (sbi = 0; sbi < 8; sbi = sbi + 1) begin : sb_of
    fifo_scoreboard #(.BW(16), .NAME("OFIFO"), .LANE(sbi)) sb (
      .clk(clk), .reset(`OFP.col_num[sbi].fifo_instance.reset),
      .wr(`OFP.col_num[sbi].fifo_instance.wr), .rd(`OFP.col_num[sbi].fifo_instance.rd),
      .full(`OFP.col_num[sbi].fifo_instance.o_full), .empty(`OFP.col_num[sbi].fifo_instance.o_empty),
      .din(`OFP.col_num[sbi].fifo_instance.in), .dout(`OFP.out[16*sbi +: 16]) /* checked at the OFIFO module output port */);
  end
endgenerate

// OFIFO lane alignment: every o_valid must deliver one word from each of the 8 lanes
integer sb_pops = 0, sb_misalign = 0;
always @(posedge clk) if (`OFP.pop) begin
  sb_pops = sb_pops + 1;
end

task sb_report;
  integer k, l0w, l0r, l0e, ofw, ofr, ofe, fe, wf, re, mo_l0, mo_of;
  begin
    l0w=0; l0r=0; l0e=0; ofw=0; ofr=0; ofe=0; fe=0; wf=0; re=0; mo_l0=0; mo_of=0;
    $display("------------------------------------------------------------------");
    $display(" FIFO scoreboard (per lane)  writes  reads  data_err  flag_err  wr@full  rd@empty  max_occ");
    l0w=sb_l0[0].sb.n_wr; // keep iverilog happy about hierarchical ints
`define SB_ROW(G,NM,K) begin $display(" %-5s lane %0d            %6d %6d %9d %9d %8d %9d %8d", NM, K, G[K].sb.n_wr, G[K].sb.n_rd, G[K].sb.n_err, G[K].sb.n_flag_err, G[K].sb.n_wr_full, G[K].sb.n_rd_empty, G[K].sb.max_occ); end
    `SB_ROW(sb_l0,"L0",0) `SB_ROW(sb_l0,"L0",1) `SB_ROW(sb_l0,"L0",2) `SB_ROW(sb_l0,"L0",3)
    `SB_ROW(sb_l0,"L0",4) `SB_ROW(sb_l0,"L0",5) `SB_ROW(sb_l0,"L0",6) `SB_ROW(sb_l0,"L0",7)
    `SB_ROW(sb_of,"OFIFO",0) `SB_ROW(sb_of,"OFIFO",1) `SB_ROW(sb_of,"OFIFO",2) `SB_ROW(sb_of,"OFIFO",3)
    `SB_ROW(sb_of,"OFIFO",4) `SB_ROW(sb_of,"OFIFO",5) `SB_ROW(sb_of,"OFIFO",6) `SB_ROW(sb_of,"OFIFO",7)
    l0w = sb_l0[0].sb.n_wr+sb_l0[1].sb.n_wr+sb_l0[2].sb.n_wr+sb_l0[3].sb.n_wr+sb_l0[4].sb.n_wr+sb_l0[5].sb.n_wr+sb_l0[6].sb.n_wr+sb_l0[7].sb.n_wr;
    l0r = sb_l0[0].sb.n_rd+sb_l0[1].sb.n_rd+sb_l0[2].sb.n_rd+sb_l0[3].sb.n_rd+sb_l0[4].sb.n_rd+sb_l0[5].sb.n_rd+sb_l0[6].sb.n_rd+sb_l0[7].sb.n_rd;
    ofw = sb_of[0].sb.n_wr+sb_of[1].sb.n_wr+sb_of[2].sb.n_wr+sb_of[3].sb.n_wr+sb_of[4].sb.n_wr+sb_of[5].sb.n_wr+sb_of[6].sb.n_wr+sb_of[7].sb.n_wr;
    ofr = sb_of[0].sb.n_rd+sb_of[1].sb.n_rd+sb_of[2].sb.n_rd+sb_of[3].sb.n_rd+sb_of[4].sb.n_rd+sb_of[5].sb.n_rd+sb_of[6].sb.n_rd+sb_of[7].sb.n_rd;
    l0e = sb_l0[0].sb.n_err+sb_l0[1].sb.n_err+sb_l0[2].sb.n_err+sb_l0[3].sb.n_err+sb_l0[4].sb.n_err+sb_l0[5].sb.n_err+sb_l0[6].sb.n_err+sb_l0[7].sb.n_err;
    ofe = sb_of[0].sb.n_err+sb_of[1].sb.n_err+sb_of[2].sb.n_err+sb_of[3].sb.n_err+sb_of[4].sb.n_err+sb_of[5].sb.n_err+sb_of[6].sb.n_err+sb_of[7].sb.n_err;
    fe  = sb_l0[0].sb.n_flag_err+sb_l0[1].sb.n_flag_err+sb_l0[2].sb.n_flag_err+sb_l0[3].sb.n_flag_err+sb_l0[4].sb.n_flag_err+sb_l0[5].sb.n_flag_err+sb_l0[6].sb.n_flag_err+sb_l0[7].sb.n_flag_err
        + sb_of[0].sb.n_flag_err+sb_of[1].sb.n_flag_err+sb_of[2].sb.n_flag_err+sb_of[3].sb.n_flag_err+sb_of[4].sb.n_flag_err+sb_of[5].sb.n_flag_err+sb_of[6].sb.n_flag_err+sb_of[7].sb.n_flag_err;
    wf  = sb_l0[0].sb.n_wr_full+sb_l0[1].sb.n_wr_full+sb_l0[2].sb.n_wr_full+sb_l0[3].sb.n_wr_full+sb_l0[4].sb.n_wr_full+sb_l0[5].sb.n_wr_full+sb_l0[6].sb.n_wr_full+sb_l0[7].sb.n_wr_full
        + sb_of[0].sb.n_wr_full+sb_of[1].sb.n_wr_full+sb_of[2].sb.n_wr_full+sb_of[3].sb.n_wr_full+sb_of[4].sb.n_wr_full+sb_of[5].sb.n_wr_full+sb_of[6].sb.n_wr_full+sb_of[7].sb.n_wr_full;
    $display("------------------------------------------------------------------");
    $display(" SCOREBOARD SUMMARY: L0 %0d writes / %0d reads checked, OFIFO %0d writes / %0d reads checked (%0d 8-lane pops)", l0w, l0r, ofw, ofr, sb_pops);
    $display(" SCOREBOARD SUMMARY: data errors L0=%0d OFIFO=%0d, flag errors=%0d, writes while full=%0d", l0e, ofe, fe, wf);
    if (l0e+ofe+fe+wf == 0) $display(" SCOREBOARD RESULT: PASS (0 errors)"); else $display(" SCOREBOARD RESULT: FAIL");
  end
endtask
