// testbench: traza por ciclo + VCD, y al final compara M[100] (y M[96]) con
// lo esperado e imprime PASS/FAIL. un modulo raiz por programa (se elige con -s)

module riscvtb #(parameter MEMFILE = "mem/01_isa_sin_deps.mem",
                 parameter NAME    = "test",
                 parameter VCDFILE = "dump.vcd",
                 parameter NCYCLES = 60,
                 parameter EXP100  = 0,     // valor esperado en M[100]
                 parameter CHK96   = 0,     // chequear tambien M[96]?
                 parameter EXP96   = 0) ();

  reg          clk, reset;
  wire [31:0]  WriteData, DataAdr;
  wire         MemWrite;
  integer      cyc, i;
  reg          ok;

  // dispositivo bajo prueba
  top #(MEMFILE) dut(
    .clk(clk), .reset(reset),
    .WriteData(WriteData), .DataAdr(DataAdr), .MemWrite(MemWrite)
  );

  // reloj de 10 ns y reset inicial
  initial begin reset = 1; #22; reset = 0; end
  always  begin clk = 1; #5; clk = 0; #5; end

  // volcado de waveforms
  initial begin
    $dumpfile(VCDFILE);
    $dumpvars;
  end

`ifdef NO_HAZARD
  localparam MODE = "SIN hazard unit";
`else
  localparam MODE = "CON hazard unit";
`endif

  // traza por ciclo
  initial begin
    cyc = 0;
    $display("=================================================================");
    $display(" %s  (%s)", NAME, MODE);
    $display("=================================================================");
    $display(" ciclo  PCF   InstrD    | Stall Flush(D/E) | FwdA FwdB | WB: rd<=valor");
  end

  always @(posedge clk) begin
    if (!reset) begin
      cyc = cyc + 1;
      $write(" %4d  %3h  %8h |   %b     %b/%b    |  %b%b   %b%b | ",
             cyc, dut.rvpipe.PCF, dut.rvpipe.dp.InstrD,
             dut.rvpipe.hu.StallF, dut.rvpipe.hu.FlushD, dut.rvpipe.hu.FlushE,
             dut.rvpipe.hu.ForwardAE[1], dut.rvpipe.hu.ForwardAE[0],
             dut.rvpipe.hu.ForwardBE[1], dut.rvpipe.hu.ForwardBE[0]);
      if (dut.rvpipe.RegWriteW && (dut.rvpipe.dp.RdW != 0))
        $write("x%0d <= %0d (0x%h)", dut.rvpipe.dp.RdW,
               $signed(dut.rvpipe.dp.ResultW), dut.rvpipe.dp.ResultW);
      $write("\n");
    end
  end

  // fin: volcado del estado y chequeo
  initial begin
    #(22 + NCYCLES*10);
    $display("-----------------------------------------------------------------");
    $display(" Register file (no-cero):");
    for (i = 1; i < 32; i = i + 1)
      if (dut.rvpipe.dp.rf.rf[i] !== 32'b0)
        $display("   x%0d = %0d  (0x%h)", i, $signed(dut.rvpipe.dp.rf.rf[i]),
                 dut.rvpipe.dp.rf.rf[i]);
    $display(" Data memory (no-cero):");
    for (i = 0; i < 64; i = i + 1)
      if (dut.dmem1.RAM[i] !== 32'b0)
        $display("   M[%0d] = %0d  (0x%h)", i*4, $signed(dut.dmem1.RAM[i]),
                 dut.dmem1.RAM[i]);
    $display("-----------------------------------------------------------------");
    ok = (dut.dmem1.RAM[25] === EXP100);                // M[100] -> indice 25
    if (CHK96) ok = ok && (dut.dmem1.RAM[24] === EXP96); // M[96]  -> indice 24
    $display(" M[100] = %0d  (esperado %0d)", $signed(dut.dmem1.RAM[25]), EXP100);
    if (CHK96)
      $display(" M[96]  = %0d  (esperado %0d)", $signed(dut.dmem1.RAM[24]), EXP96);
    $display(" RESULTADO: %s", ok ? "PASS" : "FAIL");
    $display("=================================================================");
    $finish;
  end
endmodule


// un modulo raiz por programa (se elige con -s)
module tb_prog1;
  riscvtb #(.MEMFILE("mem/01_isa_sin_deps.mem"), .NAME("PROG1 - ISA sin dependencias"),
            .VCDFILE("waves/01_isa.vcd"), .NCYCLES(60), .EXP100(25)) t();
endmodule

module tb_prog2;
  riscvtb #(.MEMFILE("mem/02_forwarding.mem"), .NAME("PROG2 - Forwarding"),
            .VCDFILE("waves/02_forwarding.vcd"), .NCYCLES(40), .EXP100(25)) t();
endmodule

module tb_prog3;
  riscvtb #(.MEMFILE("mem/03_stalling.mem"), .NAME("PROG3 - Stalling (load-use)"),
            .VCDFILE("waves/03_stalling.vcd"), .NCYCLES(40), .EXP100(14)) t();
endmodule

module tb_prog4;
  riscvtb #(.MEMFILE("mem/04_flushing.mem"), .NAME("PROG4 - Flushing"),
            .VCDFILE("waves/04_flushing.vcd"), .NCYCLES(70), .EXP100(7),
            .CHK96(1), .EXP96(0)) t();
endmodule
