# Validacion de branches/jal (direcciones como en el libro Fig. 7.64)
        addi x5, x0, 0   # 0x00
        addi x5, x0, 0   # 0x04
        addi x5, x0, 0   # 0x08
        addi x5, x0, 0   # 0x0C
        addi x5, x0, 0   # 0x10
        addi x5, x0, 0   # 0x14
        beq  x5, x7, end # 0x18 -> esperado 02728863 (offset 0x30)
        addi x5, x0, 0   # 0x1C
        addi x5, x0, 0   # 0x20
        addi x5, x0, 0   # 0x24
        addi x5, x0, 0   # 0x28
        addi x5, x0, 0   # 0x2C
        addi x5, x0, 0   # 0x30
        addi x5, x0, 0   # 0x34
        addi x5, x0, 0   # 0x38
        addi x5, x0, 0   # 0x3C
        jal  x3, end     # 0x40 -> esperado 008001EF (offset +8)
        addi x5, x0, 0   # 0x44
end:    addi x5, x0, 0   # 0x48
