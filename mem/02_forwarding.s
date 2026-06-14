# =============================================================================
# Programa 2 - Test de FORWARDING
#
# Cadena de instrucciones ALU dependientes a distancia 1 y 2. Cada una necesita
# el resultado de la anterior (RAW) antes de que llegue al register file, asi que
# requiere forwarding desde MEM (distancia 1) y desde WB (distancia 2).
#
# Con hazard unit:   M[100] = 25 (correcto, sin perder ciclos).
# Sin hazard unit:   se leen valores viejos (0) -> resultado erroneo.
# =============================================================================
main:
        addi x1, x0, 5         # x1 = 5
        addi x2, x1, 10        # x2 = 15   (fwd x1 desde MEM, distancia 1)
        add  x3, x2, x1        # x3 = 20   (fwd x2 desde MEM, x1 desde WB)
        sub  x4, x3, x2        # x4 = 5    (fwd x3 desde MEM, x2 desde WB)
        add  x5, x4, x3        # x5 = 25   (fwd x4 desde MEM, x3 desde WB)
        sw   x5, 100(x0)       # M[100] = 25  (fwd x5 al dato de store)
done:   beq  x0, x0, done
