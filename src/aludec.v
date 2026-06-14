module aludec(input  opb5,
              input  [2:0] funct3,
              input  funct7b5,
              input  [1:0] ALUOp,
              output [3:0] ALUControl);

  wire RtypeSub;
  reg [3:0] ALUControl_reg;

  assign RtypeSub = funct7b5 & opb5;  // 1 solo para el sub R-type
  assign ALUControl = ALUControl_reg;

  always @* case (ALUOp)
      2'b00: ALUControl_reg = 4'b0000;            // add
      2'b01: case (funct3)                        // branch
               3'b000:  ALUControl_reg = 4'b0001; // beq -> sub
               3'b001:  ALUControl_reg = 4'b0001; // bne -> sub
               3'b100:  ALUControl_reg = 4'b0101; // blt -> slt
               3'b101:  ALUControl_reg = 4'b0101; // bge -> slt
               default: ALUControl_reg = 4'b0001;
             endcase
      2'b11: ALUControl_reg = 4'b1001;            // lui
      default: case (funct3) // ALUOp=10: R-type / I-type ALU
                 3'b000: ALUControl_reg = RtypeSub ? 4'b0001 : 4'b0000; // sub / add
                 3'b001: ALUControl_reg = 4'b0110;                      // sll, slli
                 3'b010: ALUControl_reg = 4'b0101;                      // slt
                 3'b100: ALUControl_reg = 4'b0100;                      // xor, xori
                 3'b101: ALUControl_reg = funct7b5 ? 4'b1000 : 4'b0111; // sra / srl
                 3'b110: ALUControl_reg = 4'b0011;                      // or, ori
                 3'b111: ALUControl_reg = 4'b0010;                      // and, andi
                 default: ALUControl_reg = 4'b0000;
               endcase
    endcase
endmodule
