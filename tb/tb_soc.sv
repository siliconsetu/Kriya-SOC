// SoC testbench (Icarus, plain SystemVerilog). Loads a program through the real serial protocol.
// Plusargs: +hex=<file, one byte per line, <=64 bytes> +cycles=<run cycles> +drive=<hex input-pin value>
//           +test=chain  -> serial-chain order / daisy-chain readback test instead of a program run
// Pad ring model: io_in = driven value on output pins, external drive on input pins (no tri-states needed).
`timescale 1ns/1ps
`ifndef RAM_CLKGATE
`define RAM_CLKGATE 0
`endif
module tb_soc;
    reg clk = 0, rst_n = 0, cfg_clk = 0, cfg_din = 0, cfg_ld = 1;
    wire cfg_dout, cfg_cko, status;
    wire [7:0] io_out, io_oe, io_in;
    reg  [7:0] drive = 8'h3C;
    assign io_in = (io_out & io_oe) | (drive & ~io_oe);

    kriya_soc #(.PC_W(6), .CTRL_EN(1), .RAM_CLKGATE(`RAM_CLKGATE)) dut (.clk(clk), .rst_n(rst_n), .cfg_clk(cfg_clk), .cfg_din(cfg_din),
        .cfg_ld(cfg_ld), .cfg_dout(cfg_dout), .cfg_cko(cfg_cko), .io_in(io_in), .io_out(io_out),
        .io_oe(io_oe), .status(status));

    always #10 clk = ~clk;                                  // 50 MHz sim clock (timing is not the point here)

    reg [7:0] prog [0:63];
    reg [511:0] stream;
    integer i, b, k, errors, cycles;
    reg [1023:0] hexfile;
    reg [8*8-1:0] testname;
    integer hold_viol;

    // CPU must be held in reset (pc stuck at 0, no data writes) while loading
    always @(posedge clk) if (!cfg_ld && (dut.pc !== 6'd0 || dut.d_we === 1'b1)) hold_viol = hold_viol + 1;

    task shift_bit(input v);
        begin cfg_din = v; #20 cfg_clk = 1; #20 cfg_clk = 0; end
    endtask

    task load_program;
        begin
            cfg_ld = 0;
            for (i = 63; i >= 0; i = i - 1)
                for (b = 7; b >= 0; b = b - 1) shift_bit(prog[i][b]);
            cfg_din = 0;
            #40 cfg_ld = 1;
        end
    endtask

    initial begin
        errors = 0; hold_viol = 0; cycles = 1000;
        for (i = 0; i < 64; i = i + 1) prog[i] = 8'h00;
        if ($value$plusargs("hex=%s", hexfile)) $readmemh(hexfile, prog);
        if ($value$plusargs("cycles=%d", cycles)) ;
        if ($value$plusargs("drive=%h", drive)) ;
        if ($value$plusargs("test=%s", testname) && testname == "chain") begin
            // build the expected stream: byte 63 first, MSB first
            for (i = 63; i >= 0; i = i - 1) for (b = 7; b >= 0; b = b - 1) stream[(63-i)*8 + (7-b)] = prog[i][b];
            #100 rst_n = 1;
            load_program;                      // 512 bits in
            cfg_ld = 0;
            for (k = 0; k < 512; k = k + 1) begin            // 512 more bits: CFG_DOUT must replay the stream
                #1;                                          // let the falling-edge launch settle
                if (cfg_dout !== stream[k]) errors = errors + 1;
                if (cfg_cko !== cfg_clk) errors = errors + 1;
                shift_bit(1'b0);
            end
            $display("CHAIN errors=%0d", errors);
            $finish;
        end
        #100 rst_n = 1;
        load_program;
        repeat (cycles) @(posedge clk);
        $write("RAM:");
        for (i = 0; i < 16; i = i + 1) $write(" %h", dut.u_dbus.ram[i]);
        $write("\n");
        $display("IO: out=%h oe=%h in=%h status=%b ctrl=%h pc=%0d holdviol=%0d", io_out, io_oe, io_in, status,
                 dut.u_dbus.ctrl, dut.pc, hold_viol);
        $finish;
    end
endmodule
