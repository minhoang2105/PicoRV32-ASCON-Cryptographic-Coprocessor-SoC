`timescale 1ns/1ps
// ============================================================
// soc_ram.v
// Synchronous RAM with byte write enable for PicoRV32 data memory.
//
// Gowin synthesis note:
//   Do NOT clear the whole RAM using an initial for-loop.
//   Gowin can stop with: loop count limit of 2000 exceeded.
//   Runtime firmware must initialize the data/BSS/stack it needs.
//
// Addressing:
//   addr is a byte address from PicoRV32.
//   mem is word-addressed, so addr[ADDR_WIDTH+1:2] selects a 32-bit word.
// ============================================================
module soc_ram #(
    parameter ADDR_WIDTH = 14   // 14 => 16K words = 64KB
)(
    input  wire        clk,
    input  wire        resetn,
    input  wire        valid,
    input  wire [31:0] addr,
    input  wire [31:0] wdata,
    input  wire [3:0]  wstrb,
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

    // Optional simulation-only RAM clear.
    // Do not enable this for Gowin synthesis because the loop is large.
`ifdef SIMULATION
    integer sim_i;
    initial begin
        for (sim_i = 0; sim_i < DEPTH; sim_i = sim_i + 1)
            mem[sim_i] = 32'h0000_0000;
    end
`endif

    always @(posedge clk or negedge resetn) begin
        if (!resetn) begin
            ready_reg <= 1'b0;
            rdata_reg <= 32'h0000_0000;
            req_seen  <= 1'b0;
        end else begin
            ready_reg <= 1'b0;

            if (!valid) begin
                req_seen <= 1'b0;
            end

            if (valid && !req_seen) begin
                req_seen  <= 1'b1;
                ready_reg <= 1'b1;

                if (|wstrb) begin
                    if (wstrb[0]) mem[word_addr][7:0]   <= wdata[7:0];
                    if (wstrb[1]) mem[word_addr][15:8]  <= wdata[15:8];
                    if (wstrb[2]) mem[word_addr][23:16] <= wdata[23:16];
                    if (wstrb[3]) mem[word_addr][31:24] <= wdata[31:24];
                end else begin
                    rdata_reg <= mem[word_addr];
                end
            end
        end
    end
endmodule
