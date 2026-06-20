// tb_rvc.v - Testbenches de los programas con instrucciones comprimidas
// (E2). Reusan el modulo riscvtb de test/riscvtb.v (traza por ciclo + VCD +
// chequeo PASS/FAIL sobre M[100]). Compilar junto con test/riscvtb.v.

module tb_prog10;
  riscvtb #(.MEMFILE("mem/10_rvc_aritmetica.mem"),
            .NAME("PROG10 - RVC aritmetico/logico"),
            .VCDFILE("waves/10_rvc_aritmetica.vcd"),
            .NCYCLES(70), .EXP100(25)) t();
endmodule

module tb_prog11;
  riscvtb #(.MEMFILE("mem/11_rvc_memoria_saltos.mem"),
            .NAME("PROG11 - RVC memoria y saltos"),
            .VCDFILE("waves/11_rvc_memoria_saltos.vcd"),
            .NCYCLES(140), .EXP100(25)) t();
endmodule
