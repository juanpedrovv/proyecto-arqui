module regfile(input  clk,
               input  we3,
               input  [ 4:0] a1, a2, a3,
               input  [31:0] wd3,
               output [31:0] rd1, rd2);

  reg [31:0] rf[31:0];
  integer i;

  // arranca en 0 (si no, la demo sin hazard leeria x)
  initial for (i = 0; i < 32; i = i + 1) rf[i] = 0;

  // escribe en negedge: deja leer en el mismo ciclo lo que escribe writeback
  always @(negedge clk) begin
    if (we3) rf[a3] <= wd3;
  end

  // x0 siempre vale 0
  assign rd1 = (a1 != 0) ? rf[a1] : 0;
  assign rd2 = (a2 != 0) ? rf[a2] : 0;
endmodule
