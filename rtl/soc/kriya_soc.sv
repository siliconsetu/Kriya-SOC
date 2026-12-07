// Kriya SoC: core + serial-loaded program store + data bus (RAM, ROM window, IO).
// Pad-level tri-states are NOT here: io_out/io_oe/io_in go to the pad ring.
//
// Load protocol: CFG_LD low = load mode (CPU held in reset). Shift 512 bits on CFG_CLK (byte 63 first, MSB
// first; downstream Kriti bits go first when chained), keep CFG_CLK idle low, raise CFG_LD, release RST_N.
module kriya_soc #(parameter PC_W = 6, parameter CTRL_EN = 1, parameter RAM_CLKGATE = 0) (
    input  logic       clk, rst_n,
    input  logic       cfg_clk, cfg_din, cfg_ld,
    output logic       cfg_dout, cfg_cko,
    input  logic [7:0] io_in,
    output logic [7:0] io_out, io_oe,
    output logic       status);

    // reset: asserted asynchronously (RST_N low or load mode), released synchronously to clk
    logic rst_raw, rs0, rst_core;
    assign rst_raw = rst_n & cfg_ld;
    always_ff @(posedge clk or negedge rst_raw)
        if (!rst_raw) begin rs0 <= 1'b0; rst_core <= 1'b0; end
        else          begin rs0 <= rst_n; rst_core <= rs0;  end

    logic [PC_W-1:0] pc;
    logic [7:0] instr, d_addr, d_wdata, d_rdata, rom_q;
    logic d_we, d_rd;

    kriya_core #(.PC_W(PC_W)) u_core (.clk(clk), .rstn(rst_core), .pc_o(pc), .instr(instr),
        .d_addr(d_addr), .d_wdata(d_wdata), .d_we(d_we), .d_rd(d_rd), .d_rdata(d_rdata));

    // one shared program read port: ROM-window address during a LD, PC otherwise
    logic [5:0] rd_a;
    assign rd_a  = d_rd ? d_addr[5:0] : pc[5:0];
    kriya_pstore u_pstore (.cfg_clk(cfg_clk), .cfg_din(cfg_din), .cfg_dout(cfg_dout), .rd_a(rd_a), .rd_q(instr));
    assign rom_q = instr;

    kriya_dbus #(.CTRL_EN(CTRL_EN), .RAM_CLKGATE(RAM_CLKGATE)) u_dbus (.clk(clk), .rstn(rst_core), .d_addr(d_addr), .d_wdata(d_wdata),
        .d_we(d_we), .d_rdata(d_rdata), .rom_q(rom_q), .io_in(io_in), .io_out(io_out), .io_oe(io_oe),
        .status(status));

    assign cfg_cko = cfg_clk;     // forwarded chain clock (no gating; CFG_CLK must idle low in run mode)
endmodule
