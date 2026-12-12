// Created by prof. Mingu Kang @VVIP Lab in UCSD ECE department
// Please do not spread this code without permission 
module mac (out, a, b, c, clk, reset);

parameter bw = 4;
parameter psum_bw = 16;

output signed [psum_bw-1:0] out;
input signed  [bw-1:0] a;  // activation
input signed  [bw-1:0] b;  // weight
input signed  [psum_bw-1:0] c;
input clk;
input reset;


wire signed [2*bw:0] product;
wire signed [psum_bw-1:0] psum;
reg signed [2*bw:0] product_q;
reg signed [psum_bw-1:0] c_pipe_q;
wire signed [bw:0]   a_pad;

assign a_pad = {1'b0, a}; // force to be unsigned number
assign product = a_pad * b;

always @(posedge clk) begin
  if (reset) begin
    product_q <= 0;
    c_pipe_q <= 0;
  end
  else begin
    product_q <= product;
    c_pipe_q <= c;
  end
end

assign psum = product_q + c_pipe_q;
assign out = psum;

endmodule
