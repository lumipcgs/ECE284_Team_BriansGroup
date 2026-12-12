// Created by prof. Mingu Kang @VVIP Lab in UCSD ECE department
// Please do not spread this code without permission 
module fifo_depth64 (rd_clk, wr_clk, in, out, rd, wr, o_full, o_empty, reset);

  parameter bw = 4;
  parameter simd = 1;
  parameter lrf_depth = 1;

  input rd_clk;
  input wr_clk;
  input rd;
  input wr;
  input reset;
  output o_full;
  output o_empty;
  input [simd*bw-1:0] in;
  output [simd*bw-1:0] out;

  reg [6:0] rd_ptr = 7'b0000000;
  reg [6:0] wr_ptr = 7'b0000000;
  // Replace discrete storage registers and read MUXes with a memory array.
  // Keep 64 entries and the original FIFO data width.
  reg [simd*bw-1:0] mem [0:63];
  reg [simd*bw-1:0] out_q;

  wire empty;
  wire full;

  // Compare read and write pointers to detect empty and full states.
  // The extra pointer bit distinguishes a full FIFO from an empty FIFO.
  assign empty = (wr_ptr == rd_ptr);
  assign full = ((wr_ptr[5:0] == rd_ptr[5:0]) &&
                 (wr_ptr[6] != rd_ptr[6]));

  assign o_full = full;
  assign o_empty = empty;
  assign out = out_q;

  // Write data into memory only when the FIFO is not full.
  // Advance the write pointer only after an accepted write.
  always @(posedge wr_clk) begin
    if (reset)
      wr_ptr <= 7'b0000000;
    `ifdef M_NOFULL
    else if (wr) begin                          // mutant: write accepted even when full
`else
    else if (wr && !full) begin
`endif
      `ifdef M_STUCK
      mem[wr_ptr[5:0]] <= in & ~{{(simd*bw-1){1'b0}},1'b1};   // mutant: storage bit 0 stuck at 0
`else
      mem[wr_ptr[5:0]] <= in;
`endif
      wr_ptr <= wr_ptr + 7'd1;
    end
  end

  // Use synchronous memory reads instead of a combinational MUX tree.
  // Register output data and advance the pointer after a valid read.
  always @(posedge rd_clk) begin
    if (reset)
      rd_ptr <= 7'b0000000;
    else if (rd && !empty) begin
      `ifdef M_ADDR_OFF
      out_q <= mem[rd_ptr[5:0] + 6'd1];          // mutant: read address off by one
`else
      out_q <= mem[rd_ptr[5:0]];
`endif
      rd_ptr <= rd_ptr + 7'd1;
    end
  end

endmodule
