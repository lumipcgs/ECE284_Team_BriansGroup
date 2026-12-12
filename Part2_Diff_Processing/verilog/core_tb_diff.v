// Created by prof. Mingu Kang @VVIP Lab in UCSD ECE department
// Please do not spread this code without permission
//
// Part 2 testbench: differential processing of four video frames
//   default        : X0 in two nibble passes, then one pass for each dX1..dX3 (5 passes per kij)
//   -DCONVENTIONAL : every frame in two nibble passes (8 passes per kij, weights reloaded per frame)
`timescale 1ns/1ps

module core_tb;

parameter bw = 4;
parameter psum_bw = 16;
parameter out_bw = 32;
parameter len_kij = 9;
parameter len_onij = 256;     // 16 x 16 output pixels
parameter col = 8;
parameter row = 8;
parameter len_nij = 324;      // 18 x 18 padded input pixels
parameter chunk = 54;         // time steps per L0 / OFIFO batch (FIFO depth 64)
parameter w_base = 1920;      // xmem address of the weights
parameter pass_size = len_kij*len_nij;   // psum SRAM words per pass (2916)

reg clk = 0;
reg reset = 1;

wire [54:0] inst_q;

reg [bw*row-1:0] D_xmem_q = 0;
reg CEN_xmem = 1;
reg WEN_xmem = 1;
reg [10:0] A_xmem = 0;
reg CEN_xmem_q = 1;
reg WEN_xmem_q = 1;
reg [10:0] A_xmem_q = 0;
reg CEN_pmem = 1;
reg WEN_pmem = 1;
reg [13:0] A_pmem = 0;
reg CEN_pmem_q = 1;
reg WEN_pmem_q = 1;
reg [13:0] A_pmem_q = 0;
reg CEN_ymem = 1;
reg WEN_ymem = 1;
reg [10:0] A_ymem = 0;
reg CEN_ymem_q = 1;
reg WEN_ymem_q = 1;
reg [10:0] A_ymem_q = 0;
reg ofifo_rd_q = 0;
reg l0_rd_q = 0;
reg l0_wr_q = 0;
reg execute_q = 0;
reg load_q = 0;
reg acc_q = 0;
reg acc = 0;
reg shift_q = 0;
reg shift = 0;
reg acc_y_q = 0;
reg acc_y = 0;
reg mode_q = 0;
reg mode = 0;

reg [bw*row-1:0] D_xmem;
reg [out_bw*col-1:0] answer;

reg ofifo_rd;
reg l0_rd;
reg l0_wr;
reg execute;
reg load;
reg [8*30:1] file_name;
wire ofifo_valid;
wire [col*out_bw-1:0] sfp_out;

reg [11:0] acc_addr [0:len_onij*len_kij-1];

integer x_file, x_scan_file ; // file_handler
integer w_file, w_scan_file ; // file_handler
integer out_file, out_scan_file ; // file_handler
integer captured_data;
integer t, i, j, f, p, kij, onij;
integer error;
integer n_pass, n_wload, t_start, t_array, t_end, t_frame, n_match;

assign inst_q[54:52] = A_pmem_q[13:11];
assign inst_q[51:41] = A_ymem_q;
assign inst_q[40] = WEN_ymem_q;
assign inst_q[39] = CEN_ymem_q;
assign inst_q[38] = acc_y_q;
assign inst_q[37] = shift_q;
assign inst_q[36] = mode_q;
assign inst_q[35] = 1'b0;      // relu
assign inst_q[34] = 1'b0;      // sfp_wr
assign inst_q[33] = acc_q;
assign inst_q[32] = CEN_pmem_q;
assign inst_q[31] = WEN_pmem_q;
assign inst_q[30:20] = A_pmem_q[10:0];
assign inst_q[19]   = CEN_xmem_q;
assign inst_q[18]   = WEN_xmem_q;
assign inst_q[17:7] = A_xmem_q;
assign inst_q[6]   = ofifo_rd_q;
assign inst_q[5]   = 1'b0;     // ififo_wr
assign inst_q[4]   = 1'b0;     // ififo_rd
assign inst_q[3]   = l0_rd_q;
assign inst_q[2]   = l0_wr_q;
assign inst_q[1]   = execute_q;
assign inst_q[0]   = load_q;


core  #(.bw(bw), .col(col), .row(row)) core_instance (
	.clk(clk),
	.inst(inst_q),
	.ofifo_valid(ofifo_valid),
        .D_xmem(D_xmem_q),
        .sfp_out(sfp_out),
	.reset(reset));


task idle (input integer n);
  integer c;
  begin
    for (c=0; c<n; c=c+1) begin
      #0.5 clk = 1'b0;
      #0.5 clk = 1'b1;
    end
  end
endtask


task clear_sfu;
  begin
    #0.5 clk = 1'b0; reset = 1;
    #0.5 clk = 1'b1;
    #0.5 clk = 1'b0; reset = 0;
    #0.5 clk = 1'b1;
  end
endtask


task reset_core;
  begin
    #0.5 clk = 1'b0;   reset = 1;
    #0.5 clk = 1'b1;
    idle(10);
    #0.5 clk = 1'b0;   reset = 0;
    #0.5 clk = 1'b1;
    idle(1);
  end
endtask


// activation file (36 lines) -> xmem[base .. base+35]
task write_act (input [8*30:1] name, input integer base);
  begin
    x_file = $fopen(name, "r");
    x_scan_file = $fscanf(x_file,"%s", captured_data);
    x_scan_file = $fscanf(x_file,"%s", captured_data);
    x_scan_file = $fscanf(x_file,"%s", captured_data);
    for (t=0; t<len_nij; t=t+1) begin
      #0.5 clk = 1'b0;  x_scan_file = $fscanf(x_file,"%32b", D_xmem); WEN_xmem = 0; CEN_xmem = 0; A_xmem = base + t;
      #0.5 clk = 1'b1;
    end
    #0.5 clk = 1'b0;  WEN_xmem = 1;  CEN_xmem = 1; A_xmem = 0;
    #0.5 clk = 1'b1;
    $fclose(x_file);
  end
endtask


// weights of one kij: file -> xmem[1024..] -> L0 -> PEs
task load_weights (input integer k);
  begin
    case(k)
     0: file_name = "weight_itile0_otile0_kij0.txt";
     1: file_name = "weight_itile0_otile0_kij1.txt";
     2: file_name = "weight_itile0_otile0_kij2.txt";
     3: file_name = "weight_itile0_otile0_kij3.txt";
     4: file_name = "weight_itile0_otile0_kij4.txt";
     5: file_name = "weight_itile0_otile0_kij5.txt";
     6: file_name = "weight_itile0_otile0_kij6.txt";
     7: file_name = "weight_itile0_otile0_kij7.txt";
     8: file_name = "weight_itile0_otile0_kij8.txt";
    endcase
    w_file = $fopen(file_name, "r");
    w_scan_file = $fscanf(w_file,"%s", captured_data);
    w_scan_file = $fscanf(w_file,"%s", captured_data);
    w_scan_file = $fscanf(w_file,"%s", captured_data);

    /////// Kernel data writing to memory ///////
    for (t=0; t<col; t=t+1) begin
      #0.5 clk = 1'b0;  w_scan_file = $fscanf(w_file,"%32b", D_xmem); WEN_xmem = 0; CEN_xmem = 0; A_xmem = w_base + t;
      #0.5 clk = 1'b1;
    end
    #0.5 clk = 1'b0;  WEN_xmem = 1;  CEN_xmem = 1; A_xmem = 0;
    #0.5 clk = 1'b1;
    $fclose(w_file);

    /////// Kernel data writing to L0 ///////
    for (t=0; t<col+1; t=t+1) begin
      #0.5 clk = 1'b0;
        if (t<col) begin CEN_xmem = 0; WEN_xmem = 1; A_xmem = w_base + t; end
        else       begin CEN_xmem = 1; WEN_xmem = 1; end
        l0_wr = (t>0);
      #0.5 clk = 1'b1;
    end
    #0.5 clk = 1'b0;  l0_wr = 0; A_xmem = 0;
    #0.5 clk = 1'b1;

    /////// Kernel loading to PEs ///////
    for (t=0; t<2*col-1; t=t+1) begin
      #0.5 clk = 1'b0;  load = 1; l0_rd = 1;
      #0.5 clk = 1'b1;
    end
    #0.5 clk = 1'b0;  load = 0; l0_rd = 0;
    #0.5 clk = 1'b1;
    idle(10);
    n_wload = n_wload + 1;
  end
endtask


// one pass: xmem[abase..] -> L0 -> array (weights stay in the PEs) -> OFIFO -> pmem[pbase..]
// the len_nij time steps go through L0 and OFIFO in batches of "chunk"
task run_pass (input integer abase, input md, input integer pbase);
  integer c;
  begin
    #0.5 clk = 1'b0;  mode = md;
    #0.5 clk = 1'b1;

    for (c=0; c<len_nij; c=c+chunk) begin
      /////// Activation data writing to L0 ///////
      for (t=0; t<chunk+1; t=t+1) begin
        #0.5 clk = 1'b0;
          if (t<chunk) begin CEN_xmem = 0; WEN_xmem = 1; A_xmem = abase + c + t; end
          else         begin CEN_xmem = 1; WEN_xmem = 1; end
          l0_wr = (t>0);
        #0.5 clk = 1'b1;
      end
      #0.5 clk = 1'b0;  l0_wr = 0; A_xmem = 0;
      #0.5 clk = 1'b1;

      /////// Execution ///////
      for (t=0; t<chunk; t=t+1) begin
        #0.5 clk = 1'b0;  execute = 1; l0_rd = 1;
        #0.5 clk = 1'b1;
      end
      #0.5 clk = 1'b0;  execute = 0; l0_rd = 0;
      #0.5 clk = 1'b1;
      idle(row+col+4);

      //////// OFIFO READ ////////
      for (t=0; t<chunk+1; t=t+1) begin
        #0.5 clk = 1'b0;
          ofifo_rd = (t<chunk);
          if (t>0) begin CEN_pmem = 0; WEN_pmem = 0; A_pmem = pbase + c + t-1; end
        #0.5 clk = 1'b1;
      end
      #0.5 clk = 1'b0;  ofifo_rd = 0; CEN_pmem = 1; WEN_pmem = 1; A_pmem = 0;
      #0.5 clk = 1'b1;
    end
    n_pass = n_pass + 1;
  end
endtask


// SFU += the 9 psums of output pixel o, read from pmem[pbase + acc_addr] (sh = 1: psum * 16)
task accumulate (input integer o, input integer pbase, input sh);
  begin
    for (j=0; j<len_kij+1; j=j+1) begin
      #0.5 clk = 1'b0;
        if (j<len_kij) begin CEN_pmem = 0; WEN_pmem = 1; A_pmem = pbase + acc_addr[o*len_kij+j]; end
        else           begin CEN_pmem = 1; WEN_pmem = 1; end
        acc = (j>0); shift = sh;
      #0.5 clk = 1'b1;
    end
    #0.5 clk = 1'b0; acc = 0; shift = 0;
    #0.5 clk = 1'b1;
  end
endtask


// SFU += ymem[addr]
task add_y (input integer addr);
  begin
    #0.5 clk = 1'b0; CEN_ymem = 0; WEN_ymem = 1; A_ymem = addr;
    #0.5 clk = 1'b1;
    #0.5 clk = 1'b0; CEN_ymem = 1; acc_y = 1;
    #0.5 clk = 1'b1;
    #0.5 clk = 1'b0; acc_y = 0;
    #0.5 clk = 1'b1;
  end
endtask


// compare sfp_out with the next line of out_file, then store it to ymem[addr]
task check_and_store (input integer addr, input integer frame, input integer o);
  begin
    idle(1);
    out_scan_file = $fscanf(out_file,"%256b", answer);
    if (sfp_out == answer)
      n_match = n_match + 1;
    else begin
      $display("Y%0d %2d-th output pixel ERROR!!", frame, o+1);
      $display("sfpout: %h", sfp_out);
      $display("answer: %h", answer);
      error = error + 1;
    end
    #0.5 clk = 1'b0; CEN_ymem = 0; WEN_ymem = 0; A_ymem = addr;
    #0.5 clk = 1'b1;
    #0.5 clk = 1'b0; CEN_ymem = 1; WEN_ymem = 1; A_ymem = 0;
    #0.5 clk = 1'b1;
  end
endtask


task open_out (input integer k);
  begin
`ifdef CONVENTIONAL
    case(k)
     0: file_name = "yconv0.txt";
     1: file_name = "yconv1.txt";
     2: file_name = "yconv2.txt";
     3: file_name = "yconv3.txt";
    endcase
`else
    case(k)
     0: file_name = "y0.txt";
     1: file_name = "y1.txt";
     2: file_name = "y2.txt";
     3: file_name = "y3.txt";
    endcase
`endif
    out_file = $fopen(file_name, "r");
    out_scan_file = $fscanf(out_file,"%s", answer);
    out_scan_file = $fscanf(out_file,"%s", answer);
    out_scan_file = $fscanf(out_file,"%s", answer);
  end
endtask


initial begin

  D_xmem   = 0;
  ofifo_rd = 0;
  l0_rd    = 0;
  l0_wr    = 0;
  execute  = 0;
  load     = 0;
  error    = 0;
  n_pass   = 0;
  n_wload  = 0;
  n_match  = 0;

`ifdef DUMP
  $dumpfile("core_tb_diff.vcd");
  $dumpvars(0,core_tb);
`endif

  // psum SRAM addresses to accumulate for each output pixel
  out_file = $fopen("acc_address.txt", "r");
  out_scan_file = $fscanf(out_file,"%s", captured_data);
  out_scan_file = $fscanf(out_file,"%s", captured_data);
  out_scan_file = $fscanf(out_file,"%s", captured_data);
  for (i=0; i<len_onij*len_kij; i=i+1) out_scan_file = $fscanf(out_file,"%12b", acc_addr[i]);
  $fclose(out_file);

  reset_core;

`ifdef CONVENTIONAL
  //////// Conventional: every frame at 8 bits (high and low nibble pass) ////////
  t_start = $time;
  t_array = 0;

  for (f=0; f<4; f=f+1) begin
    case(f)
     0: begin write_act("act_x0_high.txt", 0); write_act("act_x0_low.txt", len_nij); end
     1: begin write_act("act_x1_high.txt", 0); write_act("act_x1_low.txt", len_nij); end
     2: begin write_act("act_x2_high.txt", 0); write_act("act_x2_low.txt", len_nij); end
     3: begin write_act("act_x3_high.txt", 0); write_act("act_x3_low.txt", len_nij); end
    endcase
    t_frame = $time;
    for (kij=0; kij<len_kij; kij=kij+1) begin
      reset_core;
      load_weights(kij);
      run_pass(0,       1'b0, 0*pass_size + kij*len_nij);
      run_pass(len_nij, 1'b0, 1*pass_size + kij*len_nij);
    end
    t_array = t_array + $time - t_frame;

    open_out(f);
    for (onij=0; onij<len_onij; onij=onij+1) begin
      clear_sfu;
      accumulate(onij, 0*pass_size, 1'b1);
      accumulate(onij, 1*pass_size, 1'b0);
      check_and_store(f*len_onij + onij, f, onij);
    end
    $fclose(out_file);
  end
  t_end = $time;
  $display("############ Conventional method ##############");

`else
  //////// Differential: X0 (2 passes), then dX1, dX2, dX3 (1 pass each) with W kept in the PEs ////////
  t_start = $time;
  write_act("act_x0_high.txt", 0*len_nij);
  write_act("act_x0_low.txt",  1*len_nij);
  write_act("act_dx1.txt",     2*len_nij);
  write_act("act_dx2.txt",     3*len_nij);
  write_act("act_dx3.txt",     4*len_nij);
  t_frame = $time;

  for (kij=0; kij<len_kij; kij=kij+1) begin
    reset_core;
    load_weights(kij);
    for (p=0; p<5; p=p+1)
      run_pass(p*len_nij, (p>=2), p*pass_size + kij*len_nij);   // signed activations for dX
  end
  t_array = $time - t_frame;

  // Y0 = 16 * (W x X0_high) + (W x X0_low)
  open_out(0);
  for (onij=0; onij<len_onij; onij=onij+1) begin
    clear_sfu;
    accumulate(onij, 0*pass_size, 1'b1);
    accumulate(onij, 1*pass_size, 1'b0);
    check_and_store(onij, 0, onij);
  end
  $fclose(out_file);

  // Yi = Y0 + W x dXi
  for (f=1; f<4; f=f+1) begin
    open_out(f);
    for (onij=0; onij<len_onij; onij=onij+1) begin
      clear_sfu;
      add_y(onij);
      accumulate(onij, (f+1)*pass_size, 1'b0);
      check_and_store(f*len_onij + onij, f, onij);
    end
    $fclose(out_file);
  end
  t_end = $time;
  $display("############ Differential method ##############");
`endif

  $display("output pixels matched: %0d / %0d", n_match, 4*len_onij);
  $display("array passes: %0d, weight loads: %0d", n_pass, n_wload);
  $display("cycles: array (weight load + passes) %0d, total (incl. activation load and SFU) %0d", t_array, t_end - t_start);

  if (error == 0) begin
  	$display("############ No error detected ##############");
  	$display("########### Project Completed !! ############");
  end
  else
  	$display("############ %0d errors detected ##############", error);

  idle(10);
  #10 $finish;

end

always @ (posedge clk) begin
   D_xmem_q   <= D_xmem;
   CEN_xmem_q <= CEN_xmem;
   WEN_xmem_q <= WEN_xmem;
   A_xmem_q   <= A_xmem;
   A_pmem_q   <= A_pmem;
   CEN_pmem_q <= CEN_pmem;
   WEN_pmem_q <= WEN_pmem;
   A_ymem_q   <= A_ymem;
   CEN_ymem_q <= CEN_ymem;
   WEN_ymem_q <= WEN_ymem;
   ofifo_rd_q <= ofifo_rd;
   acc_q      <= acc;
   shift_q    <= shift;
   acc_y_q    <= acc_y;
   mode_q     <= mode;
   l0_rd_q    <= l0_rd;
   l0_wr_q    <= l0_wr ;
   execute_q  <= execute;
   load_q     <= load;
end


endmodule
