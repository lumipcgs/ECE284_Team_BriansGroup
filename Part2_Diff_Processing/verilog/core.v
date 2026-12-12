// core: corelet + activation/weight SRAM (xmem) + psum SRAM (pmem) + output SRAM (ymem)
//
// inst[54:52] A_pmem[13:11]  (psum SRAM is 16K deep)
// inst[51:41] A_ymem
// inst[40]    WEN_ymem
// inst[39]    CEN_ymem
// inst[38]    acc_y    (SFU adds the ymem output, e.g. Y0)
// inst[37]    shift    (SFU adds psum * 16, high-nibble pass)
// inst[36]    mode     (0: unsigned activation, 1: signed activation)
// inst[35]    relu
// inst[34]    sfp_wr   (psum SRAM writes sfp_out instead of the OFIFO output)
// inst[33]    acc
// inst[32]    CEN_pmem
// inst[31]    WEN_pmem
// inst[30:20] A_pmem[10:0]
// inst[19]    CEN_xmem
// inst[18]    WEN_xmem
// inst[17:7]  A_xmem
// inst[6]     ofifo_rd
// inst[5]     ififo_wr (not used)
// inst[4]     ififo_rd (not used)
// inst[3]     l0_rd
// inst[2]     l0_wr
// inst[1]     execute
// inst[0]     load
module core (clk, inst, ofifo_valid, D_xmem, sfp_out, reset);

  parameter bw = 4;
  parameter psum_bw = 16;
  parameter out_bw = 32;
  parameter col = 8;
  parameter row = 8;

  input  clk, reset;
  input  [54:0] inst;
  input  [bw*row-1:0] D_xmem;
  output ofifo_valid;
  output [out_bw*col-1:0] sfp_out;

  wire [bw*row-1:0] xmem_q;
  wire [psum_bw*col-1:0] pmem_q, pmem_d, ofifo_out, sfp_out_low;
  wire [out_bw*col-1:0] ymem_q;

  genvar i;
  for (i=0; i<col; i=i+1) begin : col_num
    assign sfp_out_low[psum_bw*(i+1)-1:psum_bw*i] = sfp_out[out_bw*i+psum_bw-1:out_bw*i];
  end

  assign pmem_d = inst[34] ? sfp_out_low : ofifo_out;

  sram_32b_w2048 xmem_instance (
    .CLK(clk),
    .D(D_xmem),
    .Q(xmem_q),
    .CEN(inst[19]),
    .WEN(inst[18]),
    .A(inst[17:7]));

  sram_128b_w16384 pmem_instance (
    .CLK(clk),
    .D(pmem_d),
    .Q(pmem_q),
    .CEN(inst[32]),
    .WEN(inst[31]),
    .A({inst[54:52], inst[30:20]}));

  sram_256b_w2048 ymem_instance (
    .CLK(clk),
    .D(sfp_out),
    .Q(ymem_q),
    .CEN(inst[39]),
    .WEN(inst[40]),
    .A(inst[51:41]));

  corelet #(.bw(bw), .psum_bw(psum_bw), .out_bw(out_bw), .col(col), .row(row)) corelet_instance (
    .clk(clk),
    .reset(reset),
    .inst(inst),
    .l0_in(xmem_q),
    .ofifo_out(ofifo_out),
    .ofifo_valid(ofifo_valid),
    .sfu_in(pmem_q),
    .sfu_in_y(ymem_q),
    .sfp_out(sfp_out));

endmodule
