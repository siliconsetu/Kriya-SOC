// Data-space decode, 16 B RAM, port registers and CTRL. No tri-states: the pad-level output enable is
// exported as io_oe and the tri-state buffers live in the pad ring only.
//
//  0x00-0x3F  ROM window (program bytes 0-63), read-only, writes ignored
//  0x40-0x4F  RAM 16 B
//  0x50-0x7F  reserved (RAM growth): read 0, writes ignored
//  0x80       PORT_IN   (R)  synchronised pin state, valid for input and output pins
//  0x81       PORT_OUT  (RW) driven value, reset 0
//  0x82       PORT_DIR  (RW) 1 = output, reset 0 (all inputs)
//  0x83       CTRL      (RW) test / scratch register, reset 0; bit 0 drives STATUS (CTRL_EN=0: reads 0, no flops)
//  0x84-0xFF  reserved: read 0, writes ignored
module kriya_dbus #(parameter CTRL_EN = 1, parameter RAM_CLKGATE = 0) (
    input  logic       clk, rstn,
    input  logic [7:0] d_addr, d_wdata,
    input  logic       d_we,
    output logic [7:0] d_rdata,
    input  logic [7:0] rom_q,
    input  logic [7:0] io_in,
    output logic [7:0] io_out, io_oe,
    output logic       status);

    // ---------------- decode
    logic sel_rom, sel_ram, sel_io;
    assign sel_rom = (d_addr[7:6] == 2'b00);
    assign sel_ram = (d_addr[7:4] == 4'h4);
    assign sel_io  = (d_addr[7:2] == 6'b100000);

    // ---------------- RAM (flip-flops; no SRAM macro in this process)
    logic [7:0] ram [0:15];
    logic [7:0] ram_q;
    assign ram_q = ram[d_addr[3:0]];
    generate
        if (RAM_CLKGATE == 0) begin : g_ram_en
            // enable-mux style: every bit is a flip-flop plus a 2:1 recirculation mux
            always_ff @(posedge clk) if (d_we && sel_ram) ram[d_addr[3:0]] <= d_wdata;
        end else begin : g_ram_gate
            // OR-type clock gate per byte: gclk = clk | ~wr_en. wr_en is derived from flip-flop outputs, so it changes
            // only shortly after the rising edge (clock high, gate output already high): no glitch as long as wr_en is
            // stable before the falling edge (half-cycle path). No latch or enable mux needed; costs one OR gate per byte.
            for (genvar i = 0; i < 16; i = i + 1) begin : g_byte
                logic gclk;
                assign gclk = clk | ~(d_we && sel_ram && (d_addr[3:0] == i));
                always_ff @(posedge gclk) ram[i] <= d_wdata;
            end
        end
    endgenerate

    // ---------------- port registers
    logic [7:0] port_out, port_dir, ctrl, in_s0, in_s1;
    always_ff @(posedge clk or negedge rstn) begin
        if (!rstn) begin port_out <= 8'h00; port_dir <= 8'h00; ctrl <= 8'h00; end
        else if (d_we && sel_io) begin
            case (d_addr[1:0])
                2'd1: port_out <= d_wdata;
                2'd2: port_dir <= d_wdata;
                2'd3: if (CTRL_EN) ctrl <= d_wdata;
                default: ;
            endcase
        end
    end
    always_ff @(posedge clk) begin in_s0 <= io_in; in_s1 <= in_s0; end   // 2-flop synchroniser

    assign io_out = port_out;
    assign io_oe  = port_dir;
    assign status = CTRL_EN ? ctrl[0] : 1'b0;

    // ---------------- read mux
    always_comb begin
        d_rdata = 8'h00;
        if (sel_rom)      d_rdata = rom_q;
        else if (sel_ram) d_rdata = ram_q;
        else if (sel_io) begin
            case (d_addr[1:0])
                2'd0: d_rdata = in_s1;
                2'd1: d_rdata = port_out;
                2'd2: d_rdata = port_dir;
                2'd3: d_rdata = CTRL_EN ? ctrl : 8'h00;
            endcase
        end
    end
endmodule
