# ============================================================
# msim_setup.tcl
# ModelSim setup script – Quartus tự generate file này khi
# bạn chạy "Run RTL Simulation". Script này THAY THẾ/BỔ SUNG
# cho file tự generate để thêm waveform tự động.
#
# Cách dùng sau khi Quartus generate simulation files:
#   ModelSim Transcript: do msim_setup.tcl
# ============================================================

proc ensure_lib { lib } {
    if {![file isdirectory $lib]} {
        vlib $lib
        vmap $lib $lib
    }
}

# ─── Thư viện ─────────────────────────────────────────────────────────────────
ensure_lib work

# ─── Compile RTL (thứ tự đúng theo dependency) ────────────────────────────────
# Working dir khi Quartus link sang ModelSim = <project>/simulation/modelsim/
set RTL "../../"

vlog -work work -sv "$RTL/ascon_top.v"
vlog -work work     "$RTL/ascon_mmio.v"
vlog -work work     "$RTL/gpio_mmio.v"
vlog -work work     "$RTL/real_uart_mmio.v"
vlog -work work     "$RTL/soc_ram.v"
vlog -work work     "$RTL/soc_rom.v"
vlog -work work     "$RTL/picorv32.v"
vlog -work work     "$RTL/soc_top.v"
vlog -work work     "$RTL/tb_picorv32_ason_on_quartus_de2/soc_top_de2.v"
vlog -work work     "$RTL/tb_picorv32_ason_on_quartus_de2/tb_soc_de2.v"

# ─── Load simulation ──────────────────────────────────────────────────────────
vsim -t 1ns -L work -voptargs="+acc" work.tb_soc_de2

# ─── Waveform Groups ──────────────────────────────────────────────────────────
add wave -divider "── Clock & Reset ──"
add wave -color cyan   /tb_soc_de2/CLOCK_50
add wave -color yellow /tb_soc_de2/KEY
add wave -color red    /tb_soc_de2/u_dut/u_soc/trap

add wave -divider "── CPU Memory Bus ──"
add wave -color white  /tb_soc_de2/u_dut/u_soc/mem_valid
add wave -color white  /tb_soc_de2/u_dut/u_soc/mem_ready
add wave -color cyan   -hex /tb_soc_de2/u_dut/u_soc/mem_addr
add wave -color green  -hex /tb_soc_de2/u_dut/u_soc/mem_wdata
add wave -color yellow -hex /tb_soc_de2/u_dut/u_soc/mem_rdata
add wave -color orange -hex /tb_soc_de2/u_dut/u_soc/mem_wstrb
add wave -color white       /tb_soc_de2/u_dut/u_soc/mem_instr

add wave -divider "── Address Decoder ──"
add wave -color cyan   /tb_soc_de2/u_dut/u_soc/sel_rom
add wave -color green  /tb_soc_de2/u_dut/u_soc/sel_ram
add wave -color yellow /tb_soc_de2/u_dut/u_soc/sel_uart
add wave -color orange /tb_soc_de2/u_dut/u_soc/sel_gpio
add wave -color red    /tb_soc_de2/u_dut/u_soc/sel_ascon

add wave -divider "── UART TX ──"
add wave -color lime  /tb_soc_de2/UART_TXD
add wave -color white /tb_soc_de2/u_dut/u_soc/uart_ready

add wave -divider "── ASCON MMIO ──"
add wave -color white    /tb_soc_de2/u_dut/u_soc/u_ascon/valid
add wave -color white    /tb_soc_de2/u_dut/u_soc/u_ascon/ready
add wave -color cyan  -hex /tb_soc_de2/u_dut/u_soc/u_ascon/off
add wave -color lime     /tb_soc_de2/u_dut/u_soc/u_ascon/core_start
add wave -color red      /tb_soc_de2/u_dut/u_soc/u_ascon/core_busy
add wave -color lime     /tb_soc_de2/u_dut/u_soc/u_ascon/core_done
add wave -color yellow   /tb_soc_de2/u_dut/u_soc/u_ascon/done_sticky
add wave -color cyan     /tb_soc_de2/u_dut/u_soc/u_ascon/tag_ok_sticky
add wave -color white -hex /tb_soc_de2/u_dut/u_soc/u_ascon/mode_reg

add wave -divider "── ASCON Core FSM ──"
add wave -color white /tb_soc_de2/u_dut/u_soc/u_ascon/u_ascon_top/u_ascon_core_full/state
add wave -color cyan  -unsigned /tb_soc_de2/u_dut/u_soc/u_ascon/u_ascon_top/u_ascon_core_full/round_cnt
add wave -color white -hex /tb_soc_de2/u_dut/u_soc/u_ascon/u_ascon_top/u_ascon_core_full/x0
add wave -color white -hex /tb_soc_de2/u_dut/u_soc/u_ascon/u_ascon_top/u_ascon_core_full/x1
add wave -color white -hex /tb_soc_de2/u_dut/u_soc/u_ascon/u_ascon_top/u_ascon_core_full/x2
add wave -color white -hex /tb_soc_de2/u_dut/u_soc/u_ascon/u_ascon_top/u_ascon_core_full/x3
add wave -color white -hex /tb_soc_de2/u_dut/u_soc/u_ascon/u_ascon_top/u_ascon_core_full/x4

add wave -divider "── ASCON Results ──"
add wave -color lime  -hex /tb_soc_de2/u_dut/u_soc/u_ascon/tag_out_latched
add wave -color cyan  -hex /tb_soc_de2/u_dut/u_soc/u_ascon/hash_out_latched
add wave -color white -hex /tb_soc_de2/u_dut/u_soc/u_ascon/data_out_latched

add wave -divider "── GPIO / LEDs ──"
add wave -color yellow -hex /tb_soc_de2/LEDR
add wave -color green       /tb_soc_de2/LEDG

# ─── Configure wave window ─────────────────────────────────────────────────────
configure wave -namecolwidth  260
configure wave -valuecolwidth 120
configure wave -justifyvalue  left
configure wave -signalnamewidth 1
configure wave -timelineunits us

# ─── Run ──────────────────────────────────────────────────────────────────────
echo ""
echo "============================================================"
echo " Running simulation 200ms – watch Transcript for UART output"
echo "============================================================"
echo ""

run 200ms
wave zoom full
