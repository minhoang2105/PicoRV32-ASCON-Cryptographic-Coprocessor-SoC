`timescale 1ns / 1ps
// ============================================================
// soc_top_de2.v
// Board-level wrapper cho Altera DE2 (Cyclone II EP2C35F672C6)
//
// Memory sizing giải thích:
//   EP2C35F672C6 chỉ có 105 M4K blocks (mỗi M4K = 4096 bit = 512 bytes)
//   Tổng BRAM = 105 × 512 bytes = 52.5 KB
//
//   ADDR_WIDTH=14 → 16384 words × 32-bit = 512KB/module → CẦN 128 M4K/module ← QUÁ LỚN!
//   ADDR_WIDTH=11 → 2048  words × 32-bit = 8KB/module   → CẦN 16  M4K/module ← FIT!
//
//   ROM: ADDR_WIDTH=11 (8KB) → 16 M4K blocks  (firmware 713 words = 2.8KB, dư nhiều)
//   RAM: ADDR_WIDTH=11 (8KB) → 16 M4K blocks  (stack + data, đủ dùng)
//   TỔNG: 32 M4K blocks ← fit trong 105 M4K của EP2C35!
//
// STACKADDR phải khớp với RAM_ADDR_WIDTH:
//   RAM_BASE = 0x1000_0000, size = 2048 words = 0x2000 bytes
//   Stack top = 0x1000_0000 + 0x2000 - 4 = 0x1000_1FFC
// ============================================================
module soc_top_de2 #(
    parameter MEMFILE       = "firmware/firmware.hex",
    parameter UART_CLK_DIV  = 434,    // 50 MHz / 115200 = 434
    parameter ROM_ADDR_WIDTH = 11,    // 2048 words = 8KB → 16 M4K (fits DE2)
    parameter RAM_ADDR_WIDTH = 11     // 2048 words = 8KB → 16 M4K (fits DE2)
)(
    input  wire        CLOCK_50,
    input  wire [3:0]  KEY,
    output wire [8:0]  LEDG,
    output wire [17:0] LEDR,
    output wire        UART_TXD,
    input  wire        UART_RXD
);
    wire [31:0] gpio_in;
    wire [31:0] gpio_out;
    wire        trap;

    // KEY[0] = resetn, active-low (nhấn = reset, thả = run)
    wire resetn = KEY[0];

    assign gpio_in = 32'h0000_0000;

    soc_top #(
        .MEMFILE        (MEMFILE),
        .UART_CLK_DIV   (UART_CLK_DIV),
        .ROM_ADDR_WIDTH (ROM_ADDR_WIDTH),
        .RAM_ADDR_WIDTH (RAM_ADDR_WIDTH),
        // Stack top = RAM_BASE + RAM_SIZE - 4
        // = 0x1000_0000 + (4 << 11) - 4 = 0x1000_0000 + 0x2000 - 4 = 0x1000_1FFC
        .STACK_TOP      (32'h1000_1FFC)
    ) u_soc (
        .clk     (CLOCK_50),
        .resetn  (resetn),
        .uart_rx (UART_RXD),
        .uart_tx (UART_TXD),
        .gpio_in (gpio_in),
        .gpio_out(gpio_out),
        .trap    (trap)
    );

    // LEDs
    assign LEDR[7:0]  = gpio_out[7:0];
    assign LEDR[17:8] = 10'b0;
    assign LEDG[0]    = trap;             // Sáng nếu CPU trap
    assign LEDG[8:1]  = 8'b0;

endmodule

