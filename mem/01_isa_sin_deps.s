# =============================================================================
# Programa 1 - Test de ISA SIN DEPENDENCIAS cercanas (Cuadro 1, parte datapath)
#
# Ejercita las instrucciones de datos del Cuadro 1. Todas las dependencias de
# datos estan separadas >= 3 instrucciones, asi que el resultado es correcto
# INCLUSO sin hazard unit (aisla la correctitud de la ISA del manejo de hazards).
# Las instrucciones de control (beq/bne/blt/bge/jal/jalr) se prueban en el
# programa 4 (flushing).
#
# Exito: M[100] = 25
# =============================================================================
main:
        addi x1,  x0, 15        # x1 = 15
        addi x2,  x0, 12        # x2 = 12
        addi x3,  x0, -5        # x3 = -5
        addi x4,  x0, 3         # x4 = 3
        lui  x5,  0x10010       # x5 = 0x10010000
        addi x6,  x0, 25        # x6 = 25  (valor de exito, reservado)

        # --- ALU registro/inmediato: leen x1..x4 (escritos >=2..6 instr atras) ---
        add  x7,  x1, x2        # 27
        sub  x8,  x1, x2        # 3
        and  x9,  x1, x2        # 12
        or   x10, x4, x2        # 15
        xor  x11, x1, x2        # 3
        slli x12, x4, 2         # 12
        srli x13, x1, 1         # 7
        srai x14, x3, 1         # -3
        xori x15, x4, -1        # -4
        ori  x16, x0, 8         # 8
        andi x17, x1, 6         # 6
        sll  x18, x2, x4        # 12 << 3 = 96
        srl  x19, x1, x4        # 15 >> 3 = 1
        sra  x20, x3, x4        # -5 >>> 3 = -1

        # --- memoria (sw/lw) ---
        sw   x1,  0(x0)         # M[0]  = 15
        sw   x2,  4(x0)         # M[4]  = 12
        lw   x21, 0(x0)         # x21 = 15
        lw   x22, 4(x0)         # x22 = 12

        # --- marca de exito (x6 reservado, sin dependencia cercana) ---
        sw   x6,  100(x0)       # M[100] = 25
done:   beq  x0,  x0, done      # loop infinito
