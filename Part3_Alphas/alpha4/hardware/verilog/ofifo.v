// Created by prof. Mingu Kang @VVIP Lab in UCSD ECE department
// Please do not spread this code without permission
module ofifo (clk, in, out, rd, wr, o_full, reset, o_ready, o_valid);

  parameter col = 8;
  parameter bw = 4;

  input clk;
  input [col-1:0] wr;
  input rd;
  input reset;
  input [col*bw-1:0] in;
  output [col*bw-1:0] out;
  output o_full;
  output o_ready;
  output o_valid;

  wire [col-1:0] empty;
  wire [col-1:0] full;
  wire all_nonempty;
  wire pop;
  reg rd_en;
  reg data_valid_q;

  genvar i;

  // Keep the original ready and full aggregation across all lanes.
  // Pop only when the delayed read request finds every lane nonempty.
  assign o_ready = ~(|full);
  assign o_full = |full;
  assign all_nonempty = ~(|empty);
  assign pop = rd_en && all_nonempty;
  assign o_valid = data_valid_q;

  // Retain the eight independent FIFO lanes and their write enables.
  // Apply a shared pop to keep lane outputs aligned.
  generate
  for (i=0; i<col; i=i+1) begin : col_num
      fifo_depth64 #(.bw(bw)) fifo_instance (
         .rd_clk(clk),
         .wr_clk(clk),
         .rd(pop),
         .wr(wr[i]),
         .o_empty(empty[i]),
         .o_full(full[i]),
         .in(in[bw*(i+1)-1:bw*i]),
         .out(out[bw*(i+1)-1:bw*i]),
         .reset(reset));
  end
  endgenerate

  // Delay the read request and register the accepted-pop valid flag.
  // Align o_valid with data produced by synchronous FIFO reads.
  always @(posedge clk) begin
    if (reset) begin
      rd_en <= 1'b0;
      data_valid_q <= 1'b0;
    end
    else begin
      rd_en <= rd;
      data_valid_q <= pop;
    end
  end

endmodule
