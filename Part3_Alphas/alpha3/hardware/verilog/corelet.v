// corelet: L0 -> mac_array -> OFIFO, and SFU (everything except the SRAMs)
module corelet (clk, reset, inst, l0_in, ofifo_out, ofifo_valid, sfu_in, sfp_out);

  parameter bw = 4;
  parameter psum_bw = 16;
  parameter col = 8;
  parameter row = 8;

  input  clk, reset;
  input  [35:0] inst;
  input  [row*bw-1:0] l0_in;            // from activation/weight SRAM
  output [psum_bw*col-1:0] ofifo_out;   // to psum SRAM
  output ofifo_valid;
  input  [psum_bw*col-1:0] sfu_in;      // from psum SRAM
  output [psum_bw*col-1:0] sfp_out;

  wire [row*bw-1:0] l0_out;
  wire [psum_bw*col-1:0] array_out;
  wire [col-1:0] array_valid;
  wire l0_full, l0_ready, ofifo_full, ofifo_ready;

  l0 #(.row(row), .bw(bw)) l0_instance (
    .clk(clk),
    .reset(reset),
    .in(l0_in),
    .out(l0_out),
    .rd(inst[3]),
    .wr(inst[2]),
    .o_full(l0_full),
    .o_ready(l0_ready));

  mac_array #(.bw(bw), .psum_bw(psum_bw), .col(col), .row(row)) mac_array_instance (
    .clk(clk),
    .reset(reset),
    .out_s(array_out),
    .in_w(l0_out),
    .in_n({psum_bw*col{1'b0}}),
    .inst_w(inst[1:0]),
    .reload(inst[4]),
    .valid(array_valid));

  ofifo #(.col(col), .bw(psum_bw)) ofifo_instance (
    .clk(clk),
    .reset(reset),
    .in(array_out),
    .out(ofifo_out),
    .rd(inst[6]),
    .wr(array_valid),
    .o_full(ofifo_full),
    .o_ready(ofifo_ready),
    .o_valid(ofifo_valid));

  sfu #(.psum_bw(psum_bw), .col(col)) sfu_instance (
    .clk(clk),
    .reset(reset),
    .acc(inst[33]),
    .relu(inst[35]),
    .in(sfu_in),
    .out(sfp_out));

endmodule
