// Serial-loaded program store: 64 bytes = 512-flip-flop shift chain on CFG_CLK (no enable mux).
// Bit order: the first bit shifted in ends at chain[511] (= CFG_DOUT side). Load byte 63 first, MSB first,
// so that chain[a*8 +: 8] is program byte a once 512 bits are in.
// One combinational read port, shared between instruction fetch and the data-space ROM window (the SoC steers it).
module kriya_pstore (
    input  logic       cfg_clk, cfg_din,
    output logic       cfg_dout,           // launched on the falling edge of CFG_CLK (half-cycle margin downstream)
    input  logic [5:0] rd_a,  output logic [7:0] rd_q);

    logic [511:0] chain;
    always_ff @(posedge cfg_clk) chain <= {chain[510:0], cfg_din};

    logic cfg_clk_n;
    assign cfg_clk_n = ~cfg_clk;
    always_ff @(posedge cfg_clk_n) cfg_dout <= chain[511];

    assign rd_q = chain[{rd_a, 3'b000} +: 8];
endmodule
