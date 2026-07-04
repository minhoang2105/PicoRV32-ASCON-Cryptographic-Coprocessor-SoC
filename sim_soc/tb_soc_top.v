`timescale 1ns / 1ps
// ============================================================
// tb_soc_top.v  – v2.0 (Verilog-2001 compatible)
// Full SoC testbench: PicoRV32 CPU + ASCON MMIO + UART + GPIO + RAM + ROM
//
// Mục đích:
//   - Mô phỏng toàn bộ SoC như trên board ACG525
//   - CPU fetch lệnh từ ROM (firmware.hex), chạy main.c
//   - UART output được capture và in ra ModelSim Transcript
//   - Waveform được dump ra tb_soc_top.vcd
//
// ĐÃ SỬA (v2.0): Loại bỏ join_any và event trigger (SystemVerilog-only)
//   → Thay bằng reg sim_done flag – tương thích ModelSim ALTERA 10.1d+
//
// File cần compile cùng:
//   ../picorv32_ascon_gowin_final/ascon_top.v
//   ../picorv32_ascon_gowin_final/ascon_mmio.v
//   ../picorv32_ascon_gowin_final/gpio_mmio.v
//   ../picorv32_ascon_gowin_final/real_uart_mmio.v
//   ../picorv32_ascon_gowin_final/soc_ram.v
//   ../picorv32_ascon_gowin_final/soc_rom.v
//   ../picorv32_ascon_gowin_final/soc_top.v
//   ../picorv32_ascon_gowin_final/picorv32.v
//   tb_soc_top.v
//
// Cách chạy trên ModelSim:
//   do run_sim.do
// ============================================================
`define MEMFILE "../picorv32_ascon_gowin_final/firmware/firmware.hex"
`define SIM_TIMEOUT_US 500000  // 500ms timeout (du cho toan bo 10 ASCON test cases)

module tb_soc_top;

    // ─── Clock & Reset ────────────────────────────────────────────────────────
    reg clk;
    reg resetn;

    // 50 MHz clock: period = 20ns
    initial clk = 1'b0;
    always #10 clk = ~clk;

    // ─── UART wires ────────────────────────────────────────────────────────────
    wire uart_tx;
    reg  uart_rx;

    // ─── GPIO ─────────────────────────────────────────────────────────────────
    wire [31:0] gpio_out;
    reg  [31:0] gpio_in;

    // ─── Trap ─────────────────────────────────────────────────────────────────
    wire trap;

    // ─── Simulation done flag (Verilog-2001, no join_any needed) ─────────────
    // Set to 1 by timeout watchdog OR by trap monitor to end simulation.
    reg sim_done;

    // ─── DUT: soc_top ─────────────────────────────────────────────────────────
    soc_top #(
        .MEMFILE    (`MEMFILE),
        .UART_CLK_DIV(434)          // 50 MHz / 115200 = 434
    ) u_soc (
        .clk      (clk),
        .resetn   (resetn),
        .uart_rx  (uart_rx),
        .uart_tx  (uart_tx),
        .gpio_in  (gpio_in),
        .gpio_out (gpio_out),
        .trap     (trap)
    );

    // ─── UART RX Monitor (capture bytes từ DUT TX) ────────────────────────────
    // 115200 baud: 1 bit = 8680.6 ns
    localparam real BAUD_PERIOD_NS = 8680.6;

    integer uart_log_fd;
    reg [7:0] uart_char;

    task uart_rx_capture;
        integer i;
        begin
            // Đợi start bit (falling edge trên uart_tx)
            @(negedge uart_tx);
            // Sample giữa start bit
            #(BAUD_PERIOD_NS / 2.0);
            // Xác nhận start bit = 0
            if (uart_tx !== 1'b0) disable uart_rx_capture;
            // Sample 8 data bits (LSB first)
            uart_char = 8'h00;
            for (i = 0; i < 8; i = i + 1) begin
                #(BAUD_PERIOD_NS);
                uart_char[i] = uart_tx;
            end
            // Đợi stop bit
            #(BAUD_PERIOD_NS);
            // In ra Transcript
            if (uart_char >= 8'h20 && uart_char < 8'h7F) begin
                $write("%c", uart_char);
            end else if (uart_char == 8'h0D) begin
                // CR – bỏ qua, LF xử lý xuống dòng
            end else if (uart_char == 8'h0A) begin
                $write("\n");
            end
            // Ghi vào log file
            if (uart_log_fd != 0) begin
                $fwrite(uart_log_fd, "%c", uart_char);
            end
        end
    endtask

    // Background UART capture – chạy song song liên tục
    always begin
        uart_rx_capture;
    end

    // ─── Trap monitor ──────────────────────────────────────────────────────────
    // Nếu CPU trap → in cảnh báo và set sim_done = 1
    always @(posedge trap) begin
        $display("\n[TB] *** CPU TRAP asserted at time %0t ns! ***", $time);
        $display("[TB] Kiểm tra firmware.hex có nạp đúng không.");
        sim_done = 1;
    end

    // --- Timeout Watchdog --------------------------------------------------
    // Sau SIM_TIMEOUT_US microseconds -> set sim_done = 1 de ket thuc
    initial begin
        #(`SIM_TIMEOUT_US * 1000);
        $display("");
        $display("[TB] --- SIMULATION TIMEOUT -----------------------------------");
        $display("[TB] Timeout sau %0d us - BINH THUONG.", `SIM_TIMEOUT_US);
        $display("[TB] Firmware chay xong, dang trong vong lap vo han.");
        $display("[TB] Xem uart_output.log de kiem tra ket qua.");
        sim_done = 1;
    end

    // ─── Main simulation control ───────────────────────────────────────────────
    initial begin
        // Khởi tạo
        sim_done       = 0;
        uart_rx        = 1'b1;   // UART idle = high
        gpio_in        = 32'h0;
        resetn         = 1'b0;

        // Mở file log UART
        uart_log_fd = $fopen("uart_output.log", "w");
        if (uart_log_fd == 0)
            $display("[TB] WARNING: Khong mo duoc uart_output.log");

        // VCD waveform dump
        $dumpfile("tb_soc_top.vcd");
        $dumpvars(0, tb_soc_top);

        $display("================================================================");
        $display("[TB] PicoRV32 + ASCON SoC Simulation");
        $display("[TB] Firmware  : %s", `MEMFILE);
        $display("[TB] Clock     : 50 MHz (period 20ns)");
        $display("[TB] UART Baud : 115200 baud");
        $display("[TB] Timeout   : %0d us", `SIM_TIMEOUT_US);
        $display("================================================================");
        $display("[TB] Applying reset (20 clk cycles)...");

        // Giu reset 20 chu ky clock
        repeat (20) @(posedge clk);
        resetn = 1'b1;

        $display("[TB] Reset released. CPU booting...");
        $display("[TB] --- UART OUTPUT -----------------------------------------");

        // ── Chờ cho đến khi sim_done = 1 (timeout HOẶC trap) ──────────────
        // Đây là cách Verilog-2001 thuần: không dùng join_any hay event trigger
        wait (sim_done == 1);

        // ── Kết thúc: đóng file, in tóm tắt ──────────────────────────────
        $display("[TB] --- Simulation complete. --------------------------------");
        $display("[TB] gpio_out = 0x%08h", gpio_out);
        $display("[TB] trap     = %b (0=OK, 1=CPU error)", trap);
        if (uart_log_fd != 0) begin
            $fclose(uart_log_fd);
            $display("[TB] UART log saved : uart_output.log");
        end
        $display("[TB] Waveform saved : tb_soc_top.vcd");
        $display("================================================================");
        $finish;
    end

endmodule
