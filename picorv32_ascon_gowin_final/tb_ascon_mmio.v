`timescale 1ns/1ps
module tb_ascon_mmio;
    reg clk = 1'b0;
    reg resetn = 1'b0;
    always #5 clk = ~clk;

    reg        valid;
    reg [31:0] addr;
    reg [31:0] wdata;
    reg [3:0]  wstrb;
    wire       ready;
    wire [31:0] rdata;

    localparam BASE = 32'h2000_4000;
    localparam CTRL = BASE + 32'h000;
    localparam STATUS = BASE + 32'h004;
    localparam MODE = BASE + 32'h008;
    localparam DATA_LEN = BASE + 32'h010;
    localparam XOF_LEN = BASE + 32'h014;
    localparam DATA_IN = BASE + 32'h200;
    localparam HASH_OUT = BASE + 32'h400;
    localparam XOF_OUT = BASE + 32'h500;

    ascon_mmio #(.MAX_BYTES(128)) dut (
        .clk(clk),
        .core_clk(clk),
        .resetn(resetn),
        .valid(valid),
        .addr(addr),
        .wdata(wdata),
        .wstrb(wstrb),
        .ready(ready),
        .rdata(rdata)
    );

    task mmio_write32;
        input [31:0] a;
        input [31:0] d;
        begin
            @(posedge clk);
            addr  <= a;
            wdata <= d;
            wstrb <= 4'hF;
            valid <= 1'b1;
            @(posedge clk);
            valid <= 1'b0;
            wstrb <= 4'h0;
            addr  <= 32'h0;
            wdata <= 32'h0;
        end
    endtask

    task mmio_read32;
        input [31:0] a;
        output [31:0] d;
        begin
            @(posedge clk);
            addr  <= a;
            wdata <= 32'h0;
            wstrb <= 4'h0;
            valid <= 1'b1;
            #1 d = rdata;
            @(posedge clk);
            valid <= 1'b0;
            addr  <= 32'h0;
        end
    endtask

    task wait_done;
        reg [31:0] st;
        integer timeout;
        begin
            timeout = 0;
            st = 32'h0;
            while (st[1] == 1'b0 && timeout < 2000) begin
                mmio_read32(STATUS, st);
                timeout = timeout + 1;
            end
            if (timeout >= 2000) begin
                $display("[TB] ERROR: timeout waiting for ASCON done");
                $finish;
            end
            $display("[TB] STATUS = 0x%08x", st);
        end
    endtask

    integer i;
    reg [31:0] rd;

    initial begin
        valid = 1'b0;
        addr  = 32'h0;
        wdata = 32'h0;
        wstrb = 4'h0;
        repeat (10) @(posedge clk);
        resetn = 1'b1;
        repeat (5) @(posedge clk);

        // Test 1: HASH256("abc"). Write bytes: 'a'=0x61, 'b'=0x62, 'c'=0x63.
        mmio_write32(CTRL, 32'h0000_0002);      // clear sticky status
        mmio_write32(MODE, 32'h0000_0002);      // HASH256
        mmio_write32(DATA_LEN, 32'd3);
        mmio_write32(DATA_IN, 32'h00636261);    // little-endian bytes: 61 62 63 00
        mmio_write32(CTRL, 32'h0000_0001);      // start
        wait_done();
        $write("[TB] HASH256 output = ");
        for (i = 0; i < 8; i = i + 1) begin
            mmio_read32(HASH_OUT + 4*i, rd);
            $write("%08x", rd);
        end
        $write("\n");

        // Test 2: XOF128("abc") length 16 bytes.
        mmio_write32(CTRL, 32'h0000_0002);
        mmio_write32(MODE, 32'h0000_0003);      // XOF128
        mmio_write32(DATA_LEN, 32'd3);
        mmio_write32(XOF_LEN, 32'd16);
        mmio_write32(DATA_IN, 32'h00636261);
        mmio_write32(CTRL, 32'h0000_0001);
        wait_done();
        $write("[TB] XOF128[0..15] = ");
        for (i = 0; i < 4; i = i + 1) begin
            mmio_read32(XOF_OUT + 4*i, rd);
            $write("%08x", rd);
        end
        $write("\n");

        $display("[TB] PASS: MMIO wrapper exercised.");
        $finish;
    end
endmodule
