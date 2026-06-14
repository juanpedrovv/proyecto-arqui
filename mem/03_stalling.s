# =============================================================================
# Programa 3 - Test de STALLING (load-use hazard)
#
# Un lw seguido INMEDIATAMENTE por una instruccion que usa el dato cargado. El
# dato no esta listo hasta el final de MEM, asi que el forwarding no basta: el
# hazard unit debe insertar UNA burbuja (stall) y luego reenviar desde WB.
#
# Los nops aislan el unico hazard de interes (lw -> add).
#
# Con hazard unit:   M[100] = 14 (correcto).
# Sin hazard unit:   add lee x2 viejo (0) -> M[100] = 7 (erroneo).
# =============================================================================
main:
        addi x1, x0, 7         # x1 = 7
        addi x4, x0, 0         # filler (separa addi x1 de sw x1)
        addi x4, x0, 0         # filler
        sw   x1, 80(x0)        # M[80] = 7   (x1 a distancia 3: sin hazard)
        nop
        lw   x2, 80(x0)        # x2 = 7      (carga)
        add  x3, x2, x1        # x3 = 14     <-- LOAD-USE: x2 a distancia 1 -> STALL
        nop
        nop
        sw   x3, 100(x0)       # M[100] = 14
done:   beq  x0, x0, done
