`timescale 1ns/1ps
module gpio_mmio (
    input  wire        clk,
    input  wire        resetn,
    input  wire        valid,
    input  wire [31:0] addr,
    input  wire [31:0] wdata,
    input  wire [3:0]  wstrb,
    output wire        ready,
    output reg  [31:0] rdata,
    input  wire [31:0] gpio_in,
    output wire [31:0] gpio_out
);
    reg [31:0] out_reg;
    reg [31:0] dir_reg;
    wire wr_en = valid && (|wstrb);
    wire rd_en = valid && !(|wstrb);
    wire [3:0] reg_word = addr[5:2];

    assign ready = valid;
    assign gpio_out = out_reg & dir_reg;

    function [31:0] apply_wstrb;
        input [31:0] oldv;
        input [31:0] newv;
        input [3:0]  be;
        begin
            apply_wstrb = oldv;
            if (be[0]) apply_wstrb[7:0]   = newv[7:0];
            if (be[1]) apply_wstrb[15:8]  = newv[15:8];
            if (be[2]) apply_wstrb[23:16] = newv[23:16];
            if (be[3]) apply_wstrb[31:24] = newv[31:24];
        end
    endfunction

    always @(posedge clk or negedge resetn) begin
        if (!resetn) begin
            out_reg <= 32'h0000_0000;
            dir_reg <= 32'h0000_0000;
        end else if (wr_en) begin
            case (reg_word)
                4'h0: out_reg <= apply_wstrb(out_reg, wdata, wstrb);
                4'h2: dir_reg <= apply_wstrb(dir_reg, wdata, wstrb);
                4'h3: out_reg <= out_reg ^ apply_wstrb(32'h0000_0000, wdata, wstrb);
                default: ;
            endcase
        end
    end

    always @(*) begin
        rdata = 32'h0000_0000;
        if (rd_en) begin
            case (reg_word)
                4'h0: rdata = out_reg;
                4'h1: rdata = gpio_in;
                4'h2: rdata = dir_reg;
                default: rdata = 32'h0000_0000;
            endcase
        end
    end
endmodule
