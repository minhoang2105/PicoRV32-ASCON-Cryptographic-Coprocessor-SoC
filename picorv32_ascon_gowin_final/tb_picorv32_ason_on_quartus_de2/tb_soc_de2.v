`timescale 1ns / 1ps
// ============================================================
// tb_soc_de2.v  - v3.0
// Testbench PicoRV32 + ASCON SoC (Quartus DE2 RTL Simulation)
//
// FIX v3:
//   1. Dung ASCII thuan tuy (khong UTF-8) de tranh loi ki tu tren ModelSim
//   2. Tang timeout: 25ms -> 100ms (du cho tat ca test cases)
//      Tinh toan: ~600 chars UART x 86.8us/char = 52ms + margin = 100ms
//   3. Auto-stop khi firmware in "================================" lan cuoi
//      (khong can doi het timeout)
// ============================================================

// Duong dan TUYET DOI den firmware.hex
`define MEMFILE "D:/DoAnTotNghiep/picorv32_ascon_gowin_final/picorv32_ascon_gowin_final/firmware/firmware.hex"

// Timeout: 100ms = 100000 us (du cho toan bo HASH + XOF + ENC + DEC + AEAD)
`define SIM_TIMEOUT_US 500000

module tb_soc_de2;

    // --- Signals ---
    reg        CLOCK_50;
    reg  [3:0] KEY;
    wire [8:0] LEDG;
    wire [17:0] LEDR;
    wire       UART_TXD;
    reg        UART_RXD;

    // --- 50 MHz clock ---
    initial CLOCK_50 = 0;
    always  #10 CLOCK_50 = ~CLOCK_50;  // period = 20ns -> 50 MHz

    // --- DUT ---
    soc_top_de2 #(
        .MEMFILE      (`MEMFILE),
        .UART_CLK_DIV (434)        // 50 MHz / 115200 = 434
    ) u_dut (
        .CLOCK_50(CLOCK_50),
        .KEY     (KEY),
        .LEDG    (LEDG),
        .LEDR    (LEDR),
        .UART_TXD(UART_TXD),
        .UART_RXD(UART_RXD)
    );

    // --- UART RX Monitor ---
    // 115200 baud -> 1 bit period = 8680.6 ns
    localparam real BIT_NS = 1_000_000_000.0 / 115200.0;

    integer uart_fd;
    integer char_count;
    integer line_char_count;   // dem ki tu trong dong hien tai
    reg [7:0] rx_byte;

    // Buffer de detect chuoi ket thuc "================================"
    // Firmware in dong nay 2 lan: dau va cuoi
    integer eq_count;          // so '=' lien tiep
    integer done_lines;        // so lan in dong "====..." (>=16 '=')

    // Capture task: decode 1 UART byte (8N1)
    task capture_uart_byte;
        integer i;
        begin
            @(negedge UART_TXD);
            #(BIT_NS * 0.5);
            if (UART_TXD !== 1'b0) disable capture_uart_byte;
            rx_byte = 8'h00;
            for (i = 0; i < 8; i = i + 1) begin
                #(BIT_NS);
                rx_byte[i] = UART_TXD;
            end
            #(BIT_NS);  // stop bit
            char_count = char_count + 1;

            // In ra Transcript
            if (rx_byte >= 8'h20 && rx_byte < 8'h7F)
                $write("%c", rx_byte);
            else if (rx_byte == 8'h0A)
                $write("\n");

            // Ghi vao log file
            if (uart_fd) $fwrite(uart_fd, "%c", rx_byte);

            // Detect chuoi "================================" cuoi firmware
            if (rx_byte == 8'h3D) begin  // '='
                eq_count = eq_count + 1;
            end else begin
                if (eq_count >= 16) begin
                    // Da in xong mot dong dau "====..."
                    done_lines = done_lines + 1;
                    $display("[TB-DEBUG] done_lines incremented to %0d, eq_count=%0d at time %0t ns", done_lines, eq_count, $time);
                end
                eq_count = 0;
            end
        end
    endtask

    // UART monitor - chay song song
    always begin
        capture_uart_byte;
    end

    // Auto-stop: khi firmware in xong dong "===..." LAN 2 (tổng cộng 4 dòng bao gồm cả banner)
    always @* begin
        if (done_lines >= 4) begin
            // Firmware da chay xong tat ca test, dung simulation som
            #(BIT_NS * 20);  // doi 20 bit nua de UART flush xong
            $display("");
            $display("[TB] Firmware finished! Auto-stop (saved %0d us)",
                     `SIM_TIMEOUT_US - ($time/1000));
            #1;
            // Khong the goi $finish tu always @*, dung flag de bao cho initial
        end
    end

    // Flag de dung simulation khi firmware xong
    reg firmware_done;
    initial firmware_done = 0;
    always @* begin
        if (done_lines >= 4) firmware_done = 1;
    end

    // --- Trap monitor ---
    always @(posedge u_dut.u_soc.trap) begin
        $display("\n[TB-ERROR] *** CPU TRAP at time %0t ns! ***", $time);
        $display("[TB-ERROR] Check MEMFILE path: %s", `MEMFILE);
    end

    // --- Main control ---
    initial begin
        KEY        = 4'hF;
        UART_RXD   = 1'b1;
        char_count = 0;
        eq_count   = 0;
        done_lines = 0;

        // Mo file log
        uart_fd = $fopen("uart_output.log", "w");
        if (uart_fd == 0)
            $display("[TB] WARNING: Cannot create uart_output.log");

        // Banner - chi dung ASCII
        $display("==============================================================");
        $display("[TB] PicoRV32 + ASCON SoC - Quartus DE2 RTL Simulation v3.0");
        $display("[TB] MEMFILE  : %s", `MEMFILE);
        $display("[TB] Clock    : 50 MHz | Baud: 115200");
        $display("[TB] Timeout  : %0d us", `SIM_TIMEOUT_US);
        $display("[TB] Tests    : RAM + HASH-256 + XOF-128 + AEAD-ENC + AEAD-DEC");
        $display("==============================================================");

        // --- Reset sequence ---
        $display("[TB] Asserting reset (KEY[0]=0)...");
        KEY[0] = 1'b0;
        repeat (50) @(posedge CLOCK_50);  // 50 cycles = 1us
        KEY[0] = 1'b1;
        $display("[TB] Reset released. CPU booting...");
        $display("[TB] --- UART OUTPUT -------------------------------------------");

        // --- Cho firmware chay xong hoac timeout ---
        fork
            // Nhanh 1: timeout toi da
            begin
                #(`SIM_TIMEOUT_US * 1000);
                $display("\n[TB] TIMEOUT hit - firmware may need more time");
            end
            // Nhanh 2: auto-stop khi firmware done
            begin
                wait(firmware_done == 1);
                #(BIT_NS * 30);  // doi UART flush xong hoan toan
            end
        join_any
        disable fork;

        // --- Ket qua cuoi ---
        $display("");
        $display("[TB] --- END OF CAPTURE ----------------------------------------");
        $display("[TB] Total UART chars captured  : %0d", char_count);
        $display("[TB] LEDG = %b (bit0=trap, bit1+=gpio)", LEDG);
        $display("[TB] LEDR[7:0] = %b (gpio_out)", LEDR[7:0]);
        if (LEDG[0])
            $display("[TB] STATUS: CPU TRAP detected!");
        else
            $display("[TB] STATUS: CPU running normally (no trap)");

        if (uart_fd) begin
            $fclose(uart_fd);
            $display("[TB] UART log saved to: uart_output.log");
        end
        $display("==============================================================");
        $finish;
    end

endmodule
