`timescale 1ns/1ps
// ============================================================
// soc_top_acg525.v
// Board-level wrapper for Xiaomeige ACG525 Gowin FPGA board.
//
// This wrapper keeps the internal SoC module `soc_top` unchanged.
// It only maps board pins to the SoC ports and ties unused GPIO inputs.
//
// ACG525 pinout used:
//   CLK_G(50M) : T9
//   KEY0       : B16  -> resetn_key, active-low push button, used as resetn
//   UART TX    : V8   -> uart_tx
//   UART RX    : U8   -> uart_rx
//   LED0       : D14
//   LED1       : C14
//   LED2       : B9
//   LED3       : A9
// ============================================================
module soc_top_acg525 #(
    parameter MEMFILE = "firmware/firmware.hex",
    parameter UART_CLK_DIV = 434   // 50 MHz / 115200 baud ~= 434
)(
    input  wire       clk,
    input  wire       resetn_key,
    input  wire       uart_rx,
    output wire       uart_tx,
    output wire [3:0] led
);
    wire [31:0] gpio_in;
    wire [31:0] gpio_out;
    wire        trap;

    // KEY0 on the board is normally pulled high and goes low when pressed.
    // PicoRV32/SoC resetn is active-low reset input, so connect directly:
    //   resetn_key = 1 -> running
    //   resetn_key = 0 -> reset
    assign gpio_in = 32'h0000_0000;

    soc_top #(
        .MEMFILE(MEMFILE),
        .UART_CLK_DIV(UART_CLK_DIV)
    ) u_soc_top (
        .clk(clk),
        .resetn(resetn_key),
        .uart_rx(uart_rx),
        .uart_tx(uart_tx),
        .gpio_in(gpio_in),
        .gpio_out(gpio_out),
        .trap(trap)
    );

    // Simple status LEDs for board bring-up.
    // If your LEDs are active-low on the board, invert these assignments.
    assign led[0] = trap;          // LED0 shows CPU trap status
    assign led[1] = gpio_out[0];   // available for firmware GPIO test
    assign led[2] = gpio_out[1];
    assign led[3] = gpio_out[2];

endmodule
