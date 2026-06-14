// genera las senales de control y las pasa por el pipeline; branch en execute
module controller(input  clk, reset,
                  // campos de la instruccion en Decode
                  input  [6:0] op,
                  input  [2:0] funct3,
                  input        funct7b5,
                  // entradas de Execute
                  input        ZeroE,
                  input        FlushE,
                  // salidas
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

  // senales en decode
  wire       RegWriteD, MemWriteD, JumpD, BranchD, ALUSrcD, JalrD;
  wire [1:0] ResultSrcD, ALUOpD;
  wire [3:0] ALUControlD;

  // senales en execute
  wire       RegWriteE, MemWriteE, JumpE, BranchE;
  wire [1:0] ResultSrcE;
  wire [2:0] funct3E;
  reg        BranchTakenE;

  // senales en memory
  wire [1:0] ResultSrcM;

  // decodificadores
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

  // registro de control ID/EX (15 bits)
  floprc #(15) creg_e(
    .clk(clk), .reset(reset), .clear(FlushE),
    .d({RegWriteD, ResultSrcD, MemWriteD, JumpD, BranchD, ALUControlD, ALUSrcD, JalrD, funct3}),
    .q({RegWriteE, ResultSrcE, MemWriteE, JumpE, BranchE, ALUControlE, ALUSrcE, JalrE, funct3E})
  );

  assign ResultSrcE0 = ResultSrcE[0];

  // branch: elige Zero o ~Zero segun funct3
  always @* case (funct3E)
      3'b000:  BranchTakenE = ZeroE;   // beq
      3'b001:  BranchTakenE = ~ZeroE;  // bne
      3'b100:  BranchTakenE = ~ZeroE;  // blt
      3'b101:  BranchTakenE = ZeroE;   // bge
      default: BranchTakenE = 1'b0;
    endcase
  assign PCSrcE = (BranchE & BranchTakenE) | JumpE;

  // registro de control EX/MEM (4 bits)
  flopr #(4) creg_m(
    .clk(clk), .reset(reset),
    .d({RegWriteE, ResultSrcE, MemWriteE}),
    .q({RegWriteM, ResultSrcM, MemWriteM})
  );

  // registro de control MEM/WB (3 bits)
  flopr #(3) creg_w(
    .clk(clk), .reset(reset),
    .d({RegWriteM, ResultSrcM}),
    .q({RegWriteW, ResultSrcW})
  );
endmodule
