module datapath(input  clk, reset,
                input        StallF, StallD, FlushD, FlushE,
                input  [1:0] ForwardAE, ForwardBE,
                input        PCSrcE,
                input  [3:0] ALUControlE,
                input        ALUSrcE,
                input  [2:0] ImmSrcD,
                input        JalrE,
                input  [1:0] ResultSrcW,
                input        RegWriteW,
                output [31:0] PCF,
                input  [31:0] InstrF,
                output [31:0] InstrD,
                output        ZeroE,
                output [31:0] ALUResultM, WriteDataM,
                input  [31:0] ReadDataM,
                output [4:0]  Rs1D, Rs2D, Rs1E, Rs2E, RdE, RdM, RdW);

  wire [31:0] PCNextF, PCPlusIncF, PCJumpTargetE;
  wire [31:0] InstrDecompF, InstrExpF;
  wire        CompressedF;
  wire [31:0] PCD, PCPlusIncD, RD1D, RD2D, ImmExtD;
  wire [4:0]  RdD;
  wire [31:0] RD1E, RD2E, PCE, ImmExtE, PCPlusIncE;
  wire [31:0] SrcAE, SrcBE, WriteDataE, ALUResultE, PCTargetE;
  wire [31:0] PCPlusIncM;
  wire [31:0] ALUResultW, ReadDataW, PCPlusIncW, ResultW;

  mux2 #(32) pcmux(
    .d0(PCPlusIncF), .d1(PCJumpTargetE), .s(PCSrcE), .y(PCNextF)
  );
  flopenr #(32) pcreg(
    .clk(clk), .reset(reset), .en(~StallF), .d(PCNextF), .q(PCF)
  );

  // Fetch con extension 'C': si instr[1:0] != 11 la instruccion es comprimida
  // (16 bits). Se expande a 32 bits antes del registro IF/ID, y el PC avanza 2
  // bytes en vez de 4. De aca para abajo el pipeline solo ve RV32I normal.
  decompressor dec(.c(InstrF[15:0]), .instr(InstrDecompF));
  assign CompressedF = (InstrF[1:0] != 2'b11);
  assign InstrExpF   = CompressedF ? InstrDecompF : InstrF;
  adder pcaddinc(
    .a(PCF), .b(CompressedF ? 32'd2 : 32'd4), .y(PCPlusIncF)
  );

  // IF/ID
  flopenrc #(32) instr_reg(
    .clk(clk), .reset(reset), .en(~StallD), .clear(FlushD), .d(InstrExpF), .q(InstrD)
  );
  flopenrc #(32) pcd_reg(
    .clk(clk), .reset(reset), .en(~StallD), .clear(FlushD), .d(PCF), .q(PCD)
  );
  flopenrc #(32) pcincd_reg(
    .clk(clk), .reset(reset), .en(~StallD), .clear(FlushD), .d(PCPlusIncF), .q(PCPlusIncD)
  );

  regfile rf(
    .clk(clk), .we3(RegWriteW),
    .a1(InstrD[19:15]), .a2(InstrD[24:20]), .a3(RdW),
    .wd3(ResultW), .rd1(RD1D), .rd2(RD2D)
  );
  extend ext(
    .instr(InstrD[31:7]), .immsrc(ImmSrcD), .immext(ImmExtD)
  );
  assign Rs1D = InstrD[19:15];
  assign Rs2D = InstrD[24:20];
  assign RdD  = InstrD[11:7];

  // ID/EX
  floprc #(32) rd1e_reg(.clk(clk), .reset(reset), .clear(FlushE), .d(RD1D), .q(RD1E));
  floprc #(32) rd2e_reg(.clk(clk), .reset(reset), .clear(FlushE), .d(RD2D), .q(RD2E));
  floprc #(32) pce_reg (.clk(clk), .reset(reset), .clear(FlushE), .d(PCD), .q(PCE));
  floprc #(32) imme_reg(.clk(clk), .reset(reset), .clear(FlushE), .d(ImmExtD), .q(ImmExtE));
  floprc #(32) pcince_reg(.clk(clk), .reset(reset), .clear(FlushE), .d(PCPlusIncD), .q(PCPlusIncE));
  floprc #(5)  rs1e_reg(.clk(clk), .reset(reset), .clear(FlushE), .d(Rs1D), .q(Rs1E));
  floprc #(5)  rs2e_reg(.clk(clk), .reset(reset), .clear(FlushE), .d(Rs2D), .q(Rs2E));
  floprc #(5)  rde_reg (.clk(clk), .reset(reset), .clear(FlushE), .d(RdD), .q(RdE));

  // forwarding: 00=regfile, 01=writeback, 10=memory
  mux3 #(32) faemux(.d0(RD1E), .d1(ResultW), .d2(ALUResultM), .s(ForwardAE), .y(SrcAE));
  mux3 #(32) fbemux(.d0(RD2E), .d1(ResultW), .d2(ALUResultM), .s(ForwardBE), .y(WriteDataE));
  mux2 #(32) srcbmux(.d0(WriteDataE), .d1(ImmExtE), .s(ALUSrcE), .y(SrcBE));
  alu mainalu(.a(SrcAE), .b(SrcBE), .alucontrol(ALUControlE), .result(ALUResultE), .zero(ZeroE));
  adder pcaddbranch(.a(PCE), .b(ImmExtE), .y(PCTargetE));
  assign PCJumpTargetE = JalrE ? {ALUResultE[31:1], 1'b0} : PCTargetE;  // jalr: bit 0 a cero

  // EX/MEM
  flopr #(32) aluresm_reg(.clk(clk), .reset(reset), .d(ALUResultE), .q(ALUResultM));
  flopr #(32) wdm_reg    (.clk(clk), .reset(reset), .d(WriteDataE), .q(WriteDataM));
  flopr #(32) pcincm_reg (.clk(clk), .reset(reset), .d(PCPlusIncE), .q(PCPlusIncM));
  flopr #(5)  rdm_reg    (.clk(clk), .reset(reset), .d(RdE), .q(RdM));

  // MEM/WB
  flopr #(32) aluresw_reg(.clk(clk), .reset(reset), .d(ALUResultM), .q(ALUResultW));
  flopr #(32) rdataw_reg (.clk(clk), .reset(reset), .d(ReadDataM), .q(ReadDataW));
  flopr #(32) pcincw_reg (.clk(clk), .reset(reset), .d(PCPlusIncM), .q(PCPlusIncW));
  flopr #(5)  rdw_reg    (.clk(clk), .reset(reset), .d(RdM), .q(RdW));

  mux3 #(32) resultmux(.d0(ALUResultW), .d1(ReadDataW), .d2(PCPlusIncW), .s(ResultSrcW), .y(ResultW));
endmodule
