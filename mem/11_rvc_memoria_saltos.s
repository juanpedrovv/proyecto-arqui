# Programa 11 - Loads/stores y saltos comprimidos (E2 parte 2).
# Prueba: c.lw, c.sw, c.lwsp, c.swsp, c.beqz, c.bnez, c.j, c.jal, c.jr, c.jalr.
# Mezcla instrucciones de 32 y 16 bits.
#
# Que hace: arma el arreglo [1,2,3,4] en memoria (c.sw), lo suma en un loop
# (c.lw + c.bnez) -> 10, lo dobla con una funcion llamada por c.jal -> 20, y le
# suma 5 con una funcion llamada por puntero con c.jalr -> 25. Exito: M[100]=25.
#
# Misma convencion que el programa 10: .option norvc por defecto, bloques
# .option rvc para las instrucciones comprimidas.
.option norvc
main:
        addi   sp, x0, 76        # 32  sp = 76  (stack, lejos de M[96]/M[100])
        addi   s0, x0, 40        # 32  s0 = 40  (base del arreglo: M[40..52])

        # arreglo[i] = i+1  (escritura con c.sw)
        addi   a0, x0, 1
        .option rvc
        c.sw   a0, 0(s0)         # 16  M[40] = 1
        .option norvc
        addi   a0, x0, 2
        .option rvc
        c.sw   a0, 4(s0)         # 16  M[44] = 2
        .option norvc
        addi   a0, x0, 3
        .option rvc
        c.sw   a0, 8(s0)         # 16  M[48] = 3
        .option norvc
        addi   a0, x0, 4
        .option rvc
        c.sw   a0, 12(s0)        # 16  M[52] = 4
        .option norvc

        # suma el arreglo con un loop
        addi   s1, x0, 0         # 32  s1 = 0  (acumulador)
        addi   a4, s0, 0         # 32  a4 = puntero = base
        addi   a5, x0, 4         # 32  a5 = 4  (contador)
loop:
        .option rvc
        c.lw   a3, 0(a4)         # 16  a3 = M[a4]
        .option norvc
        add    s1, s1, a3        # 32  s1 += a3
        addi   a4, a4, 4         # 32  a4 += 4
        addi   a5, a5, -1        # 32  a5--
        .option rvc
        c.bnez a5, loop          # 16  repite mientras a5 != 0
        .option norvc

        # s1 = 1+2+3+4 = 10. Guarda en el stack y llama a double con c.jal.
        addi   a0, s1, 0         # 32  a0 = 10 (argumento)
        .option rvc
        c.swsp a0, 0(sp)         # 16  M[76] = 10
        c.jal  double            # 16  a0 = 20  (ra = direccion de retorno)
        c.lwsp a1, 0(sp)         # 16  a1 = M[76] = 10  (recupera el original)
        .option norvc

        # llama a add5 por puntero con c.jalr. La direccion se arma con
        # lui %hi + addi %lo (este CPU no tiene auipc, que es lo que usaria 'la').
        lui    a4, %hi(add5)     # 32  parte alta de &add5
        addi   a4, a4, %lo(add5) # 32  a4 = &add5
        .option rvc
        c.jalr a4                # 16  a0 = 25
        .option norvc

        addi   a2, x0, 0         # 32  a2 = 0
        .option rvc
        c.beqz a2, store         # 16  a2 == 0 -> salta a store
        .option norvc
        addi   a0, x0, 999       # 32  (se salta: corromperia el resultado)
store:
        sw     a0, 100(x0)       # 32  M[100] = 25  (exito)
done:
        .option rvc
        c.j    done              # 16  loop infinito

double:                          # a0 = a0 * 2 ; vuelve por ra
        c.add  a0, a0            # 16
        c.jr   ra                # 16
add5:                            # a0 = a0 + 5 ; vuelve por ra
        c.addi a0, 5             # 16
        c.jr   ra                # 16
