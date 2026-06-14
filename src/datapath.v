// datapath de 5 etapas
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

  // Fetch
  wire [31:0] PCNextF, PCPlus4F, PCJumpTargetE;
  // Decode
  wire [31:0] PCD, PCPlus4D, RD1D, RD2D, ImmExtD;
  wire [4:0]  RdD;
  // Execute
  wire [31:0] RD1E, RD2E, PCE, ImmExtE, PCPlus4E;
  wire [31:0] SrcAE, SrcBE, WriteDataE, ALUResultE, PCTargetE;
  // Memory
  wire [31:0] PCPlus4M;
  // Writeback
  wire [31:0] ALUResultW, ReadDataW, PCPlus4W, ResultW;

  // fetch
  mux2 #(32) pcmux(
    .d0(PCPlus4F), .d1(PCJumpTargetE), .s(PCSrcE), .y(PCNextF)
  );
  flopenr #(32) pcreg(
    .clk(clk), .reset(reset), .en(~StallF), .d(PCNextF), .q(PCF)
  );
  adder pcadd4(
    .a(PCF), .b(32'd4), .y(PCPlus4F)
  );

  // registro IF/ID
  flopenrc #(32) instr_reg(
    .clk(clk), .reset(reset), .en(~StallD), .clear(FlushD), .d(InstrF), .q(InstrD)
  );
  flopenrc #(32) pcd_reg(
    .clk(clk), .reset(reset), .en(~StallD), .clear(FlushD), .d(PCF), .q(PCD)
  );
  flopenrc #(32) pc4d_reg(
    .clk(clk), .reset(reset), .en(~StallD), .clear(FlushD), .d(PCPlus4F), .q(PCPlus4D)
  );

  // decode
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

  // registro ID/EX
  floprc #(32) rd1e_reg(.clk(clk), .reset(reset), .clear(FlushE), .d(RD1D), .q(RD1E));
  floprc #(32) rd2e_reg(.clk(clk), .reset(reset), .clear(FlushE), .d(RD2D), .q(RD2E));
  floprc #(32) pce_reg (.clk(clk), .reset(reset), .clear(FlushE), .d(PCD), .q(PCE));
  floprc #(32) imme_reg(.clk(clk), .reset(reset), .clear(FlushE), .d(ImmExtD), .q(ImmExtE));
  floprc #(32) pc4e_reg(.clk(clk), .reset(reset), .clear(FlushE), .d(PCPlus4D), .q(PCPlus4E));
  floprc #(5)  rs1e_reg(.clk(clk), .reset(reset), .clear(FlushE), .d(Rs1D), .q(Rs1E));
  floprc #(5)  rs2e_reg(.clk(clk), .reset(reset), .clear(FlushE), .d(Rs2D), .q(Rs2E));
  floprc #(5)  rde_reg (.clk(clk), .reset(reset), .clear(FlushE), .d(RdD), .q(RdE));

  // execute
  // forwarding: 00=regfile, 01=writeback, 10=memory
  mux3 #(32) faemux(.d0(RD1E), .d1(ResultW), .d2(ALUResultM), .s(ForwardAE), .y(SrcAE));
  mux3 #(32) fbemux(.d0(RD2E), .d1(ResultW), .d2(ALUResultM), .s(ForwardBE), .y(WriteDataE));
  mux2 #(32) srcbmux(.d0(WriteDataE), .d1(ImmExtE), .s(ALUSrcE), .y(SrcBE));
  alu mainalu(.a(SrcAE), .b(SrcBE), .alucontrol(ALUControlE), .result(ALUResultE), .zero(ZeroE));
  adder pcaddbranch(.a(PCE), .b(ImmExtE), .y(PCTargetE));
  // salto: jal usa PC+imm, jalr usa rs1+imm con el bit 0 en cero
  assign PCJumpTargetE = JalrE ? {ALUResultE[31:1], 1'b0} : PCTargetE;

  // registro EX/MEM
  flopr #(32) aluresm_reg(.clk(clk), .reset(reset), .d(ALUResultE), .q(ALUResultM));
  flopr #(32) wdm_reg    (.clk(clk), .reset(reset), .d(WriteDataE), .q(WriteDataM));
  flopr #(32) pc4m_reg   (.clk(clk), .reset(reset), .d(PCPlus4E), .q(PCPlus4M));
  flopr #(5)  rdm_reg    (.clk(clk), .reset(reset), .d(RdE), .q(RdM));

  // memory (ALUResultM es la direccion; la data memory esta en el top)

  // registro MEM/WB
  flopr #(32) aluresw_reg(.clk(clk), .reset(reset), .d(ALUResultM), .q(ALUResultW));
  flopr #(32) rdataw_reg (.clk(clk), .reset(reset), .d(ReadDataM), .q(ReadDataW));
  flopr #(32) pc4w_reg   (.clk(clk), .reset(reset), .d(PCPlus4M), .q(PCPlus4W));
  flopr #(5)  rdw_reg    (.clk(clk), .reset(reset), .d(RdM), .q(RdW));

  // writeback
  mux3 #(32) resultmux(.d0(ALUResultW), .d1(ReadDataW), .d2(PCPlus4W), .s(ResultSrcW), .y(ResultW));
endmodule
