# Programa 1 - ISA sin dependencias cercanas (corre bien con o sin hazard unit).
# Exito: M[100] = 25
main:
        addi x1,  x0, 15        # x1 = 15
        addi x2,  x0, 12        # x2 = 12
        addi x3,  x0, -5        # x3 = -5
        addi x4,  x0, 3         # x4 = 3
        lui  x5,  0x10010       # x5 = 0x10010000
        addi x6,  x0, 25        # x6 = 25 (valor de exito)

        # ALU reg/imm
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
        sll  x18, x2, x4        # 96
        srl  x19, x1, x4        # 1
        sra  x20, x3, x4        # -1

        # memoria
        sw   x1,  0(x0)         # M[0] = 15
        sw   x2,  4(x0)         # M[4] = 12
        lw   x21, 0(x0)         # x21 = 15
        lw   x22, 4(x0)         # x22 = 12

        # exito
        sw   x6,  100(x0)       # M[100] = 25
done:   beq  x0,  x0, done
