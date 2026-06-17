module controller(input  clk, reset,
                  input  [6:0] op,
                  input  [2:0] funct3,
                  input        funct7b5,
                  input        ZeroE,
                  input        FlushE,
                  output       PCSrcE,
                  output [3:0] ALUControlE,
                  output       ALUSrcE,
                  output [2:0] ImmSrcD,
                  output       JalrE,
                  output [1:0] ResultSrcW,
                  output       RegWriteW,
                  output       RegWriteM,
                  output       MemWriteM,
                  output       ResultSrcE0);

  wire       RegWriteD, MemWriteD, JumpD, BranchD, ALUSrcD, JalrD;
  wire [1:0] ResultSrcD, ALUOpD;
  wire [3:0] ALUControlD;
  wire       RegWriteE, MemWriteE, JumpE, BranchE;
  wire [1:0] ResultSrcE;
  wire [2:0] funct3E;
  reg        BranchTakenE;
  wire [1:0] ResultSrcM;

  maindec md(
    .op(op),
    .RegWrite(RegWriteD),
    .ImmSrc(ImmSrcD),
    .ALUSrc(ALUSrcD),
    .MemWrite(MemWriteD),
    .ResultSrc(ResultSrcD),
    .Branch(BranchD),
    .ALUOp(ALUOpD),
    .Jump(JumpD),
    .Jalr(JalrD)
  );

  aludec ad(
    .opb5(op[5]),
    .funct3(funct3),
    .funct7b5(funct7b5),
    .ALUOp(ALUOpD),
    .ALUControl(ALUControlD)
  );

  // ID/EX
  floprc #(15) creg_e(
    .clk(clk), .reset(reset), .clear(FlushE),
    .d({RegWriteD, ResultSrcD, MemWriteD, JumpD, BranchD, ALUControlD, ALUSrcD, JalrD, funct3}),
    .q({RegWriteE, ResultSrcE, MemWriteE, JumpE, BranchE, ALUControlE, ALUSrcE, JalrE, funct3E})
  );

  assign ResultSrcE0 = ResultSrcE[0];

  // branch: Zero o ~Zero segun funct3
  always @* case (funct3E)
      3'b000:  BranchTakenE = ZeroE;   // beq
      3'b001:  BranchTakenE = ~ZeroE;  // bne
      3'b100:  BranchTakenE = ~ZeroE;  // blt
      3'b101:  BranchTakenE = ZeroE;   // bge
      default: BranchTakenE = 1'b0;
    endcase
  assign PCSrcE = (BranchE & BranchTakenE) | JumpE;

  // EX/MEM
  flopr #(4) creg_m(
    .clk(clk), .reset(reset),
    .d({RegWriteE, ResultSrcE, MemWriteE}),
    .q({RegWriteM, ResultSrcM, MemWriteM})
  );

  // MEM/WB
  flopr #(3) creg_w(
    .clk(clk), .reset(reset),
    .d({RegWriteM, ResultSrcM}),
    .q({RegWriteW, ResultSrcW})
  );
endmodule
