// decompressor.v - Expande una instruccion comprimida (RVC, 16 bits) a su
// equivalente de 32 bits del ISA base (RV32I). Es puro combinacional y vive en
// la etapa de Fetch: la instruccion que sale ya es un RV32I normal, asi que el
// resto del pipeline (decode, hazard, execute, mem, wb) no se entera de nada.
//
// Como leer este modulo: cada caso arma la instruccion de 32 bits concatenando
// los campos en el orden del formato (R/I/S/B/U/J). Los inmediatos comprimidos
// se reordenan segun las tablas de la extension 'C'; cada wire de inmediato
// abajo deja ese reordenamiento a la vista.

module decompressor(input  [15:0] c,
                    output reg [31:0] instr);

  wire [1:0] op     = c[1:0];      // cuadrante (00, 01, 10)
  wire [2:0] funct3 = c[15:13];

  // Registros. Las versiones "prime" (rd', rs1', rs2') van a x8..x15.
  wire [4:0] rd   = c[11:7];       // rd/rs1 de 5 bits (CI, CR)
  wire [4:0] rs2  = c[6:2];        // rs2 de 5 bits (CR, CSS)
  wire [4:0] rs1p = {2'b01, c[9:7]};  // rs1'/rd'  -> x8..x15
  wire [4:0] rs2p = {2'b01, c[4:2]};  // rs2'      -> x8..x15
  wire [4:0] rdp  = {2'b01, c[4:2]};  // rd'       -> x8..x15

  // Inmediatos por formato (el reordenamiento es el de la spec RVC).
  wire [11:0] immCI   = {{7{c[12]}}, c[6:2]};                   // addi/andi: 6 bits con signo
  wire [4:0]  shamt   = c[6:2];                                 // slli/srli/srai (RV32: shamt[5]=0)
  wire [19:0] immLUI  = {{15{c[12]}}, c[6:2]};                  // lui: 6 bits con signo -> U
  wire [11:0] immLW   = {5'b0, c[5], c[12:10], c[6], 2'b00};    // c.lw/c.sw: offset*4
  wire [11:0] immLWSP = {4'b0, c[3:2], c[12], c[6:4], 2'b00};   // c.lwsp: offset*4 desde sp
  wire [11:0] immSWSP = {4'b0, c[8:7], c[12:9], 2'b00};         // c.swsp: offset*4 desde sp
  wire [12:0] immCB   = {{4{c[12]}}, c[12], c[6:5], c[2], c[11:10], c[4:3], 1'b0}; // beqz/bnez
  wire [20:0] immCJ   = {{10{c[12]}}, c[8], c[10:9], c[6], c[7], c[2], c[11], c[5:3], 1'b0}; // j/jal

  always @* begin
    instr = 32'h00000013;  // default: nop (addi x0,x0,0) para encodings no soportados
    case (op)
      // ---- Cuadrante 0: loads/stores con registros prime ----
      2'b00: case (funct3)
        3'b010: instr = {immLW, rs1p, 3'b010, rdp, 7'b0000011};                          // c.lw  -> lw
        3'b110: instr = {immLW[11:5], rs2p, rs1p, 3'b010, immLW[4:0], 7'b0100011};        // c.sw  -> sw
      endcase

      // ---- Cuadrante 1: aritmetica/logica con inmediato, branches y jumps ----
      2'b01: case (funct3)
        3'b000: instr = {immCI, rd, 3'b000, rd, 7'b0010011};                             // c.addi -> addi rd,rd,imm
        3'b001: instr = {immCJ[20], immCJ[10:1], immCJ[11], immCJ[19:12], 5'd1, 7'b1101111}; // c.jal -> jal x1
        3'b011: instr = {immLUI, rd, 7'b0110111};                                        // c.lui  -> lui
        3'b100: case (c[11:10])
          2'b00: instr = {7'b0000000, shamt, rs1p, 3'b101, rs1p, 7'b0010011};            // c.srli -> srli
          2'b01: instr = {7'b0100000, shamt, rs1p, 3'b101, rs1p, 7'b0010011};            // c.srai -> srai
          2'b10: instr = {immCI, rs1p, 3'b111, rs1p, 7'b0010011};                        // c.andi -> andi
          2'b11: case (c[6:5])                                                           // c.sub/xor/or/and
            2'b00: instr = {7'b0100000, rs2p, rs1p, 3'b000, rs1p, 7'b0110011};           // c.sub -> sub
            2'b01: instr = {7'b0000000, rs2p, rs1p, 3'b100, rs1p, 7'b0110011};           // c.xor -> xor
            2'b10: instr = {7'b0000000, rs2p, rs1p, 3'b110, rs1p, 7'b0110011};           // c.or  -> or
            2'b11: instr = {7'b0000000, rs2p, rs1p, 3'b111, rs1p, 7'b0110011};           // c.and -> and
          endcase
        endcase
        3'b101: instr = {immCJ[20], immCJ[10:1], immCJ[11], immCJ[19:12], 5'd0, 7'b1101111}; // c.j -> jal x0
        3'b110: instr = {immCB[12], immCB[10:5], 5'd0, rs1p, 3'b000, immCB[4:1], immCB[11], 7'b1100011}; // c.beqz -> beq rs1',x0
        3'b111: instr = {immCB[12], immCB[10:5], 5'd0, rs1p, 3'b001, immCB[4:1], immCB[11], 7'b1100011}; // c.bnez -> bne rs1',x0
      endcase

      // ---- Cuadrante 2: slli, loads/stores via sp, y los CR (jr/mv/jalr/add) ----
      2'b10: case (funct3)
        3'b000: instr = {7'b0000000, shamt, rd, 3'b001, rd, 7'b0010011};                 // c.slli -> slli rd,rd,shamt
        3'b010: instr = {immLWSP, 5'd2, 3'b010, rd, 7'b0000011};                          // c.lwsp -> lw rd,imm(x2)
        3'b100: if (c[12] == 1'b0) begin
                  if (rs2 == 5'd0) instr = {12'd0, rd, 3'b000, 5'd0, 7'b1100111};         // c.jr  -> jalr x0,rd,0
                  else             instr = {7'b0000000, rs2, 5'd0, 3'b000, rd, 7'b0110011}; // c.mv  -> add rd,x0,rs2
                end else begin
                  if (rs2 == 5'd0) instr = {12'd0, rd, 3'b000, 5'd1, 7'b1100111};         // c.jalr-> jalr x1,rd,0
                  else             instr = {7'b0000000, rs2, rd, 3'b000, rd, 7'b0110011};  // c.add -> add rd,rd,rs2
                end
        3'b110: instr = {immSWSP[11:5], rs2, 5'd2, 3'b010, immSWSP[4:0], 7'b0100011};     // c.swsp -> sw rs2,imm(x2)
      endcase
    endcase
  end
endmodule
