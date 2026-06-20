// imem.v - Memoria de instrucciones organizada en halfwords (16 bits).
//
// Con la extension 'C' una instruccion puede ser de 16 o de 32 bits y empezar
// en cualquier frontera de 2 bytes. Por eso la memoria se direcciona por
// halfword (a[31:1]) y se devuelven 32 bits = {halfword siguiente, halfword
// actual}. Asi:
//   - si en PC hay una instruccion comprimida, esta en rd[15:0] (rd[31:16] se
//     ignora despues de detectar que es comprimida);
//   - si hay una de 32 bits, rd trae la instruccion completa aunque cruce una
//     frontera de palabra (el caso "straddling").
//
// El .mem tiene un halfword por linea, en orden de memoria (little-endian).

module imem #(parameter MEMFILE = "")
            (input  [31:0] a,
             output [31:0] rd);

  reg [15:0] RAM[0:1023];
  integer i;

  // arranca en 0 para que fuera del programa se lea como nop, no como x
  initial begin
    for (i = 0; i < 1024; i = i + 1) RAM[i] = 16'b0;
    $readmemh(MEMFILE, RAM);
  end

  assign rd = {RAM[a[31:1] + 1], RAM[a[31:1]]};
endmodule
