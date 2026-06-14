// hazard unit: forwarding, stalling y flushing.
// con -DNO_HAZARD se apaga todo (los programas 2-4 fallan)
module hazard(input  [4:0] Rs1D, Rs2D, Rs1E, Rs2E, RdE, RdM, RdW,
              input        RegWriteM, RegWriteW,
              input        ResultSrcE0,   // 1 si la instr en EX es lw
              input        PCSrcE,
              output [1:0] ForwardAE, ForwardBE,
              output       StallF, StallD, FlushD, FlushE);

  reg [1:0] fAE, fBE;
  wire      lwStall;

  // forward: 00=regfile, 01=writeback, 10=memory
  always @* begin
    // SrcAE
    if      ((Rs1E == RdM) & RegWriteM & (Rs1E != 0)) fAE = 2'b10;
    else if ((Rs1E == RdW) & RegWriteW & (Rs1E != 0)) fAE = 2'b01;
    else                                              fAE = 2'b00;
    // SrcBE
    if      ((Rs2E == RdM) & RegWriteM & (Rs2E != 0)) fBE = 2'b10;
    else if ((Rs2E == RdW) & RegWriteW & (Rs2E != 0)) fBE = 2'b01;
    else                                              fBE = 2'b00;
  end

  // stall load-use: lw en EX y la instr en decode usa su destino
  assign lwStall = ResultSrcE0 & ((Rs1D == RdE) | (Rs2D == RdE));

`ifdef NO_HAZARD
  assign ForwardAE = 2'b00;
  assign ForwardBE = 2'b00;
  assign StallF    = 1'b0;
  assign StallD    = 1'b0;
  assign FlushD    = 1'b0;
  assign FlushE    = 1'b0;
`else
  assign ForwardAE = fAE;
  assign ForwardBE = fBE;
  assign StallF    = lwStall;
  assign StallD    = lwStall;
  assign FlushD    = PCSrcE;             // al saltar, descarta lo de decode
  assign FlushE    = lwStall | PCSrcE;   // burbuja del stall o descarte al saltar
`endif
endmodule
