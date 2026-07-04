# ============================================================
# run_modelsim_direct.do
# Chạy THẲNG trên ModelSim – KHÔNG CẦN QUARTUS COMPILE TRƯỚC
#
# Cách dùng:
#   1. Mở ModelSim
#   2. File → Change Directory → chọn thư mục này:
#      D:\DoAnTotNghiep\picorv32_ascon_gowin_final\
#          picorv32_ascon_gowin_final\tb_picorv32_ason_on_quartus_de2\
#   3. Transcript: do run_modelsim_direct.do
#   4. Xong! UART output hiện trên Transcript, Waveform tự mở.
# ============================================================

# ─── Bước 1: Tạo/Reset thư viện ────────────────────────────────────────────────
if {[file exists work]} { vdel -all -lib work }
vlib work
vmap work work

# ─── Bước 2: Compile tất cả RTL (thứ tự đúng dependency) ──────────────────────
# Đường dẫn tương đối từ thư mục này (tb_picorv32_ason_on_quartus_de2/)
# sang thư mục RTL cha (../)
set RTL ".."

echo "=== Compiling RTL files... ==="

# 1. ASCON core (chứa ascon_round + ascon_core_full + ascon_top)
vlog -work work "$RTL/ascon_top.v"

# 2. ASCON MMIO wrapper
vlog -work work "$RTL/ascon_mmio.v"

# 3. Peripherals
vlog -work work "$RTL/gpio_mmio.v"
vlog -work work "$RTL/real_uart_mmio.v"

# 4. Memory modules
vlog -work work "$RTL/soc_rom.v"
vlog -work work "$RTL/soc_ram.v"

# 5. PicoRV32 CPU
vlog -work work "$RTL/picorv32.v"

# 6. SoC top (address decoder + bus connections)
vlog -work work "$RTL/soc_top.v"

# 7. DE2 board wrapper (Top-Level Entity)
vlog -work work "soc_top_de2.v"

# 8. Testbench
vlog -work work "tb_soc_de2.v"

echo "=== Compilation done. Loading simulation... ==="

# ─── Bước 3: Load simulation ────────────────────────────────────────────────────
# +acc: cho phép xem tất cả internal signals trong Wave window
vsim -t 1ns \
     -L work \
     -voptargs="+acc" \
     work.tb_soc_de2

# ─── Bước 4: Thêm Waveform Groups ──────────────────────────────────────────────
echo "=== Adding waveforms... ==="

# ── Group 1: Clock & Reset ──────────────────────────────────────────────────────
add wave -divider "━━━ Clock & Reset ━━━"
add wave -color cyan        /tb_soc_de2/CLOCK_50
add wave -color yellow      /tb_soc_de2/KEY
add wave -color red         /tb_soc_de2/u_dut/u_soc/trap

# ── Group 2: CPU Memory Bus ─────────────────────────────────────────────────────
add wave -divider "━━━ CPU Memory Bus ━━━"
add wave -color white       /tb_soc_de2/u_dut/u_soc/mem_valid
add wave -color white       /tb_soc_de2/u_dut/u_soc/mem_ready
add wave -color cyan   -hex /tb_soc_de2/u_dut/u_soc/mem_addr
add wave -color green  -hex /tb_soc_de2/u_dut/u_soc/mem_wdata
add wave -color yellow -hex /tb_soc_de2/u_dut/u_soc/mem_rdata
add wave -color orange -hex /tb_soc_de2/u_dut/u_soc/mem_wstrb
add wave -color white       /tb_soc_de2/u_dut/u_soc/mem_instr

# ── Group 3: Address Decoder ────────────────────────────────────────────────────
add wave -divider "━━━ Address Decoder ━━━"
add wave -color cyan    /tb_soc_de2/u_dut/u_soc/sel_rom
add wave -color green   /tb_soc_de2/u_dut/u_soc/sel_ram
add wave -color yellow  /tb_soc_de2/u_dut/u_soc/sel_uart
add wave -color orange  /tb_soc_de2/u_dut/u_soc/sel_gpio
add wave -color red     /tb_soc_de2/u_dut/u_soc/sel_ascon

# ── Group 4: UART TX ────────────────────────────────────────────────────────────
add wave -divider "━━━ UART TX ━━━"
add wave -color lime    /tb_soc_de2/UART_TXD
add wave -color white   /tb_soc_de2/u_dut/u_soc/uart_ready
add wave -color cyan -hex /tb_soc_de2/u_dut/u_soc/uart_rdata

# ── Group 5: ASCON MMIO ─────────────────────────────────────────────────────────
add wave -divider "━━━ ASCON MMIO Interface ━━━"
add wave -color white       /tb_soc_de2/u_dut/u_soc/u_ascon/valid
add wave -color white       /tb_soc_de2/u_dut/u_soc/u_ascon/ready
add wave -color cyan   -hex /tb_soc_de2/u_dut/u_soc/u_ascon/off
add wave -color white       /tb_soc_de2/u_dut/u_soc/u_ascon/wr_en
add wave -color white       /tb_soc_de2/u_dut/u_soc/u_ascon/rd_en
add wave -color lime        /tb_soc_de2/u_dut/u_soc/u_ascon/core_start
add wave -color red         /tb_soc_de2/u_dut/u_soc/u_ascon/core_busy
add wave -color lime        /tb_soc_de2/u_dut/u_soc/u_ascon/core_done
add wave -color yellow      /tb_soc_de2/u_dut/u_soc/u_ascon/done_sticky
add wave -color cyan        /tb_soc_de2/u_dut/u_soc/u_ascon/tag_ok_sticky
add wave -color white  -hex /tb_soc_de2/u_dut/u_soc/u_ascon/mode_reg
add wave -color white  -unsigned /tb_soc_de2/u_dut/u_soc/u_ascon/data_len_reg
add wave -color white  -unsigned /tb_soc_de2/u_dut/u_soc/u_ascon/ad_len_reg

# ── Group 6: ASCON Core Internal ────────────────────────────────────────────────
add wave -divider "━━━ ASCON Core FSM & State ━━━"
add wave -color white            /tb_soc_de2/u_dut/u_soc/u_ascon/u_ascon_top/u_ascon_core_full/state
add wave -color cyan  -unsigned  /tb_soc_de2/u_dut/u_soc/u_ascon/u_ascon_top/u_ascon_core_full/round_cnt
add wave -color orange -unsigned /tb_soc_de2/u_dut/u_soc/u_ascon/u_ascon_top/u_ascon_core_full/perm_rounds
add wave -color white -hex       /tb_soc_de2/u_dut/u_soc/u_ascon/u_ascon_top/u_ascon_core_full/x0
add wave -color white -hex       /tb_soc_de2/u_dut/u_soc/u_ascon/u_ascon_top/u_ascon_core_full/x1
add wave -color white -hex       /tb_soc_de2/u_dut/u_soc/u_ascon/u_ascon_top/u_ascon_core_full/x2
add wave -color white -hex       /tb_soc_de2/u_dut/u_soc/u_ascon/u_ascon_top/u_ascon_core_full/x3
add wave -color white -hex       /tb_soc_de2/u_dut/u_soc/u_ascon/u_ascon_top/u_ascon_core_full/x4

# ── Group 7: ASCON Results ──────────────────────────────────────────────────────
add wave -divider "━━━ ASCON Output Results ━━━"
add wave -color lime  -hex /tb_soc_de2/u_dut/u_soc/u_ascon/tag_out_latched
add wave -color cyan  -hex /tb_soc_de2/u_dut/u_soc/u_ascon/hash_out_latched
add wave -color white -hex /tb_soc_de2/u_dut/u_soc/u_ascon/data_out_latched

# ── Group 8: GPIO / LEDs ────────────────────────────────────────────────────────
add wave -divider "━━━ GPIO / LEDs ━━━"
add wave -color yellow -hex  /tb_soc_de2/LEDR
add wave -color green        /tb_soc_de2/LEDG
add wave -color yellow  -hex /tb_soc_de2/u_dut/u_soc/gpio_out

# ─── Bước 5: Cấu hình Wave window ──────────────────────────────────────────────
configure wave -namecolwidth   260
configure wave -valuecolwidth  130
configure wave -justifyvalue   left
configure wave -signalnamewidth 1
configure wave -timelineunits  us
configure wave -gridoffset     0ns
configure wave -gridperiod     1us

# ─── Bước 6: Chạy simulation ────────────────────────────────────────────────────
echo ""
echo "================================================================"
echo " PicoRV32 + ASCON SoC – Simulation bắt đầu"
echo " CPU sẽ boot và chạy firmware ASCON test"
echo " UART output sẽ hiện trên Transcript bên dưới"
echo " Chạy 200ms simulated time..."
echo "================================================================"
echo ""

run 100ms

echo ""
echo "================================================================"
echo " Simulation xong!"
echo " - Xem UART output trên Transcript phía trên"
echo " - Xem Waveform trong Wave window"
echo " - File uart_output.log đã lưu UART output"
echo "================================================================"

wave zoom full
