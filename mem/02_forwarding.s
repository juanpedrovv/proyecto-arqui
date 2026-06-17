# Programa 2 - Test de forwarding. Cadena ALU dependiente a distancia 1 y 2.
# Con hazard unit: M[100] = 25. Sin hazard unit: lee valores viejos -> erroneo.
main:
        addi x1, x0, 5         # x1 = 5
        addi x2, x1, 10        # x2 = 15  (fwd x1 desde MEM)
        add  x3, x2, x1        # x3 = 20  (fwd x2 desde MEM, x1 desde WB)
        sub  x4, x3, x2        # x4 = 5
        add  x5, x4, x3        # x5 = 25
        sw   x5, 100(x0)       # M[100] = 25
done:   beq  x0, x0, done
