// Created by prof. Mingu Kang @VVIP Lab in UCSD ECE department
// Please do not spread this code without permission
//
// Alpha 1 (final, FPGA-optimized): MAC with zero-activation skip.
// Drop-in replacement for the baseline mac.v; use together with the mac_tile.v
// in this folder. The original Alpha 1 version is kept in verilog/.
//
// Why this version: the original Alpha 1 forced the multiplier operands to zero
// when a == 0. The baseline product is already zero in that case, so that change
// saved no switching and made the weight input toggle more. Here the operands
// come from registers in mac_tile that HOLD their last value on a zero activation,
// so the multiplier inputs do not change, and the skip flag bypasses the result.
module mac (out, a, b, c, skip);

parameter bw = 4;
parameter psum_bw = 16;

output signed [psum_bw-1:0] out;
input  signed [bw-1:0] a;       // activation operand, held during zero activations
input  signed [bw-1:0] b;       // stationary weight
input  signed [psum_bw-1:0] c;  // incoming partial sum
input  skip;                    // 1: current activation is zero

wire signed [2*bw:0]    product;
wire signed [psum_bw-1:0] psum;
wire signed [bw:0]      a_pad;

assign a_pad   = {1'b0, a};     // activation is unsigned, extend with a 0 sign bit
assign product = a_pad * b;     // inputs are held on zeros, so this does not switch
assign psum    = product + c;

// Zero activation: a * b = 0, so the correct result is just the incoming psum.
assign out     = skip ? c : psum;

endmodule
