// flip-flop con reset asincrono, enable y clear sincrono
module flopenrc (input  clk, reset, en, clear,
                 input  [WIDTH-1:0] d,
                 output [WIDTH-1:0] q);

  parameter WIDTH = 8;

  reg [WIDTH-1:0] q;

  always @(posedge clk or posedge reset) begin
    if (reset)      q <= 0;
    else if (clear) q <= 0;
    else if (en)    q <= d;
  end
endmodule
