// Special function unit: one accumulator per column, optional ReLU on the output
module sfu (clk, reset, acc, relu, in, out);

  parameter psum_bw = 16;
  parameter col = 8;

  input  clk, reset;
  input  acc;                       // add "in" to the accumulators
  input  relu;                      // 1: out = max(acc, 0)
  input  [psum_bw*col-1:0] in;
  output [psum_bw*col-1:0] out;

  reg signed [psum_bw-1:0] acc_q [col-1:0];

  genvar i;
  
  generate
  for (i=0; i<col; i=i+1) begin : col_num
    always @ (posedge clk) begin
      if (reset)
        acc_q[i] <= 0;
      else if (acc)
        acc_q[i] <= acc_q[i] + $signed(in[psum_bw*(i+1)-1:psum_bw*i]);
    end

    assign out[psum_bw*(i+1)-1:psum_bw*i] = (relu && acc_q[i][psum_bw-1]) ? {psum_bw{1'b0}} : acc_q[i];
  end
  endgenerate

endmodule
