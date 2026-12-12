// Created by prof. Mingu Kang @VVIP Lab in UCSD ECE department
// Please do not spread this code without permission
//
// Alpha 1 (final, FPGA-optimized): mac_tile with zero-activation skip.
// Drop-in replacement for the baseline mac_tile.v; use with the mac.v in this
// folder.
//
// Changes from the baseline:
//   a_m  : 4-bit multiplier operand register, loaded only with non-zero
//          activations, so the multiplier input stays constant on zeros.
//   z_q  : 1-bit flag, set when the current activation is zero; tells the MAC
//          to bypass (out = c).
//   a_q  : unchanged, still forwards every activation to the east neighbor.
// Cost: 5 extra registers per PE (64 PEs). Measured on Cyclone IV GX: multiplier
// switching -47%, but the extra registers and bypass mux cost more than they
// save on an FPGA, where clock and register power dominate (see
// Alpha1_FPGA_analysis.pdf).
module mac_tile (clk, out_s, in_w, out_e, in_n, inst_w, inst_e, reset);

parameter bw = 4;
parameter psum_bw = 16;

output [psum_bw-1:0] out_s;
input  [bw-1:0] in_w;   // inst[1]: execute, inst[0]: kernel loading
output [bw-1:0] out_e;
input  [1:0] inst_w;
output [1:0] inst_e;
input  [psum_bw-1:0] in_n;
input  clk;
input  reset;

reg    [1:0] inst_q;
reg    [bw-1:0] a_q;          // activation forwarded east (every cycle)
reg    [bw-1:0] a_m;          // multiplier operand (non-zero activations only)
reg    z_q;                   // 1: current activation is zero -> skip
reg    [bw-1:0] b_q;          // stationary weight
reg    [psum_bw-1:0] c_q;     // incoming partial sum
reg    load_ready_q;
wire   [psum_bw-1:0] mac_out;

assign out_e  = a_q;
assign inst_e = inst_q;
assign out_s  = mac_out;

mac #(.bw(bw), .psum_bw(psum_bw)) mac_instance (
        .a(a_m),
        .b(b_q),
        .c(c_q),
        .skip(z_q),
        .out(mac_out)
);

always @ (posedge clk) begin
  if (reset) begin
    inst_q       <= 2'b00;
    load_ready_q <= 1'b1;
    a_q          <= 0;
    a_m          <= 0;
    z_q          <= 1'b1;     // nothing to compute after reset
    b_q          <= 0;
    c_q          <= 0;
  end
  else begin
    inst_q[1] <= inst_w[1];
    c_q       <= in_n;

    if (inst_w[0] | inst_w[1]) begin
      a_q <= in_w;                          // always forward the activation
      z_q <= (in_w == {bw{1'b0}});          // flag zero activations
      if (in_w != {bw{1'b0}})
        a_m <= in_w;                        // hold the operand on zeros
    end

    if (inst_w[0] & load_ready_q) begin     // capture this PE's weight once
      b_q          <= in_w;
      load_ready_q <= 1'b0;
    end

    if (load_ready_q == 1'b0)
      inst_q[0] <= inst_w[0];
  end
end

endmodule
