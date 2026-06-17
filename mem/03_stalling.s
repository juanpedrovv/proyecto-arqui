# Programa 3 - Test de stalling (load-use). El add usa el resultado del lw
# anterior, asi que requiere un stall de 1 ciclo. Con hazard unit: M[100] = 14.
main:
        addi x1, x0, 7         # x1 = 7
        addi x4, x0, 0         # filler
        addi x4, x0, 0         # filler
        sw   x1, 80(x0)        # M[80] = 7
        nop
        lw   x2, 80(x0)        # x2 = 7
        add  x3, x2, x1        # x3 = 14  (load-use: stall)
        nop
        nop
        sw   x3, 100(x0)       # M[100] = 14
done:   beq  x0, x0, done
