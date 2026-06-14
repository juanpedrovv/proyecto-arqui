# =============================================================================
# Programa 4 - Test de FLUSHING (control hazards) + ISA de control
#
# Cada salto tomado (branch o jump) tiene DOS instrucciones de "sombra" detras
# que NO deben ejecutarse. El hazard unit las descarta (flush). Usamos x3 como
# canario: cada sombra le suma veneno; si el flush funciona, x3 queda en 0.
# Tambien ejercita beq, bne, blt, bge (tomados), jal y jalr.
#
# Con hazard unit:   x3 = 0  -> M[96] = 0,  x6 = 7 -> M[100] = 7  (correcto).
# Sin hazard unit:   las sombras ejecutan -> x3 != 0 -> M[96] != 0 (erroneo).
# =============================================================================
main:
        addi x1, x0, 1         # x1 = 1
        addi x2, x0, 2         # x2 = 2
        addi x3, x0, 0         # x3 = 0   canario (debe quedar 0)
        addi x6, x0, 0         # x6 = 0

        beq  x1, x1, B1        # 1 == 1  -> TOMADO
        addi x3, x3, 10        #   sombra (no debe ejecutar)
        addi x3, x3, 20        #   sombra
B1:
        bne  x1, x2, B2        # 1 != 2  -> TOMADO
        addi x3, x3, 10        #   sombra
        addi x3, x3, 20        #   sombra
B2:
        blt  x1, x2, B3        # 1 <  2  -> TOMADO
        addi x3, x3, 10        #   sombra
        addi x3, x3, 20        #   sombra
B3:
        bge  x2, x1, B4        # 2 >= 1  -> TOMADO
        addi x3, x3, 10        #   sombra
        addi x3, x3, 20        #   sombra
B4:
        jal  x4, FUNC          # salto a FUNC, x4 = direccion de retorno
        addi x6, x0, 7         #   <- punto de retorno: x6 = 7 (flush en la llamada)
        beq  x0, x0, FIN       #   ir a FIN (TOMADO)
        addi x3, x3, 30        #   sombra
        addi x3, x3, 40        #   sombra
FUNC:
        jalr x0, x4, 0         # volver a x4 (= punto de retorno)
        addi x3, x3, 50        #   sombra
        addi x3, x3, 60        #   sombra
FIN:
        sw   x3, 96(x0)        # M[96]  = 0  (canario intacto si flush OK)
        sw   x6, 100(x0)       # M[100] = 7
done:   beq  x0, x0, done
