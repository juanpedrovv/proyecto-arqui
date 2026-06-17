# Programa 4 - Test de flushing. Cada branch/jump tomado deja 2 instrucciones
# shadow que se les hace flush; x3 es el canary (debe quedar 0).
# Con hazard unit: M[96] = 0, M[100] = 7.
main:
        addi x1, x0, 1         # x1 = 1
        addi x2, x0, 2         # x2 = 2
        addi x3, x0, 0         # x3 = 0  (canary)
        addi x6, x0, 0         # x6 = 0

        beq  x1, x1, B1        # 1 == 1, salta
        addi x3, x3, 10        #   shadow
        addi x3, x3, 20        #   shadow
B1:
        bne  x1, x2, B2        # 1 != 2, salta
        addi x3, x3, 10        #   shadow
        addi x3, x3, 20        #   shadow
B2:
        blt  x1, x2, B3        # 1 < 2, salta
        addi x3, x3, 10        #   shadow
        addi x3, x3, 20        #   shadow
B3:
        bge  x2, x1, B4        # 2 >= 1, salta
        addi x3, x3, 10        #   shadow
        addi x3, x3, 20        #   shadow
B4:
        jal  x4, FUNC          # x4 = direccion de retorno
        addi x6, x0, 7         # punto de retorno: x6 = 7
        beq  x0, x0, FIN       # salta a FIN
        addi x3, x3, 30        #   shadow
        addi x3, x3, 40        #   shadow
FUNC:
        jalr x0, x4, 0         # vuelve a x4
        addi x3, x3, 50        #   shadow
        addi x3, x3, 60        #   shadow
FIN:
        sw   x3,  96(x0)       # M[96]  = 0
        sw   x6, 100(x0)       # M[100] = 7
done:   beq  x0, x0, done
