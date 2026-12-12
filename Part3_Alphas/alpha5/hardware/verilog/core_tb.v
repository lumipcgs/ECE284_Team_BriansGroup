// Created by prof. Mingu Kang @VVIP Lab in UCSD ECE department
// Please do not spread this code without permission
`timescale 1ns/1ps

module core_tb;

parameter bw = 4;
parameter psum_bw = 16;
parameter len_kij = 9;
parameter len_onij = 16;
parameter col = 8;
parameter row = 8;
parameter len_nij = 36;

parameter acc_base  = 512;   // psum SRAM address of the accumulated outputs
parameter relu_base = 768;   // psum SRAM address of the outputs after ReLU

reg clk = 0;
reg reset = 1;

wire [35:0] inst_q;

reg [1:0]  inst_w_q = 0;
reg [bw*row-1:0] D_xmem_q = 0;
reg CEN_xmem = 1;
reg WEN_xmem = 1;
reg [10:0] A_xmem = 0;
reg CEN_xmem_q = 1;
reg WEN_xmem_q = 1;
reg [10:0] A_xmem_q = 0;
reg CEN_pmem = 1;
reg WEN_pmem = 1;
reg [10:0] A_pmem = 0;
reg CEN_pmem_q = 1;
reg WEN_pmem_q = 1;
reg [10:0] A_pmem_q = 0;
reg ofifo_rd_q = 0;
reg ififo_wr_q = 0;
reg ififo_rd_q = 0;
reg l0_rd_q = 0;
reg l0_wr_q = 0;
reg execute_q = 0;
reg load_q = 0;
reg acc_q = 0;
reg acc = 0;
reg sfp_wr_q = 0;
reg sfp_wr = 0;
reg relu_q = 0;
reg relu = 0;

reg [1:0]  inst_w;
reg [bw*row-1:0] D_xmem;
reg [psum_bw*col-1:0] answer;


reg ofifo_rd;
reg ififo_wr;
reg ififo_rd;
reg l0_rd;
reg l0_wr;
reg execute;
reg load;
reg [8*30:1] stringvar;
reg [8*30:1] w_file_name;
wire ofifo_valid;
wire [col*psum_bw-1:0] sfp_out;

integer x_file, x_scan_file ; // file_handler
integer w_file, w_scan_file ; // file_handler
integer acc_file, acc_scan_file ; // file_handler
integer out_file, out_scan_file ; // file_handler
integer psum_file, psum_scan_file ; // file_handler
integer captured_data;
integer t, i, j, k, kij;
integer error, psum_error, total_cycle;
integer rd_started, rd_cnt, kij_cycles;
integer first_valid_cycle = -1;
integer occ0, occ7, max_occ = 0;

assign inst_q[35] = relu_q;
assign inst_q[34] = sfp_wr_q;
assign inst_q[33] = acc_q;
assign inst_q[32] = CEN_pmem_q;
assign inst_q[31] = WEN_pmem_q;
assign inst_q[30:20] = A_pmem_q;
assign inst_q[19]   = CEN_xmem_q;
assign inst_q[18]   = WEN_xmem_q;
assign inst_q[17:7] = A_xmem_q;
assign inst_q[6]   = ofifo_rd_q;
assign inst_q[5]   = ififo_wr_q;
assign inst_q[4]   = ififo_rd_q;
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


initial begin

  inst_w   = 0;
  D_xmem   = 0;
  CEN_xmem = 1;
  WEN_xmem = 1;
  A_xmem   = 0;
  ofifo_rd = 0;
  ififo_wr = 0;
  ififo_rd = 0;
  l0_rd    = 0;
  l0_wr    = 0;
  execute  = 0;
  load     = 0;

  $dumpfile("core_tb.vcd");
  $dumpvars(0,core_tb.core_instance.corelet_instance.mac_array_instance);

  x_file = $fopen("activation_tile0.txt", "r");
  // Following three lines are to remove the first three comment lines of the file
  x_scan_file = $fscanf(x_file,"%s", captured_data);
  x_scan_file = $fscanf(x_file,"%s", captured_data);
  x_scan_file = $fscanf(x_file,"%s", captured_data);

  //////// Reset /////////
  #0.5 clk = 1'b0;   reset = 1;
  #0.5 clk = 1'b1;

  for (i=0; i<10 ; i=i+1) begin
    #0.5 clk = 1'b0;
    #0.5 clk = 1'b1;
  end

  #0.5 clk = 1'b0;   reset = 0;
  #0.5 clk = 1'b1;

  #0.5 clk = 1'b0;
  #0.5 clk = 1'b1;
  /////////////////////////

  /////// Activation data writing to memory ///////
  for (t=0; t<len_nij; t=t+1) begin
    #0.5 clk = 1'b0;  x_scan_file = $fscanf(x_file,"%32b", D_xmem); WEN_xmem = 0; CEN_xmem = 0; if (t>0) A_xmem = A_xmem + 1;
    #0.5 clk = 1'b1;
  end

  #0.5 clk = 1'b0;  WEN_xmem = 1;  CEN_xmem = 1; A_xmem = 0;
  #0.5 clk = 1'b1;

  $fclose(x_file);
  /////////////////////////////////////////////////


  for (kij=0; kij<9; kij=kij+1) begin  // kij loop

    case(kij)
     0: w_file_name = "weight_itile0_otile0_kij0.txt";
     1: w_file_name = "weight_itile0_otile0_kij1.txt";
     2: w_file_name = "weight_itile0_otile0_kij2.txt";
     3: w_file_name = "weight_itile0_otile0_kij3.txt";
     4: w_file_name = "weight_itile0_otile0_kij4.txt";
     5: w_file_name = "weight_itile0_otile0_kij5.txt";
     6: w_file_name = "weight_itile0_otile0_kij6.txt";
     7: w_file_name = "weight_itile0_otile0_kij7.txt";
     8: w_file_name = "weight_itile0_otile0_kij8.txt";
    endcase


    w_file = $fopen(w_file_name, "r");
    // Following three lines are to remove the first three comment lines of the file
    w_scan_file = $fscanf(w_file,"%s", captured_data);
    w_scan_file = $fscanf(w_file,"%s", captured_data);
    w_scan_file = $fscanf(w_file,"%s", captured_data);

    #0.5 clk = 1'b0;   reset = 1;
    #0.5 clk = 1'b1;

    for (i=0; i<10 ; i=i+1) begin
      #0.5 clk = 1'b0;
      #0.5 clk = 1'b1;
    end

    #0.5 clk = 1'b0;   reset = 0;
    #0.5 clk = 1'b1;

    #0.5 clk = 1'b0;
    #0.5 clk = 1'b1;





    /////// Kernel data writing to memory ///////

    A_xmem = 11'b10000000000;

    for (t=0; t<col; t=t+1) begin
      #0.5 clk = 1'b0;  w_scan_file = $fscanf(w_file,"%32b", D_xmem); WEN_xmem = 0; CEN_xmem = 0; if (t>0) A_xmem = A_xmem + 1;
      #0.5 clk = 1'b1;
    end

    #0.5 clk = 1'b0;  WEN_xmem = 1;  CEN_xmem = 1; A_xmem = 0;
    #0.5 clk = 1'b1;
    $fclose(w_file);
    /////////////////////////////////////



    /////// Kernel data writing to L0 ///////
    // SRAM output is valid one cycle after the read address, so l0_wr follows A_xmem by one cycle
    for (t=0; t<col+1; t=t+1) begin
      #0.5 clk = 1'b0;
        if (t<col) begin CEN_xmem = 0; WEN_xmem = 1; A_xmem = 11'b10000000000 + t; end
        else       begin CEN_xmem = 1; WEN_xmem = 1; end
        l0_wr = (t>0);
      #0.5 clk = 1'b1;
    end

    #0.5 clk = 1'b0;  l0_wr = 0; A_xmem = 0;
    #0.5 clk = 1'b1;
    /////////////////////////////////////



    /////// Kernel loading to PEs ///////
    // PE j of a row keeps the j-th weight of the stream; a row of col PEs needs 2*col-1 cycles
    for (t=0; t<2*col-1; t=t+1) begin
      #0.5 clk = 1'b0;  load = 1; l0_rd = 1;
      #0.5 clk = 1'b1;
    end
    /////////////////////////////////////



    ////// provide some intermission to clear up the kernel loading ///
    #0.5 clk = 1'b0;  load = 0; l0_rd = 0;
    #0.5 clk = 1'b1;


    for (i=0; i<10 ; i=i+1) begin
      #0.5 clk = 1'b0;
      #0.5 clk = 1'b1;
    end
    /////////////////////////////////////



    /////// Activation data writing to L0 ///////
    for (t=0; t<len_nij+1; t=t+1) begin
      #0.5 clk = 1'b0;
        if (t<len_nij) begin CEN_xmem = 0; WEN_xmem = 1; A_xmem = t; end
        else           begin CEN_xmem = 1; WEN_xmem = 1; end
        l0_wr = (t>0);
      #0.5 clk = 1'b1;
    end

    #0.5 clk = 1'b0;  l0_wr = 0; A_xmem = 0;
    #0.5 clk = 1'b1;
    /////////////////////////////////////



    /////// Execution with overlapped OFIFO readout (Alpha 5) ///////
    // OFIFO is drained as soon as a complete output row is available, instead of
    // after execution. One row is read per cycle and written to the psum SRAM one
    // cycle later, so the psum SRAM still sees at most one write per cycle.
    rd_started = 0; rd_cnt = 0; t = 0;
    while ((t < len_nij+1) || (rd_cnt < len_nij+1)) begin
      #0.5 clk = 1'b0;
        execute = (t < len_nij);
        l0_rd   = (t < len_nij);
        if (!rd_started && ofifo_valid) begin
          rd_started = 1;
          if (first_valid_cycle < 0) first_valid_cycle = t;
        end
        if (rd_started && (rd_cnt < len_nij+1)) begin
          ofifo_rd = (rd_cnt < len_nij);
          if (rd_cnt > 0) begin CEN_pmem = 0; WEN_pmem = 0; A_pmem = kij*len_nij + rd_cnt-1; end
          rd_cnt = rd_cnt + 1;
        end
        else begin
          ofifo_rd = 0; CEN_pmem = 1; WEN_pmem = 1;
        end
      #0.5 clk = 1'b1;
      t = t + 1;
    end

    #0.5 clk = 1'b0;  execute = 0; l0_rd = 0; ofifo_rd = 0; CEN_pmem = 1; WEN_pmem = 1; A_pmem = 0;
    #0.5 clk = 1'b1;
    kij_cycles = t + 1;
    /////////////////////////////////////


  end  // end of kij loop

  for (t=0; t<2; t=t+1) begin
    #0.5 clk = 1'b0;
    #0.5 clk = 1'b1;
  end


  ////////// Check the psums stored in the psum SRAM /////////
  psum_file = $fopen("psum.txt", "r");
  psum_scan_file = $fscanf(psum_file,"%s", answer);
  psum_scan_file = $fscanf(psum_file,"%s", answer);
  psum_scan_file = $fscanf(psum_file,"%s", answer);
  psum_error = 0;
  for (i=0; i<len_kij*len_nij; i=i+1) begin
    psum_scan_file = $fscanf(psum_file,"%128b", answer);
    if (core_instance.pmem_instance.memory[i] !== answer) begin
      psum_error = psum_error + 1;
      $display("psum SRAM[%0d] (kij %0d, nij %0d): got %h, expected %h", i, i/len_nij, i%len_nij, core_instance.pmem_instance.memory[i], answer);
    end
  end
  $fclose(psum_file);
  if (psum_error == 0) $display("############ All %0d psums in the psum SRAM match psum.txt ##############", len_kij*len_nij);
  else                 $display("############ %0d psum errors in the psum SRAM ##############", psum_error);
  //////////////////////////////////


  ////////// Accumulation /////////
  out_file = $fopen("out_acc.txt", "r");
  acc_file = $fopen("acc_address.txt", "r");

  // Following three lines are to remove the first three comment lines of the file
  out_scan_file = $fscanf(out_file,"%s", answer);
  out_scan_file = $fscanf(out_file,"%s", answer);
  out_scan_file = $fscanf(out_file,"%s", answer);
  acc_scan_file = $fscanf(acc_file,"%s", captured_data);
  acc_scan_file = $fscanf(acc_file,"%s", captured_data);
  acc_scan_file = $fscanf(acc_file,"%s", captured_data);

  error = 0;



  $display("############ Verification Start during accumulation #############");

  for (i=0; i<len_onij+1; i=i+1) begin

    #0.5 clk = 1'b0;
    #0.5 clk = 1'b1;

    if (i>0) begin
     out_scan_file = $fscanf(out_file,"%128b", answer); // reading from out file to answer
       if (sfp_out == answer)
         $display("%2d-th accumulated output featuremap Data matched! :D", i);
       else begin
         $display("%2d-th accumulated output featuremap Data ERROR!!", i);
         $display("sfpout: %128b", sfp_out);
         $display("answer: %128b", answer);
         error = error + 1;
       end

     // store the accumulated output back to the psum SRAM
     #0.5 clk = 1'b0; CEN_pmem = 0; WEN_pmem = 0; sfp_wr = 1; A_pmem = acc_base + i-1;
     #0.5 clk = 1'b1;
     #0.5 clk = 1'b0; CEN_pmem = 1; WEN_pmem = 1; sfp_wr = 0; A_pmem = 0;
     #0.5 clk = 1'b1;
     #0.5 clk = 1'b0;
     #0.5 clk = 1'b1;
    end

    if (i<len_onij) begin
    #0.5 clk = 1'b0; reset = 1;
    #0.5 clk = 1'b1;
    #0.5 clk = 1'b0; reset = 0;
    #0.5 clk = 1'b1;

    for (j=0; j<len_kij+1; j=j+1) begin

      #0.5 clk = 1'b0;
        if (j<len_kij) begin CEN_pmem = 0; WEN_pmem = 1; acc_scan_file = $fscanf(acc_file,"%11b", A_pmem); end
                       else  begin CEN_pmem = 1; WEN_pmem = 1; end

        if (j>0)  acc = 1;
      #0.5 clk = 1'b1;
    end

    #0.5 clk = 1'b0; acc = 0;
    #0.5 clk = 1'b1;
    end
  end

  $fclose(acc_file);
  $fclose(out_file);
  //////////////////////////////////


  ////////// ReLU /////////
  // read each accumulated output back from the psum SRAM, apply ReLU in the SFU, store it back
  out_file = $fopen("out.txt", "r");
  out_scan_file = $fscanf(out_file,"%s", answer);
  out_scan_file = $fscanf(out_file,"%s", answer);
  out_scan_file = $fscanf(out_file,"%s", answer);

  $display("############ Verification Start during ReLU #############");
  relu = 1;

  for (i=0; i<len_onij; i=i+1) begin

    #0.5 clk = 1'b0; reset = 1;
    #0.5 clk = 1'b1;
    #0.5 clk = 1'b0; reset = 0;
    #0.5 clk = 1'b1;

    #0.5 clk = 1'b0; CEN_pmem = 0; WEN_pmem = 1; A_pmem = acc_base + i;
    #0.5 clk = 1'b1;
    #0.5 clk = 1'b0; CEN_pmem = 1; acc = 1;
    #0.5 clk = 1'b1;
    #0.5 clk = 1'b0; acc = 0;
    #0.5 clk = 1'b1;
    #0.5 clk = 1'b0;
    #0.5 clk = 1'b1;

    out_scan_file = $fscanf(out_file,"%128b", answer);
    if (sfp_out == answer)
      $display("%2d-th output featuremap Data matched! :D", i+1);
    else begin
      $display("%2d-th output featuremap Data ERROR!!", i+1);
      $display("sfpout: %128b", sfp_out);
      $display("answer: %128b", answer);
      error = error + 1;
    end

    #0.5 clk = 1'b0; CEN_pmem = 0; WEN_pmem = 0; sfp_wr = 1; A_pmem = relu_base + i;
    #0.5 clk = 1'b1;
    #0.5 clk = 1'b0; CEN_pmem = 1; WEN_pmem = 1; sfp_wr = 0; A_pmem = 0;
    #0.5 clk = 1'b1;
    #0.5 clk = 1'b0;
    #0.5 clk = 1'b1;
  end

  relu = 0;
  $fclose(out_file);

  // final outputs stored in the psum SRAM
  out_file = $fopen("out.txt", "r");
  out_scan_file = $fscanf(out_file,"%s", answer);
  out_scan_file = $fscanf(out_file,"%s", answer);
  out_scan_file = $fscanf(out_file,"%s", answer);
  for (i=0; i<len_onij; i=i+1) begin
    out_scan_file = $fscanf(out_file,"%128b", answer);
    if (core_instance.pmem_instance.memory[relu_base+i] !== answer) begin
      $display("psum SRAM[%0d] does not hold the %0d-th ReLU output", relu_base+i, i+1);
      error = error + 1;
    end
  end
  $fclose(out_file);
  //////////////////////////////////


  if (error == 0 && psum_error == 0) begin
  	$display("############ No error detected ##############");
  	$display("########### Project Completed !! ############");
  end
  else
  	$display("############ %0d errors detected ##############", error + psum_error);

  total_cycle = $time;
  $display("Total simulation time: %0d cycles", total_cycle);
  $display("Alpha5: execute+readout per kij = %0d cycles, first OFIFO valid at execute cycle %0d, max OFIFO occupancy = %0d", kij_cycles, first_valid_cycle, max_occ);

  for (t=0; t<10; t=t+1) begin
    #0.5 clk = 1'b0;
    #0.5 clk = 1'b1;
  end

  #10 $finish;

end

// OFIFO occupancy monitor (measurement only, lanes 0 and 7)
always @ (posedge clk) begin
  occ0 = core_instance.corelet_instance.ofifo_instance.col_num[0].fifo_instance.wr_ptr - core_instance.corelet_instance.ofifo_instance.col_num[0].fifo_instance.rd_ptr;
  occ7 = core_instance.corelet_instance.ofifo_instance.col_num[7].fifo_instance.wr_ptr - core_instance.corelet_instance.ofifo_instance.col_num[7].fifo_instance.rd_ptr;
  if (occ0 < 0) occ0 = occ0 + 128;
  if (occ7 < 0) occ7 = occ7 + 128;
  if (occ0 > max_occ) max_occ = occ0;
  if (occ7 > max_occ) max_occ = occ7;
end

always @ (posedge clk) begin
   inst_w_q   <= inst_w;
   D_xmem_q   <= D_xmem;
   CEN_xmem_q <= CEN_xmem;
   WEN_xmem_q <= WEN_xmem;
   A_pmem_q   <= A_pmem;
   CEN_pmem_q <= CEN_pmem;
   WEN_pmem_q <= WEN_pmem;
   A_xmem_q   <= A_xmem;
   ofifo_rd_q <= ofifo_rd;
   acc_q      <= acc;
   sfp_wr_q   <= sfp_wr;
   relu_q     <= relu;
   ififo_wr_q <= ififo_wr;
   ififo_rd_q <= ififo_rd;
   l0_rd_q    <= l0_rd;
   l0_wr_q    <= l0_wr ;
   execute_q  <= execute;
   load_q     <= load;
end


endmodule
