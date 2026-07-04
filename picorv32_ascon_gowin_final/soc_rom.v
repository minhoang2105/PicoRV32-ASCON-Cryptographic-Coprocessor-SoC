`timescale 1ns/1ps
// ============================================================
// soc_rom.v
// Synchronous ROM for PicoRV32 instruction fetch.
//
// Gowin synthesis note:
//   Do NOT initialize this memory using a large Verilog for-loop.
//   Gowin can stop with: loop count limit of 2000 exceeded.
//   Firmware initialization should be done using $readmemh(MEMFILE, mem).
//
// Addressing:
//   addr is a byte address from PicoRV32.
//   mem is word-addressed, so addr[ADDR_WIDTH+1:2] selects a 32-bit word.
// ============================================================
module soc_rom #(
    parameter MEMFILE    = "",
    parameter ADDR_WIDTH = 14   // 14 => 16K words = 64KB
)(
    input  wire        clk,
    input  wire        valid,
    input  wire [31:0] addr,
    output wire        ready,
    output wire [31:0] rdata
);
    localparam DEPTH = (1 << ADDR_WIDTH);

    reg [31:0] mem [0:DEPTH-1];
    reg        ready_reg;
    reg [31:0] rdata_reg;
    reg        req_seen;

    wire [ADDR_WIDTH-1:0] word_addr = addr[ADDR_WIDTH+1:2];

    assign ready = ready_reg;
    assign rdata = rdata_reg;

    // Optional simulation-only NOP fill.
    // Do not enable this for Gowin synthesis because the loop is large.
`ifdef SIMULATION
    integer sim_i;
    initial begin
        for (sim_i = 0; sim_i < DEPTH; sim_i = sim_i + 1)
            mem[sim_i] = 32'h0000_0013; // RISC-V NOP: addi x0,x0,0
    end
`endif

    // Firmware image initialization.
    // For Gowin, set MEMFILE from soc_top parameter or replace MEMFILE
    // with a fixed relative path if your project flow requires it.
    initial begin
        req_seen  = 1'b0;
        ready_reg = 1'b0;
        rdata_reg = 32'h0000_0000;
        if (MEMFILE != "") begin
            $readmemh(MEMFILE, mem);
        end
    end

    always @(posedge clk) begin
        ready_reg <= 1'b0;

        if (!valid) begin
            req_seen <= 1'b0;
        end

        if (valid && !req_seen) begin
            req_seen  <= 1'b1;
            ready_reg <= 1'b1;
            rdata_reg <= mem[word_addr];
        end
    end
endmodule
