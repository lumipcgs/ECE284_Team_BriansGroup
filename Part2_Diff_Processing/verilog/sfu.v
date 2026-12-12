// Special function unit: one wide accumulator per column
//   acc   : acc += psum            (shift = 1: acc += psum * 16, for the high-nibble pass)
//   acc_y : acc += stored output   (Y0 for the delta frames)
//   relu  : out = max(acc, 0)
module sfu (clk, reset, acc, shift, acc_y, relu, in, in_y, out);

  parameter psum_bw = 16;
  parameter out_bw = 32;
  parameter col = 8;

  input  clk, reset;
  input  acc, shift, acc_y, relu;
  input  [psum_bw*col-1:0] in;
  input  [out_bw*col-1:0] in_y;
  output [out_bw*col-1:0] out;

  reg signed [out_bw-1:0] acc_q [col-1:0];

  genvar i;
  for (i=0; i<col; i=i+1) begin : col_num
    wire signed [out_bw-1:0] psum = $signed(in[psum_bw*(i+1)-1:psum_bw*i]);
    wire signed [out_bw-1:0] y    = $signed(in_y[out_bw*(i+1)-1:out_bw*i]);

    always @ (posedge clk) begin
      if (reset)
        acc_q[i] <= 0;
      else
        acc_q[i] <= acc_q[i] + (acc ? (shift ? psum <<< 4 : psum) : 0) + (acc_y ? y : 0);
    end

    assign out[out_bw*(i+1)-1:out_bw*i] = (relu && acc_q[i][out_bw-1]) ? {out_bw{1'b0}} : acc_q[i];
  end

endmodule
