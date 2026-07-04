`timescale 1ns/1ps
// Simple address decoder for PicoRV32 + ASCON SoC.
module bus_decoder (
    input  wire [31:0] addr,
    output wire        sel_rom,
    output wire        sel_ram,
    output wire        sel_uart,
    output wire        sel_gpio,
    output wire        sel_cmu,
    output wire        sel_ascon,
    output wire        sel_none
);
    // ROM   : 0x0000_0000 - 0x0000_FFFF
    // RAM   : 0x1000_0000 - 0x1000_FFFF
    // UART  : 0x2000_0000 - 0x2000_0FFF
    // GPIO  : 0x2000_2000 - 0x2000_2FFF
    // CMU   : 0x2000_3000 - 0x2000_3FFF, dummy in this first integration
    // ASCON : 0x2000_4000 - 0x2000_4FFF
    assign sel_rom   = (addr[31:16] == 16'h0000);
    assign sel_ram   = (addr[31:16] == 16'h1000);
    assign sel_uart  = (addr[31:12] == 20'h20000);
    assign sel_gpio  = (addr[31:12] == 20'h20002);
    assign sel_cmu   = (addr[31:12] == 20'h20003);
    assign sel_ascon = (addr[31:12] == 20'h20004);
    assign sel_none  = !(sel_rom | sel_ram | sel_uart | sel_gpio | sel_cmu | sel_ascon);
endmodule
