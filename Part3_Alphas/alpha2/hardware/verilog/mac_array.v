// Created by prof. Mingu Kang @VVIP Lab in UCSD ECE department
// Please do not spread this code without permission 
module mac_array (clk, reset, out_s, in_w, in_n, inst_w, valid);

  parameter bw = 4;
  parameter psum_bw = 16;
  parameter col = 8;
  parameter row = 8;

  input  clk, reset;
  output [psum_bw*col-1:0] out_s;
  input  [row*bw-1:0] in_w; // inst[1]:execute, inst[0]: kernel loading
  input  [1:0] inst_w;
  input  [psum_bw*col-1:0] in_n;
  output [col-1:0] valid;


  reg    [2*row-1:0] inst_w_temp;
  wire   [psum_bw*col*(row+1)-1:0] temp;
  wire   [row*col-1:0] valid_temp;


  genvar i;
 
  assign out_s = temp[psum_bw*col*9-1:psum_bw*col*8];
  assign temp[psum_bw*col*1-1:psum_bw*col*0] = 0;
  assign valid = valid_temp[row*col-1:row*col-8];
  
  
  generate
  for (i=1; i < row+1 ; i=i+1) begin : row_num
      wire [bw-1:0] row_in_w;
      wire [1:0] row_inst_w;

      if (i == 1) begin
        assign row_in_w = in_w[bw*i-1:bw*(i-1)];
        assign row_inst_w = inst_w_temp[2*i-1:2*(i-1)];
      end
      else begin : row_skew
        reg [bw-1:0] in_w_pipe [0:i-2];
        reg [1:0] inst_w_pipe [0:i-2];
        integer k;

        always @(posedge clk) begin
          if (reset) begin
            for (k=0; k<i-1; k=k+1) begin
              in_w_pipe[k] <= 0;
              inst_w_pipe[k] <= 0;
            end
          end
          else begin
            in_w_pipe[0] <= in_w[bw*i-1:bw*(i-1)];
            inst_w_pipe[0] <= inst_w_temp[2*i-1:2*(i-1)];
            for (k=1; k<i-1; k=k+1) begin
              in_w_pipe[k] <= in_w_pipe[k-1];
              inst_w_pipe[k] <= inst_w_pipe[k-1];
            end
          end
        end
        assign row_in_w = in_w_pipe[i-2];
        assign row_inst_w = inst_w_pipe[i-2];
      end

      mac_row #(.bw(bw), .psum_bw(psum_bw)) mac_row_instance (
         .clk(clk),
         .reset(reset),
	 .in_w(row_in_w),
	 .inst_w(row_inst_w),
	 .in_n(temp[psum_bw*col*i-1:psum_bw*col*(i-1)]),
         .valid(valid_temp[col*i-1:col*(i-1)]),
	 .out_s(temp[psum_bw*col*(i+1)-1:psum_bw*col*(i)]));
  end
  endgenerate

  always @ (posedge clk) begin


    //valid <= valid_temp[row*col-1:row*col-8];
    inst_w_temp[1:0]   <= inst_w; 
    inst_w_temp[3:2]   <= inst_w_temp[1:0]; 
    inst_w_temp[5:4]   <= inst_w_temp[3:2]; 
    inst_w_temp[7:6]   <= inst_w_temp[5:4]; 
    inst_w_temp[9:8]   <= inst_w_temp[7:6]; 
    inst_w_temp[11:10] <= inst_w_temp[9:8]; 
    inst_w_temp[13:12] <= inst_w_temp[11:10]; 
    inst_w_temp[15:14] <= inst_w_temp[13:12]; 
  end



endmodule
