`timescale 1ns/1ps
// ============================================================
// soc_top.v
// Minimal PicoRV32 SoC for ASCON accelerator integration.
//
// Blocks:
//   PicoRV32 CPU
//   ROM  @ 0x0000_0000
//   RAM  @ 0x1000_0000
//   UART @ 0x2000_0000
//   GPIO @ 0x2000_2000
//   CMU  @ 0x2000_3000, dummy region in this version
//   ASCON MMIO @ 0x2000_4000
//
// Gowin warning note:
//   The address decoder is intentionally written inline instead of
//   instantiating a separate bus_decoder module. This avoids harmless
//   "module bus_decoder swept in optimizing" messages after synthesis.
// ============================================================
module soc_top #(
    parameter MEMFILE        = "",
    parameter UART_CLK_DIV   = 434,
    parameter ROM_ADDR_WIDTH = 14,  // default 14 = 64KB (Gowin). DE2: use 11 = 8KB
    parameter RAM_ADDR_WIDTH = 14,  // default 14 = 64KB (Gowin). DE2: use 11 = 8KB
    // STACK_TOP must be (RAM_BASE + RAM_SIZE - 4)
    // RAM_BASE=0x10000000, RAM_SIZE = 4 << RAM_ADDR_WIDTH
    // Gowin (14): 0x10000000 + 0x10000 - 4 = 0x1000_FFFC
    // DE2   (11): 0x10000000 + 0x02000 - 4 = 0x1000_1FFC
    parameter STACK_TOP      = 32'h1000_FFFC
)(
    input  wire        clk,
    input  wire        resetn,
    input  wire        uart_rx,
    output wire        uart_tx,
    input  wire [31:0] gpio_in,
    output wire [31:0] gpio_out,
    output wire        trap
);
    wire        mem_valid;
    wire        mem_instr;
    wire        mem_ready;
    wire [31:0] mem_addr;
    wire [31:0] mem_wdata;
    wire [3:0]  mem_wstrb;
    wire [31:0] mem_rdata;

    wire sel_rom;
    wire sel_ram;
    wire sel_uart;
    wire sel_gpio;
    wire sel_cmu;
    wire sel_ascon;
    wire sel_none;

    wire rom_ready;
    wire ram_ready;
    wire uart_ready;
    wire gpio_ready;
    wire ascon_ready;

    wire [31:0] rom_rdata;
    wire [31:0] ram_rdata;
    wire [31:0] uart_rdata;
    wire [31:0] gpio_rdata;
    wire [31:0] ascon_rdata;

    wire uart_irq;

    // ------------------------------------------------------------
    // Inline memory map decoder
    // ------------------------------------------------------------
    // ROM   : 0x0000_0000 - 0x0000_FFFF
    // RAM   : 0x1000_0000 - 0x1000_FFFF
    // UART  : 0x2000_0000 - 0x2000_0FFF
    // GPIO  : 0x2000_2000 - 0x2000_2FFF
    // CMU   : 0x2000_3000 - 0x2000_3FFF
    // ASCON : 0x2000_4000 - 0x2000_4FFF
    assign sel_rom   = (mem_addr[31:16] == 16'h0000);
    assign sel_ram   = (mem_addr[31:16] == 16'h1000);
    assign sel_uart  = (mem_addr[31:12] == 20'h20000);
    assign sel_gpio  = (mem_addr[31:12] == 20'h20002);
    assign sel_cmu   = (mem_addr[31:12] == 20'h20003);
    assign sel_ascon = (mem_addr[31:12] == 20'h20004);
    assign sel_none  = !(sel_rom | sel_ram | sel_uart | sel_gpio | sel_cmu | sel_ascon);

    // Dummy CMU region: this first integration keeps all clocks enabled.
    wire cmu_ready = mem_valid && sel_cmu;
    wire [31:0] cmu_rdata = 32'h0000_0007;

    assign mem_ready = (sel_rom   && rom_ready)   |
                       (sel_ram   && ram_ready)   |
                       (sel_uart  && uart_ready)  |
                       (sel_gpio  && gpio_ready)  |
                       (sel_cmu   && cmu_ready)   |
                       (sel_ascon && ascon_ready) |
                       (sel_none  && mem_valid);

    assign mem_rdata = sel_rom   ? rom_rdata   :
                       sel_ram   ? ram_rdata   :
                       sel_uart  ? uart_rdata  :
                       sel_gpio  ? gpio_rdata  :
                       sel_cmu   ? cmu_rdata   :
                       sel_ascon ? ascon_rdata :
                       32'h0000_0000;

    // Unused PCPI outputs are tied to local wires so Gowin does not
    // report them as open top-level-like outputs.
    
    wire        pcpi_valid_unused;
    wire [31:0] pcpi_insn_unused;
    wire [31:0] pcpi_rs1_unused;
    wire [31:0] pcpi_rs2_unused;

    picorv32 #(
        .PROGADDR_RESET   (32'h0000_0000),
        .PROGADDR_IRQ     (32'h0000_0010),
        .STACKADDR        (STACK_TOP),   // parameterized: Gowin=0x1000_FFFC, DE2=0x1000_1FFC

        // Keep PicoRV32 as a standard RV32I CPU.
        .ENABLE_COUNTERS  (0),
        .ENABLE_COUNTERS64(0),
        .ENABLE_REGS_16_31(1),
        .ENABLE_REGS_DUALPORT(0), // Modified for Area optimization: 1 -> 0

        .COMPRESSED_ISA   (0),
        .BARREL_SHIFTER   (0),

        // Do not use hardware MUL/DIV in this first SoC version.
        // Firmware must be compiled with -march=rv32i -mabi=ilp32.
        .ENABLE_MUL       (0),
        .ENABLE_FAST_MUL  (0),
        .ENABLE_DIV       (0),

        // IMPORTANT:
        // Enable PCPI only to make PicoRV32 drive PCPI output ports cleanly
        // in Gowin synthesis. We still do not attach any PCPI coprocessor.
        // ASCON remains a memory-mapped accelerator.
        .ENABLE_PCPI      (0), // Modified for Area optimization: 1 -> 0

        // IRQ/Trace are disabled in this minimal SoC.
        .ENABLE_IRQ       (0),
        .ENABLE_TRACE     (0)
    ) u_cpu (
        .clk        (clk),
        .resetn     (resetn),
        .trap       (trap),

        .mem_valid  (mem_valid),
        .mem_instr  (mem_instr),
        .mem_ready  (mem_ready),
        .mem_addr   (mem_addr),
        .mem_wdata  (mem_wdata),
        .mem_wstrb  (mem_wstrb),
        .mem_rdata  (mem_rdata),

        // Look-ahead memory interface is not used.
        .mem_la_read (),
        .mem_la_write(),
        .mem_la_addr (),
        .mem_la_wdata(),
        .mem_la_wstrb(),

        // PCPI outputs are connected to dummy wires.
        // PCPI inputs are tied inactive.
        .pcpi_valid (pcpi_valid_unused),
        .pcpi_insn  (pcpi_insn_unused),
        .pcpi_rs1   (pcpi_rs1_unused),
        .pcpi_rs2   (pcpi_rs2_unused),
        .pcpi_wr    (1'b0),
        .pcpi_rd    (32'h0000_0000),
        .pcpi_wait  (1'b0),
        .pcpi_ready (1'b0),

        // IRQ disabled.
        .irq        (32'h0000_0000),
        .eoi        (),

        // Trace disabled.
        .trace_valid(),
        .trace_data ()
    );

    soc_rom #(
        .MEMFILE   (MEMFILE),
        .ADDR_WIDTH(ROM_ADDR_WIDTH)
    ) u_rom (
        .clk  (clk),
        .valid(mem_valid && sel_rom),
        .addr (mem_addr),
        .ready(rom_ready),
        .rdata(rom_rdata)
    );

    soc_ram #(
        .ADDR_WIDTH(RAM_ADDR_WIDTH)
    ) u_ram (
        .clk(clk),
        .resetn(resetn),
        .valid(mem_valid && sel_ram),
        .addr(mem_addr),
        .wdata(mem_wdata),
        .wstrb(mem_wstrb),
        .ready(ram_ready),
        .rdata(ram_rdata)
    );

    real_uart_mmio #(
        .CLK_DIV(UART_CLK_DIV)
    ) u_uart (
        .clk(clk),
        .resetn(resetn),
        .valid(mem_valid && sel_uart),
        .addr(mem_addr),
        .wdata(mem_wdata),
        .wstrb(mem_wstrb),
        .ready(uart_ready),
        .rdata(uart_rdata),
        .uart_tx(uart_tx),
        .uart_rx(uart_rx),
        .irq_rx(uart_irq)
    );

    gpio_mmio u_gpio (
        .clk(clk),
        .resetn(resetn),
        .valid(mem_valid && sel_gpio),
        .addr(mem_addr),
        .wdata(mem_wdata),
        .wstrb(mem_wstrb),
        .ready(gpio_ready),
        .rdata(gpio_rdata),
        .gpio_in(gpio_in),
        .gpio_out(gpio_out)
    );

    ascon_mmio #(
        .MAX_BYTES(8)   // Reduced from 16 (previously 32/128) for the Ultra-Lightweight variant.
                          // This saves maximum registers and associated muxes.
    ) u_ascon (
        .clk(clk),
        .core_clk(clk),
        .resetn(resetn),
        .valid(mem_valid && sel_ascon),
        .addr(mem_addr),
        .wdata(mem_wdata),
        .wstrb(mem_wstrb),
        .ready(ascon_ready),
        .rdata(ascon_rdata)
    );

endmodule
