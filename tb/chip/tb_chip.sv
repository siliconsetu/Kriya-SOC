// Kriya (KY-CPU-08) CHIP-level zero-delay GLS testbench, PRELIMINARY. Drives only the package pins of kriya_chip
// (pads + core, the routed netlist that passed LVS). No internal net names are used, so it works on any netlist naming.
// Board model: each IO pin has a weak pull to +drive (like a resistor to a test pattern); the chip's output pad wins
// when its enable is on. RAM results are read back through the pins: a second program (dump6) is loaded and copies
// RAM[0x40..0x45] to the IO pins, with STATUS toggling as a strobe. (RAM has no reset, so it keeps the results.)
// Plusargs: +hex=<program> +cycles=<n> +drive=<hex> +dump=<dump6.hex>   or   +test=chain
`timescale 1ns/1ps
module tb_chip;
    reg CLK = 0, RST_N = 0, CFG_CLK = 0, CFG_DIN = 0, CFG_LD = 1;
    wire CFG_DOUT, CFG_CKO, STATUS;
    wire [7:0] IO;
    reg  [7:0] drive = 8'h3C;
    assign (weak0, weak1) IO = drive;

    kriya_chip dut (.clk(CLK), .rst_n(RST_N), .cfg_clk(CFG_CLK), .cfg_din(CFG_DIN), .cfg_ld(CFG_LD),
                    .cfg_cko(CFG_CKO), .cfg_dout(CFG_DOUT), .status(STATUS), .gpio(IO));

    always #10 CLK = ~CLK;                 // 50 MHz sim clock; zero delay, logic only

    reg [7:0] prog [0:63];
    reg [7:0] dump [0:63];
    reg [511:0] stream;
    integer i, b, k, errors, cycles, quiet_viol, n;
    reg [1023:0] hexfile, dumpfile;
    reg [8*8-1:0] testname;
    reg [7:0] io_a, io_b, ram [0:5];
    reg st_a, st_prev, loading;

    // While CFG_LD is low the CPU is held in reset: the IO ports are reset to inputs and STATUS to 0,
    // so the pins must show only the board pull and STATUS = 0 (checked on every clock after the first 4 of load mode).
    integer ld_clks;
    always @(posedge CLK) begin
        if (!CFG_LD) ld_clks = ld_clks + 1; else ld_clks = 0;
        if (loading && ld_clks > 4 && (IO !== drive || STATUS !== 1'b0)) quiet_viol = quiet_viol + 1;
    end

    task shift_bit(input v);
        begin CFG_DIN = v; #20 CFG_CLK = 1; #20 CFG_CLK = 0; end
    endtask
    task load(input integer which);    // 0 = prog, 1 = dump
        begin
            loading = 1; CFG_LD = 0;
            for (i = 63; i >= 0; i = i - 1)
                for (b = 7; b >= 0; b = b - 1) shift_bit(which ? dump[i][b] : prog[i][b]);
            CFG_DIN = 0;
            #40 CFG_LD = 1; loading = 0;
        end
    endtask

    initial begin
        errors = 0; quiet_viol = 0; cycles = 1000; ld_clks = 0; loading = 0;
        for (i = 0; i < 64; i = i + 1) begin prog[i] = 8'h00; dump[i] = 8'h00; end
        if ($value$plusargs("hex=%s", hexfile)) $readmemh(hexfile, prog);
        if ($value$plusargs("dump=%s", dumpfile)) $readmemh(dumpfile, dump);
        if ($value$plusargs("cycles=%d", cycles)) ;
        if ($value$plusargs("drive=%h", drive)) ;
        if ($value$plusargs("test=%s", testname) && testname == "chain") begin
            for (i = 63; i >= 0; i = i - 1) for (b = 7; b >= 0; b = b - 1) stream[(63-i)*8 + (7-b)] = prog[i][b];
            #100 RST_N = 1;
            load(0);
            CFG_LD = 0;
            for (k = 0; k < 512; k = k + 1) begin            // 512 more bits: CFG_DOUT must replay the stream
                #1;
                if (CFG_DOUT !== stream[k]) errors = errors + 1;
                if (CFG_CKO !== CFG_CLK) errors = errors + 1;
                shift_bit(1'b0);
            end
            $display("CHAIN errors=%0d", errors);
            $finish;
        end
        #100 RST_N = 1;
        load(0);
        repeat (cycles) @(posedge CLK);
        io_a = IO; st_a = STATUS;
        drive = ~drive; repeat (2) @(posedge CLK); io_b = IO;      // flip the board pull: only input pins follow
        drive = ~drive; repeat (2) @(posedge CLK);
        // read RAM back through the pins
        load(1);
        n = 0; st_prev = STATUS;
        for (k = 0; k < 400 && n < 6; k = k + 1) begin
            @(negedge CLK);
            if (STATUS !== st_prev && (STATUS === 1'b0 || STATUS === 1'b1)) begin ram[n] = IO; n = n + 1; end
            st_prev = STATUS;
        end
        $write("RAM:");
        for (i = 0; i < 6; i = i + 1) if (i < n) $write(" %h", ram[i]); else $write(" xx");
        $write("\n");
        $display("IO: pins=%h pins_flip=%h status=%b quietviol=%0d strobes=%0d", io_a, io_b, st_a, quiet_viol, n);
        $finish;
    end
endmodule
