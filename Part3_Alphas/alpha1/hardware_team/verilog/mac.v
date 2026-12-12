// Created by prof. Mingu Kang @VVIP Lab in UCSD ECE department
// Please do not spread this code without permission 
module mac (out, a, b, c);

parameter bw = 4;
parameter psum_bw = 16;

output signed [psum_bw-1:0] out;
input signed  [bw-1:0] a;  // activation
input signed  [bw-1:0] b;  // weight
input signed  [psum_bw-1:0] c;


wire signed [2*bw:0] product;
wire signed [psum_bw-1:0] psum;
wire signed [bw:0]   a_pad;

wire a_zero;
wire b_zero;
wire skip_mac;
wire signed [bw:0] a_isolated;
wire signed [bw-1:0] b_isolated;

assign a_zero = (a == {bw{1'b0}});
assign b_zero = (b == {bw{1'b0}});
assign skip_mac = a_zero | b_zero;

assign a_pad = {1'b0, a}; // force to be unsigned number
assign a_isolated = skip_mac ? {(bw+1){1'b0}} : a_pad;
assign b_isolated = skip_mac ? {bw{1'b0}} : b;
assign product = a_isolated * b_isolated;

assign psum = product + c;
assign out = skip_mac ? c : psum;

endmodule
