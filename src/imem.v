// memoria de instrucciones (solo lectura)
module imem #(parameter MEMFILE = "")
            (input  [31:0] a,
             output [31:0] rd);

  reg [31:0] RAM[63:0];
  integer i;

  // arranca en 0 para que fuera del programa se lea NOP, no x
  initial begin
    for (i = 0; i < 64; i = i + 1) RAM[i] = 0;
    $readmemh(MEMFILE, RAM);
  end

  assign rd = RAM[a[31:2]];
endmodule
