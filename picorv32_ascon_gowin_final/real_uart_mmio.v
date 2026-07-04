`timescale 1ns/1ps
// Synthesizable UART MMIO, simple polling version with RX valid flag.
module real_uart_mmio #(
    parameter integer CLK_DIV = 434   // 50 MHz / 115200 ~= 434
)(
    input  wire        clk,
    input  wire        resetn,
    input  wire        valid,
    input  wire [31:0] addr,
    input  wire [31:0] wdata,
    input  wire [3:0]  wstrb,
    output wire        ready,
    output reg  [31:0] rdata,
    output reg         uart_tx,
    input  wire        uart_rx,
    output wire        irq_rx
);
    wire wr_en = valid && (|wstrb);
    wire rd_en = valid && !(|wstrb);
    wire [3:0] reg_word = addr[5:2];

    assign ready = valid;

    // TX
    reg [31:0] tx_clk_cnt;
    reg [3:0]  tx_bit_cnt;
    reg [9:0]  tx_shift;
    reg        tx_busy;

    always @(posedge clk or negedge resetn) begin
        if (!resetn) begin
            tx_clk_cnt <= 32'd0;
            tx_bit_cnt <= 4'd0;
            tx_shift   <= 10'h3ff;
            tx_busy    <= 1'b0;
            uart_tx    <= 1'b1;
        end else begin
            if (tx_busy) begin
                if (tx_clk_cnt == CLK_DIV-1) begin
                    tx_clk_cnt <= 32'd0;
                    uart_tx    <= tx_shift[0];
                    tx_shift   <= {1'b1, tx_shift[9:1]};
                    if (tx_bit_cnt == 4'd9)
                        tx_busy <= 1'b0;
                    else
                        tx_bit_cnt <= tx_bit_cnt + 1'b1;
                end else begin
                    tx_clk_cnt <= tx_clk_cnt + 1'b1;
                end
            end else begin
                uart_tx <= 1'b1;
                if (wr_en && reg_word == 4'h0) begin
                    tx_shift   <= {1'b1, wdata[7:0], 1'b0};
                    tx_clk_cnt <= 32'd0;
                    tx_bit_cnt <= 4'd0;
                    tx_busy    <= 1'b1;
                end
            end
        end
    end

    // RX synchronizer and receiver
    reg rx_sync1, rx_sync2;
    always @(posedge clk or negedge resetn) begin
        if (!resetn) begin
            rx_sync1 <= 1'b1;
            rx_sync2 <= 1'b1;
        end else begin
            rx_sync1 <= uart_rx;
            rx_sync2 <= rx_sync1;
        end
    end

    reg [31:0] rx_clk_cnt;
    reg [3:0]  rx_bit_cnt;
    reg [7:0]  rx_data;
    reg        rx_busy;
    reg        rx_valid;

    always @(posedge clk or negedge resetn) begin
        if (!resetn) begin
            rx_clk_cnt <= 32'd0;
            rx_bit_cnt <= 4'd0;
            rx_data    <= 8'd0;
            rx_busy    <= 1'b0;
            rx_valid   <= 1'b0;
        end else begin
            if (rd_en && reg_word == 4'h2)
                rx_valid <= 1'b0;

            if (rx_busy) begin
                if (rx_clk_cnt == CLK_DIV-1) begin
                    rx_clk_cnt <= 32'd0;
                    if (rx_bit_cnt == 4'd8) begin
                        rx_busy  <= 1'b0;
                        rx_valid <= 1'b1;
                    end else begin
                        rx_data <= {rx_sync2, rx_data[7:1]};
                        rx_bit_cnt <= rx_bit_cnt + 1'b1;
                    end
                end else begin
                    rx_clk_cnt <= rx_clk_cnt + 1'b1;
                end
            end else begin
                if (rx_sync2 == 1'b0) begin
                    if (rx_clk_cnt == (CLK_DIV/2)-1) begin
                        rx_clk_cnt <= 32'd0;
                        rx_bit_cnt <= 4'd0;
                        rx_busy    <= 1'b1;
                    end else begin
                        rx_clk_cnt <= rx_clk_cnt + 1'b1;
                    end
                end else begin
                    rx_clk_cnt <= 32'd0;
                end
            end
        end
    end

    assign irq_rx = rx_valid;

    always @(*) begin
        rdata = 32'h0000_0000;
        if (rd_en) begin
            case (reg_word)
                4'h0: rdata = 32'h0000_0000;
                4'h1: rdata = {31'd0, !tx_busy};
                4'h2: rdata = {rx_valid, 23'd0, rx_data};
                default: rdata = 32'h0000_0000;
            endcase
        end
    end
endmodule
