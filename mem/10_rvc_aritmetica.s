# Programa 10 - Instrucciones comprimidas aritmetico/logicas (E2 parte 1).
# Prueba: c.addi, c.add, c.sub, c.and, c.or, c.xor, c.slli, c.srli, c.srai,
#         c.andi, c.lui.  Mezcla instrucciones de 32 y 16 bits.
# Exito: M[100] = 25.
#
# Convencion: por defecto .option norvc (todo se ensambla a 32 bits). Cada
# bloque ".option rvc ... .option norvc" marca las instrucciones que quedan
# comprimidas (16 bits). Asi controlamos exactamente cuales se comprimen y solo
# usamos las del Cuadro 1. Los registros prime (rd'/rs1'/rs2') van a x8..x15.
.option norvc
main:
        addi   a0, x0, 20        # 32  a0 = 20
        .option rvc
        c.addi a0, 5             # 16  a0 = 25
        .option norvc
        addi   a1, x0, 12        # 32  a1 = 12
        .option rvc
        c.add  a0, a1            # 16  a0 = 37
        c.sub  a0, a1            # 16  a0 = 25
        .option norvc
        addi   s0, x0, 12        # 32  s0 = 12
        addi   s1, x0, 10        # 32  s1 = 10
        .option rvc
        c.and  s0, s1            # 16  s0 = 8     (12 & 10)
        c.or   s0, s1            # 16  s0 = 10    (8 | 10)
        c.xor  s0, s1            # 16  s0 = 0     (10 ^ 10)
        c.slli a0, 1             # 16  a0 = 50    (25 << 1)
        c.srli a0, 1             # 16  a0 = 25    (50 >> 1)
        .option norvc
        addi   a2, x0, -8        # 32  a2 = -8
        .option rvc
        c.srai a2, 1             # 16  a2 = -4    (shift aritmetico)
        c.andi a2, 6             # 16  a2 = 4     (-4 & 6)
        c.lui  a3, 0x10          # 16  a3 = 0x10000
        .option norvc
        sw     a0, 100(x0)       # 32  M[100] = 25  (exito)
done:
        .option rvc
        c.j    done              # 16  loop infinito
