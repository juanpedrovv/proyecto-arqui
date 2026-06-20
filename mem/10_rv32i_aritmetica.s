# Version RV32I (todo 32 bits) generada de 10_rvc_aritmetica.s
# por tools/gen_rv32i_twin.py. Misma logica, sin instrucciones comprimidas.
# Prueba: c.addi, c.add, c.sub, c.and, c.or, c.xor, c.slli, c.srli, c.srai,
# c.andi, c.lui.  Mezcla instrucciones de 32 y 16 bits.
# Exito: M[100] = 25.
# 
# Convencion: por defecto .option norvc (todo se ensambla a 32 bits). Cada
# bloque ".option rvc ... .option norvc" marca las instrucciones que quedan
# comprimidas (16 bits). Asi controlamos exactamente cuales se comprimen y solo
# usamos las del Cuadro 1. Los registros prime (rd'/rs1'/rs2') van a x8..x15.
main:
addi   a0, x0, 20  # a0 = 20
addi   a0, a0, 5  # a0 = 25
addi   a1, x0, 12  # a1 = 12
add    a0, a0, a1  # a0 = 37
sub    a0, a0, a1  # a0 = 25
addi   s0, x0, 12  # s0 = 12
addi   s1, x0, 10  # s1 = 10
and    s0, s0, s1  # s0 = 8     (12 & 10)
or     s0, s0, s1  # s0 = 10    (8 | 10)
xor    s0, s0, s1  # s0 = 0     (10 ^ 10)
slli   a0, a0, 1  # a0 = 50    (25 << 1)
srli   a0, a0, 1  # a0 = 25    (50 >> 1)
addi   a2, x0, -8  # a2 = -8
srai   a2, a2, 1  # a2 = -4    (shift aritmetico)
andi   a2, a2, 6  # a2 = 4     (-4 & 6)
lui    a3, 0x10  # a3 = 0x10000
sw     a0, 100(x0)  # M[100] = 25  (exito)
done:
jal    x0, done  # loop infinito
