# ============================================================
# run_sim.do
# ModelSim script để chạy PicoRV32 + ASCON SoC simulation
#
# Cách dùng:
#   Mở ModelSim → File → Change Directory → chọn thư mục sim_soc
#   Sau đó: File → Run Script → chọn run_sim.do
#   HOẶC trong ModelSim Transcript: do run_sim.do
# ============================================================

# Bước 1: Tạo thư viện làm việc
if {[file exists work]} {
    vdel -all -lib work
}
vlib work
vmap work work

# ============================================================
# Bước 2: Compile toàn bộ RTL files
# ============================================================
set RTL_DIR "../picorv32_ascon_gowin_final"

echo "Compiling RTL files..."

# ASCON core (phải compile ascon_top.v trước vì chứa ascon_round + ascon_core_full + ascon_top)
vlog -work work -sv "$RTL_DIR/ascon_top.v"

# ASCON MMIO wrapper
vlog -work work "$RTL_DIR/ascon_mmio.v"

# Peripheral IPs
vlog -work work "$RTL_DIR/gpio_mmio.v"
vlog -work work "$RTL_DIR/real_uart_mmio.v"
vlog -work work "$RTL_DIR/soc_ram.v"
vlog -work work "$RTL_DIR/soc_rom.v"

# PicoRV32 CPU
vlog -work work +define+SIMULATION "$RTL_DIR/picorv32.v"

# SoC top
vlog -work work "$RTL_DIR/soc_top.v"

# Testbench
vlog -work work "tb_soc_top.v"

echo "Compilation done."

# ============================================================
# Bước 3: Elaborate và Load simulation
# ============================================================
echo "Loading simulation..."
vsim -t 1ns \
     -L work \
     -voptargs="+acc" \
     work.tb_soc_top

# ============================================================
# Bước 4: Thêm signals vào Wave window
# ============================================================
echo "Adding waveforms..."

# Group 1: Clock & Reset
add wave -divider "── Clock & Reset ──"
add wave -color cyan          /tb_soc_top/clk
add wave -color yellow        /tb_soc_top/resetn
add wave -color red           /tb_soc_top/trap

# Group 2: PicoRV32 Memory Bus
add wave -divider "── CPU Memory Bus ──"
add wave -color white         /tb_soc_top/u_soc/mem_valid
add wave -color white         /tb_soc_top/u_soc/mem_ready
add wave -color lightblue     -hex /tb_soc_top/u_soc/mem_addr
add wave -color lightgreen    -hex /tb_soc_top/u_soc/mem_wdata
add wave -color lightyellow   -hex /tb_soc_top/u_soc/mem_rdata
add wave -color orange        -hex /tb_soc_top/u_soc/mem_wstrb
add wave -color white              /tb_soc_top/u_soc/mem_instr

# Group 3: Address Decoder
add wave -divider "── Address Decoder ──"
add wave -color cyan   /tb_soc_top/u_soc/sel_rom
add wave -color green  /tb_soc_top/u_soc/sel_ram
add wave -color yellow /tb_soc_top/u_soc/sel_uart
add wave -color orange /tb_soc_top/u_soc/sel_gpio
add wave -color red    /tb_soc_top/u_soc/sel_ascon

# Group 4: UART
add wave -divider "── UART ──"
add wave -color green   /tb_soc_top/uart_tx
add wave -color yellow  /tb_soc_top/uart_rx
add wave -color white   /tb_soc_top/u_soc/uart_ready
add wave -color cyan    -hex /tb_soc_top/u_soc/uart_rdata

# Group 5: ASCON MMIO Interface
add wave -divider "── ASCON MMIO ──"
add wave -color white    /tb_soc_top/u_soc/u_ascon/valid
add wave -color white    /tb_soc_top/u_soc/u_ascon/ready
add wave -color cyan     -hex /tb_soc_top/u_soc/u_ascon/off
add wave -color yellow   /tb_soc_top/u_soc/u_ascon/wr_en
add wave -color orange   /tb_soc_top/u_soc/u_ascon/rd_en
add wave -color green    /tb_soc_top/u_soc/u_ascon/core_start
add wave -color red      /tb_soc_top/u_soc/u_ascon/core_busy
add wave -color lime     /tb_soc_top/u_soc/u_ascon/core_done
add wave -color yellow   /tb_soc_top/u_soc/u_ascon/done_sticky
add wave -color cyan     /tb_soc_top/u_soc/u_ascon/tag_ok_sticky
add wave -color white    -hex /tb_soc_top/u_soc/u_ascon/mode_reg
add wave -color white    -unsigned /tb_soc_top/u_soc/u_ascon/data_len_reg

# Group 6: ASCON Core Internal State
add wave -divider "── ASCON Core ──"
add wave -color white   -hex /tb_soc_top/u_soc/u_ascon/u_ascon_top/u_ascon_core_full/state
add wave -color cyan    /tb_soc_top/u_soc/u_ascon/u_ascon_top/u_ascon_core_full/busy
add wave -color lime    /tb_soc_top/u_soc/u_ascon/u_ascon_top/u_ascon_core_full/done
add wave -color white   -hex /tb_soc_top/u_soc/u_ascon/u_ascon_top/u_ascon_core_full/x0
add wave -color white   -hex /tb_soc_top/u_soc/u_ascon/u_ascon_top/u_ascon_core_full/x1
add wave -color white   -hex /tb_soc_top/u_soc/u_ascon/u_ascon_top/u_ascon_core_full/x2
add wave -color white   -hex /tb_soc_top/u_soc/u_ascon/u_ascon_top/u_ascon_core_full/x3
add wave -color white   -hex /tb_soc_top/u_soc/u_ascon/u_ascon_top/u_ascon_core_full/x4
add wave -color yellow  -unsigned /tb_soc_top/u_soc/u_ascon/u_ascon_top/u_ascon_core_full/round_cnt
add wave -color orange  -unsigned /tb_soc_top/u_soc/u_ascon/u_ascon_top/u_ascon_core_full/perm_rounds

# Group 7: ASCON Results (latched)
add wave -divider "── ASCON Results ──"
add wave -color lime    -hex /tb_soc_top/u_soc/u_ascon/tag_out_latched
add wave -color cyan    -hex /tb_soc_top/u_soc/u_ascon/hash_out_latched
add wave -color white   -hex /tb_soc_top/u_soc/u_ascon/data_out_latched

# Group 8: GPIO
add wave -divider "── GPIO ──"
add wave -color yellow  -hex /tb_soc_top/gpio_out

# ============================================================
# Bước 5: Cấu hình Wave window
# ============================================================
configure wave -namecolwidth  250
configure wave -valuecolwidth 120
configure wave -justifyvalue  left
configure wave -signalnamewidth 1
configure wave -timelineunits us

# ============================================================
# Bước 6: Chạy simulation
# ============================================================
echo ""
echo "================================================================"
echo " Running simulation..."
echo " UART output will appear in Transcript window below."
echo " Timeout: 600ms simulated time (TB timeout: 500ms)"
echo "================================================================"
echo ""

run 600ms

echo ""
echo "================================================================"
echo " Simulation finished."
echo " - Waveform saved to: tb_soc_top.vcd"
echo " - UART log saved to: uart_output.log"
echo "================================================================"

# Zoom wave to fit
wave zoom full
