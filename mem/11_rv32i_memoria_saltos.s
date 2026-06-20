# Version RV32I (todo 32 bits) generada de 11_rvc_memoria_saltos.s
# por tools/gen_rv32i_twin.py. Misma logica, sin instrucciones comprimidas.
# Prueba: c.lw, c.sw, c.lwsp, c.swsp, c.beqz, c.bnez, c.j, c.jal, c.jr, c.jalr.
# Mezcla instrucciones de 32 y 16 bits.
# 
# Que hace: arma el arreglo [1,2,3,4] en memoria (c.sw), lo suma en un loop
# (c.lw + c.bnez) -> 10, lo dobla con una funcion llamada por c.jal -> 20, y le
# suma 5 con una funcion llamada por puntero con c.jalr -> 25. Exito: M[100]=25.
# 
# Misma convencion que el programa 10: .option norvc por defecto, bloques
# .option rvc para las instrucciones comprimidas.
main:
addi   sp, x0, 76  # sp = 76  (stack, lejos de M[96]/M[100])
addi   s0, x0, 40  # s0 = 40  (base del arreglo: M[40..52])

# arreglo[i] = i+1  (escritura con c.sw)
addi   a0, x0, 1
sw     a0, 0(s0)  # M[40] = 1
addi   a0, x0, 2
sw     a0, 4(s0)  # M[44] = 2
addi   a0, x0, 3
sw     a0, 8(s0)  # M[48] = 3
addi   a0, x0, 4
sw     a0, 12(s0)  # M[52] = 4

# suma el arreglo con un loop
addi   s1, x0, 0  # s1 = 0  (acumulador)
addi   a4, s0, 0  # a4 = puntero = base
addi   a5, x0, 4  # a5 = 4  (contador)
loop:
lw     a3, 0(a4)  # a3 = M[a4]
add    s1, s1, a3  # s1 += a3
addi   a4, a4, 4  # a4 += 4
addi   a5, a5, -1  # a5--
bne    a5, x0, loop  # repite mientras a5 != 0

# s1 = 1+2+3+4 = 10. Guarda en el stack y llama a double con c.jal.
addi   a0, s1, 0  # a0 = 10 (argumento)
sw     a0, 0(sp)  # M[76] = 10
jal    x1, double  # a0 = 20  (ra = direccion de retorno)
lw     a1, 0(sp)  # a1 = M[76] = 10  (recupera el original)

# llama a add5 por puntero con c.jalr. La direccion se arma con
# lui %hi + addi %lo (este CPU no tiene auipc, que es lo que usaria 'la').
lui    a4, %hi(add5)  # parte alta de &add5
addi   a4, a4, %lo(add5)  # a4 = &add5
jalr   x1, a4, 0  # a0 = 25

addi   a2, x0, 0  # a2 = 0
beq    a2, x0, store  # a2 == 0 -> salta a store
addi   a0, x0, 999  # (se salta: corromperia el resultado)
store:
sw     a0, 100(x0)  # M[100] = 25  (exito)
done:
jal    x0, done  # loop infinito

double:  # a0 = a0 * 2 ; vuelve por ra
add    a0, a0, a0  # 16
jalr   x0, ra, 0  # 16
add5:  # a0 = a0 + 5 ; vuelve por ra
addi   a0, a0, 5  # 16
jalr   x0, ra, 0  # 16
