// Kriya core: BEHAVIOURAL MODEL, cycle- and pin-accurate to the core in the OS0204 chip (Dec 2026). PRELIMINARY.
// Drop-in for the silicon core: same module name, parameter and ports. It reproduces the value of every output on every
// clock cycle (pc_o, d_addr, d_wdata, d_we, d_rd), for every instruction byte including reserved ones, from reset.
// Verified by lock-step simulation against the silicon RTL (random instruction and data streams, random resets).
// It is written for readability, not for synthesis into silicon; the silicon core RTL is maintained separately.
//
// Instruction byte: op = instr[7:5], s1 = instr[4], s0 = instr[3], r = instr[2:0]. X7 is the accumulator (A).
// Each instruction takes 3 to 5 clocks: FETCH, DECODE, then (immediate byte), execute and/or write-back steps.
module kriya_core #(parameter PC_W = 16) (
    input  logic            clk, rstn,
    output logic [PC_W-1:0] pc_o,
    input  logic [7:0]      instr,
    output logic [7:0]      d_addr, d_wdata,
    output logic            d_we,
    output logic            d_rd,
    input  logic [7:0]      d_rdata);

    typedef enum logic [3:0] {S_RESET, S_FETCH, S_DECODE, S_IMM, S_ALU, S_FLAGS, S_WB, S_MEM, S_BRANCH} step_t;
    step_t step;
    logic [7:0] ir;                  // current instruction byte
    logic [7:0] x [0:7];             // registers X0..X7 (X7 = A); not reset
    logic [1:0] flags;               // compare result: 2 = equal, 1 = greater (signed), 0 = less; not reset
    logic [PC_W-1:0] pc;
    assign pc_o = pc;

    wire [2:0] op = ir[7:5];
    wire       s1 = ir[4], s0 = ir[3];
    wire [2:0] r  = ir[2:0];
    wire       imm_form = s1 && (op <= 3'd5);        // forms that carry an immediate byte
    wire [7:0] A = x[7], R = x[r];

    function automatic [7:0] alu(input [2:0] f, input [7:0] a, input [7:0] b);
        case (f) 3'd0: alu = a + b;  3'd1, 3'd5: alu = a - b;  3'd2: alu = a & b;  3'd3: alu = a | b;
                 3'd4: alu = ~b;     default: alu = 8'h00; endcase
    endfunction
    function automatic [1:0] cmp(input [7:0] d);
        cmp = (d == 8'h00) ? 2'd2 : ($signed(d) > 0) ? 2'd1 : 2'd0;
    endfunction
    function automatic [PC_W-1:0] sx(input [7:0] o);          // branch offset, sign-extended or truncated to PC_W
        if (PC_W > 8) sx = {{(PC_W > 8 ? PC_W-8 : 1){o[7]}}, o}; else sx = o[PC_W-1:0];
    endfunction

    // ---- outputs (combinational, as in silicon) ----
    always_comb begin
        d_addr = 8'h00; d_wdata = 8'h00; d_we = 1'b0; d_rd = 1'b0;
        case (step)
            S_DECODE: if (op == 3'd6) begin d_addr = R; if (s1) d_wdata = A; end
            S_MEM:    begin d_addr = R; if (s1) begin d_wdata = A; d_we = 1'b1; end else d_rd = 1'b1; end
            S_WB:     if (!imm_form && !s1 && op == 3'd6) begin d_addr = R; d_rd = 1'b1; end
            default: ;
        endcase
    end

    // ---- sequencing, registers, flags, PC ----
    always_ff @(posedge clk or negedge rstn) begin
        if (!rstn) begin step <= S_RESET; ir <= 8'h00; pc <= '0; end
        else case (step)
            S_RESET:  step <= S_FETCH;
            S_FETCH:  begin ir <= instr; step <= S_DECODE; end
            S_DECODE: case (op)
                          3'd0:    step <= s1 ? S_IMM : (s0 ? S_WB : S_ALU);
                          3'd6:    step <= S_MEM;
                          3'd7:    step <= S_BRANCH;
                          default: step <= s1 ? S_IMM : S_ALU;
                      endcase
            S_IMM:    begin pc <= pc + 1'b1; step <= (op != 3'd5 && s0) ? S_WB : S_ALU; end
            S_ALU:    step <= (op == 3'd5) ? S_FLAGS : S_WB;
            S_FLAGS:  begin pc <= pc + 1'b1; step <= S_FETCH; end
            S_MEM:    begin if (s1) pc <= pc + 1'b1; step <= s1 ? S_FETCH : S_WB; end
            S_BRANCH: begin
                          if (s1 || (s0 ? flags[1] : flags[0])) pc <= pc + sx(R); else pc <= pc + 1'b1;
                          step <= S_FETCH;
                      end
            S_WB:     begin
                          if (imm_form || !s1) pc <= pc + 1'b1;
                          step <= S_FETCH;
                      end
            default:  step <= S_FETCH;
        endcase
    end

    // register file and flags have no reset (as in silicon)
    always_ff @(posedge clk) begin
        if (rstn && step == S_ALU && op == 3'd5) flags <= cmp(alu(3'd5, A, imm_form ? instr : R));
        if (rstn && step == S_WB) begin
            if (imm_form) x[7] <= s0 ? instr : alu(op, A, instr);           // immediate: A = byte, or A = A (op) byte
            else if (!s1) begin
                if (op == 3'd6)  x[7] <= d_rdata;                            // LD: A = memory
                else if (s0)     x[r] <= A;                                  // TRF Xr: Xr = A
                else             x[7] <= alu(op, A, R);                      // A = A (op) Xr
            end
        end
    end
endmodule
