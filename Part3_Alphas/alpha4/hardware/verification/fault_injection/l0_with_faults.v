// Created by prof. Mingu Kang @VVIP Lab in UCSD ECE department
// Please do not spread this code without permission
module l0 (clk, in, out, rd, wr, o_full, reset, o_ready);

  parameter row  = 8;
  parameter bw = 4;

  input  clk;
  input  wr;
  input  rd;
  input  reset;
  input  [row*bw-1:0] in;
  output [row*bw-1:0] out;
  output o_full;
  output o_ready;

  wire [row-1:0] empty;
  wire [row-1:0] full;
  reg [row-1:0] rd_en;

  genvar i;
`ifdef M_SHARE
  // mutant: lanes 2 and 3 share one storage output (as if the tool merged two lanes)
  wire [bw-1:0] lane_out [0:row-1];
  generate for (i=0;i<row;i=i+1) begin : mo
    assign out[bw*(i+1)-1:bw*i] = (i==3) ? lane_out[2] : lane_out[i];
  end endgenerate
`endif

  assign o_ready = ~(|full);
  assign o_full  = |full;


  for (i=0; i<row ; i=i+1) begin : row_num
      fifo_depth64 #(.bw(bw)) fifo_instance (
	 .rd_clk(clk),
	 .wr_clk(clk),
	 .rd(rd_en[i]),
	 .wr(wr),
         .o_empty(empty[i]),
         .o_full(full[i]),
	 .in(in[bw*(i+1)-1:bw*i]),
`ifdef M_SHARE
	 .out(lane_out[i]),
`else
	 .out(out[bw*(i+1)-1:bw*i]),
`endif
         .reset(reset));
  end


  always @ (posedge clk) begin
   if (reset) begin
      rd_en <= 8'b00000000;
   end
   else

      /////////////// version1: read all row at a time ////////////////
      // rd_en <= {row{rd}};
      ///////////////////////////////////////////////////////



      //////////////// version2: read 1 row at a time /////////////////
      rd_en <= {rd_en[row-2:0], rd};
      ///////////////////////////////////////////////////////
    end

endmodule
