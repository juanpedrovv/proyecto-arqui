// decomp_tb.v - Test del decompressor.
//
// Comprueba que cada instruccion comprimida se expande al RV32I correcto:
// decompressor(16 bits) debe dar los 32 bits esperados. Los valores esperados
// los saque ensamblando cada instruccion con el ensamblador GNU
// (riscv64-unknown-elf-as -march=rv32ic para la comprimida, -march=rv32i para
// su equivalente de 32 bits), asi comparo contra los encodings oficiales y no
// contra una tabla escrita de memoria. Cubre las 21 del Cuadro 1, con
// inmediatos negativos, shamt maximo y offsets de salto en ambos sentidos.

module decomp_tb;
  reg  [15:0] c;
  wire [31:0] q;
  integer errors = 0;

  decompressor dut(.c(c), .instr(q));

  task check(input [15:0] cin, input [31:0] exp, input [255:0] name);
    begin
      c = cin; #1;
      if (q !== exp) begin
        errors = errors + 1;
        $display("  FAIL %0s: c=%04h -> %08h (esperado %08h)", name, cin, q, exp);
      end else begin
        $display("  ok   %0s: c=%04h -> %08h", name, cin, q);
      end
    end
  endtask

  initial begin
    $display("=== Test del decompressor (33 casos) ===");
    // aritmetica / logica / inmediatos
    check(16'h0515, 32'h00550513, "c.addi  a0,5");
    check(16'h147d, 32'hfff40413, "c.addi  s0,-1");
    check(16'h1501, 32'hfe050513, "c.addi  a0,-32");
    check(16'h0501, 32'h00050513, "c.addi  a0,0");
    check(16'h050e, 32'h00351513, "c.slli  a0,3");
    check(16'h057e, 32'h01f51513, "c.slli  a0,31");
    check(16'h8109, 32'h00255513, "c.srli  a0,2");
    check(16'h8505, 32'h40155513, "c.srai  a0,1");
    check(16'h8919, 32'h00657513, "c.andi  a0,6");
    check(16'h9975, 32'hffd57513, "c.andi  a0,-3");
    check(16'h952e, 32'h00b50533, "c.add   a0,a1");
    check(16'h8d0d, 32'h40b50533, "c.sub   a0,a1");
    check(16'h8d2d, 32'h00b54533, "c.xor   a0,a1");
    check(16'h8d4d, 32'h00b56533, "c.or    a0,a1");
    check(16'h8d6d, 32'h00b57533, "c.and   a0,a1");
    check(16'h6541, 32'h00010537, "c.lui   a0,0x10");
    check(16'h657d, 32'h0001f537, "c.lui   a0,0x1f");
    check(16'h757d, 32'hfffff537, "c.lui   a0,0xfffff");
    // loads / stores
    check(16'h4588, 32'h0085a503, "c.lw    a0,8(a1)");
    check(16'h4398, 32'h0007a703, "c.lw    a4,0(a5)");
    check(16'h5ff8, 32'h07c7a703, "c.lw    a4,124(a5)");
    check(16'hc5c8, 32'h00a5a623, "c.sw    a0,12(a1)");
    check(16'h4542, 32'h01012503, "c.lwsp  a0,16(sp)");
    check(16'h557e, 32'h0fc12503, "c.lwsp  a0,252(sp)");
    check(16'hca2a, 32'h00a12a23, "c.swsp  a0,20(sp)");
    // branches / jumps
    check(16'hc519, 32'h00050763, "c.beqz  a0,+14");
    check(16'hdd65, 32'hfe050ce3, "c.beqz  a0,-8");
    check(16'he901, 32'h00051863, "c.bnez  a0,+16");
    check(16'ha029, 32'h00a0006f, "c.j     +10");
    check(16'hb7f5, 32'hfedff06f, "c.j     -20");
    check(16'h2021, 32'h008000ef, "c.jal   +8");
    check(16'h8502, 32'h00050067, "c.jr    a0");
    check(16'h9502, 32'h000500e7, "c.jalr  a0");
    $display("=========================================");
    if (errors == 0) $display(" RESULTADO: PASS (todos los encodings coinciden)");
    else             $display(" RESULTADO: FAIL (%0d errores)", errors);
    $finish;
  end
endmodule
