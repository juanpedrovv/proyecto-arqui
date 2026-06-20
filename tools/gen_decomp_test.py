#!/usr/bin/env python3
"""gen_decomp_test.py - Genera test/decomp_tb.v para verificar el decompressor.

Para cada instruccion comprimida ensambla (1) la forma comprimida con
-march=rv32ic -> encoding de 16 bits, y (2) su equivalente de 32 bits con
-march=rv32i -> encoding de 32 bits. Luego escribe un testbench que comprueba que
decompressor(16) == 32 para cada par. Los encodings salen del ensamblador GNU,
asi que el test compara contra la "verdad" oficial, no contra lo que yo creo.
"""
import subprocess
import os
import tempfile

AS = "riscv64-unknown-elf-as"
OBJCOPY = "riscv64-unknown-elf-objcopy"

# (descripcion, instruccion comprimida, equivalente de 32 bits)
# Para branches/jumps se usan offsets .+N (PC-independientes) que la
# descompresion preserva, asi el par comprimido/expandido coincide.
CASES = [
    ("c.addi  a0,5",      "c.addi a0,5",      "addi a0,a0,5"),
    ("c.addi  s0,-1",     "c.addi s0,-1",     "addi s0,s0,-1"),
    ("c.addi  a0,-32",    "c.addi a0,-32",    "addi a0,a0,-32"),
    ("c.li    via addi",  "c.addi a0,0",      "addi a0,a0,0"),
    ("c.slli  a0,3",      "c.slli a0,3",      "slli a0,a0,3"),
    ("c.slli  a0,31",     "c.slli a0,31",     "slli a0,a0,31"),
    ("c.srli  a0,2",      "c.srli a0,2",      "srli a0,a0,2"),
    ("c.srai  a0,1",      "c.srai a0,1",      "srai a0,a0,1"),
    ("c.andi  a0,6",      "c.andi a0,6",      "andi a0,a0,6"),
    ("c.andi  a0,-3",     "c.andi a0,-3",     "andi a0,a0,-3"),
    ("c.add   a0,a1",     "c.add a0,a1",      "add a0,a0,a1"),
    ("c.sub   a0,a1",     "c.sub a0,a1",      "sub a0,a0,a1"),
    ("c.xor   a0,a1",     "c.xor a0,a1",      "xor a0,a0,a1"),
    ("c.or    a0,a1",     "c.or a0,a1",       "or a0,a0,a1"),
    ("c.and   a0,a1",     "c.and a0,a1",      "and a0,a0,a1"),
    ("c.mv    a0,a1",     "c.mv a0,a1",       "add a0,x0,a1"),
    ("c.lui   a0,0x10",   "c.lui a0,0x10",    "lui a0,0x10"),
    ("c.lui   a0,0x1f",   "c.lui a0,0x1f",    "lui a0,0x1f"),
    ("c.lui   a0,0xfffff","c.lui a0,0xfffff", "lui a0,0xfffff"),
    ("c.lw    a0,8(a1)",  "c.lw a0,8(a1)",    "lw a0,8(a1)"),
    ("c.lw    a4,0(a5)",  "c.lw a4,0(a5)",    "lw a4,0(a5)"),
    ("c.lw    a4,124(a5)","c.lw a4,124(a5)",  "lw a4,124(a5)"),
    ("c.sw    a0,12(a1)", "c.sw a0,12(a1)",   "sw a0,12(a1)"),
    ("c.lwsp  a0,16(sp)", "c.lwsp a0,16(sp)", "lw a0,16(sp)"),
    ("c.lwsp  a0,252(sp)","c.lwsp a0,252(sp)","lw a0,252(sp)"),
    ("c.swsp  a0,20(sp)", "c.swsp a0,20(sp)", "sw a0,20(sp)"),
    ("c.beqz  a0,+14",    "c.beqz a0,.+14",   "beq a0,x0,.+14"),
    ("c.beqz  a0,-8",     "c.beqz a0,.-8",    "beq a0,x0,.-8"),
    ("c.bnez  a0,+16",    "c.bnez a0,.+16",   "bne a0,x0,.+16"),
    ("c.j     +10",       "c.j .+10",         "jal x0,.+10"),
    ("c.j     -20",       "c.j .-20",         "jal x0,.-20"),
    ("c.jal   +8",        "c.jal .+8",        "jal x1,.+8"),
    ("c.jr    a0",        "c.jr a0",          "jalr x0,a0,0"),
    ("c.jalr  a0",        "c.jalr a0",        "jalr x1,a0,0"),
]


def encode(asm_line, march):
    with tempfile.TemporaryDirectory() as d:
        s = os.path.join(d, "x.s")
        obj = os.path.join(d, "x.o")
        binr = os.path.join(d, "x.bin")
        with open(s, "w") as f:
            f.write(".option rvc\n" if march == "rv32ic" else ".option norvc\n")
            f.write(asm_line + "\n")
        subprocess.run([AS, "-march=" + march, "-o", obj, s], check=True,
                       stderr=subprocess.DEVNULL)
        subprocess.run([OBJCOPY, "-O", "binary", "-j", ".text", obj, binr], check=True)
        with open(binr, "rb") as f:
            return f.read()


def main():
    checks = []
    for desc, cins, ins32 in CASES:
        cb = encode(cins, "rv32ic")
        eb = encode(ins32, "rv32i")
        assert len(cb) == 2, "%s no comprimio a 16 bits (%d bytes)" % (cins, len(cb))
        assert len(eb) == 4, "%s no son 32 bits (%d bytes)" % (ins32, len(eb))
        rvc = cb[0] | (cb[1] << 8)
        exp = eb[0] | (eb[1] << 8) | (eb[2] << 16) | (eb[3] << 24)
        checks.append((desc, rvc, exp))

    lines = []
    lines.append("// decomp_tb.v - GENERADO por tools/gen_decomp_test.py")
    lines.append("// Verifica decompressor: cada par (16 bits, 32 bits esperado)")
    lines.append("// viene del ensamblador GNU (rv32ic vs rv32i).")
    lines.append("module decomp_tb;")
    lines.append("  reg  [15:0] c;")
    lines.append("  wire [31:0] q;")
    lines.append("  integer errors = 0;")
    lines.append("  decompressor dut(.c(c), .instr(q));")
    lines.append("  task check(input [15:0] cin, input [31:0] exp, input [255:0] name);")
    lines.append("    begin")
    lines.append("      c = cin; #1;")
    lines.append("      if (q !== exp) begin")
    lines.append("        errors = errors + 1;")
    lines.append('        $display("  FAIL %0s: c=%04h -> %08h (esperado %08h)", name, cin, q, exp);')
    lines.append("      end else begin")
    lines.append('        $display("  ok   %0s: c=%04h -> %08h", name, cin, q);')
    lines.append("      end")
    lines.append("    end")
    lines.append("  endtask")
    lines.append("  initial begin")
    lines.append('    $display("=== Test del decompressor (' + str(len(checks)) + ' casos) ===");')
    for desc, rvc, exp in checks:
        lines.append('    check(16\'h%04x, 32\'h%08x, "%s");' % (rvc, exp, desc))
    lines.append("    $display(\"=========================================\");")
    lines.append('    if (errors == 0) $display(" RESULTADO: PASS (todos los encodings coinciden)");')
    lines.append('    else             $display(" RESULTADO: FAIL (%0d errores)", errors);')
    lines.append("    $finish;")
    lines.append("  end")
    lines.append("endmodule")

    out = os.path.join(os.path.dirname(__file__), "..", "test", "decomp_tb.v")
    with open(out, "w") as f:
        f.write("\n".join(lines) + "\n")
    print("Generado test/decomp_tb.v con %d casos" % len(checks))


if __name__ == "__main__":
    main()
