module riscvpipelined(input  clk, reset,
                      output [31:0] PCF,
                      input  [31:0] InstrF,
                      output        MemWriteM,
                      output [31:0] ALUResultM, WriteDataM,
                      input  [31:0] ReadDataM);

  // controller <-> datapath
  wire [31:0] InstrD;
  wire        ZeroE, PCSrcE;
  wire [3:0]  ALUControlE;
  wire        ALUSrcE;
  wire [2:0]  ImmSrcD;
  wire        JalrE;
  wire        RegWriteM, RegWriteW;
  wire [1:0]  ResultSrcW;
  wire        ResultSrcE0;

  // hazard <-> datapath
  wire [1:0]  ForwardAE, ForwardBE;
  wire        StallF, StallD, FlushD, FlushE;
  wire [4:0]  Rs1D, Rs2D, Rs1E, Rs2E, RdE, RdM, RdW;

  controller c(
    .clk(clk), .reset(reset),
    .op(InstrD[6:0]), .funct3(InstrD[14:12]), .funct7b5(InstrD[30]),
    .ZeroE(ZeroE), .FlushE(FlushE),
    .PCSrcE(PCSrcE), .ALUControlE(ALUControlE), .ALUSrcE(ALUSrcE),
    .ImmSrcD(ImmSrcD), .JalrE(JalrE),
    .ResultSrcW(ResultSrcW), .RegWriteW(RegWriteW), .RegWriteM(RegWriteM),
    .MemWriteM(MemWriteM), .ResultSrcE0(ResultSrcE0)
  );

  datapath dp(
    .clk(clk), .reset(reset),
    .StallF(StallF), .StallD(StallD), .FlushD(FlushD), .FlushE(FlushE),
    .ForwardAE(ForwardAE), .ForwardBE(ForwardBE),
    .PCSrcE(PCSrcE), .ALUControlE(ALUControlE), .ALUSrcE(ALUSrcE),
    .ImmSrcD(ImmSrcD), .JalrE(JalrE),
    .ResultSrcW(ResultSrcW), .RegWriteW(RegWriteW),
    .PCF(PCF), .InstrF(InstrF), .InstrD(InstrD), .ZeroE(ZeroE),
    .ALUResultM(ALUResultM), .WriteDataM(WriteDataM), .ReadDataM(ReadDataM),
    .Rs1D(Rs1D), .Rs2D(Rs2D), .Rs1E(Rs1E), .Rs2E(Rs2E),
    .RdE(RdE), .RdM(RdM), .RdW(RdW)
  );

  hazard hu(
    .Rs1D(Rs1D), .Rs2D(Rs2D), .Rs1E(Rs1E), .Rs2E(Rs2E),
    .RdE(RdE), .RdM(RdM), .RdW(RdW),
    .RegWriteM(RegWriteM), .RegWriteW(RegWriteW),
    .ResultSrcE0(ResultSrcE0), .PCSrcE(PCSrcE),
    .ForwardAE(ForwardAE), .ForwardBE(ForwardBE),
    .StallF(StallF), .StallD(StallD), .FlushD(FlushD), .FlushE(FlushE)
  );
endmodule
