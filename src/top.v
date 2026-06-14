// procesador + memorias
module top #(parameter MEMFILE = "mem/01_isa_sin_deps.mem")
           (input  clk, reset,
            output [31:0] WriteData, DataAdr,
            output MemWrite);

  wire [31:0] PC, Instr, ReadData;

  riscvpipelined rvpipe(
    .clk(clk), .reset(reset),
    .PCF(PC), .InstrF(Instr),
    .MemWriteM(MemWrite), .ALUResultM(DataAdr), .WriteDataM(WriteData),
    .ReadDataM(ReadData)
  );

  imem #(MEMFILE) imem1(
    .a(PC), .rd(Instr)
  );

  dmem dmem1(
    .clk(clk), .we(MemWrite), .a(DataAdr), .wd(WriteData), .rd(ReadData)
  );
endmodule
