# ============================================================
# run_sim_batch.do
# Chạy mô phỏng RTL tự động và thoát (dành cho scripting/CI)
# ============================================================

# ─── Bước 1: Tạo/Reset thư viện ────────────────────────────────────────────────
if {[file exists work]} { vdel -all -lib work }
vlib work
vmap work work

# ─── Bước 2: Compile tất cả RTL ────────────────────────────────────────────────
set RTL ".."
echo "=== Compiling RTL files... ==="
vlog -work work "$RTL/ascon_top.v"
vlog -work work "$RTL/ascon_mmio.v"
vlog -work work "$RTL/gpio_mmio.v"
vlog -work work "$RTL/real_uart_mmio.v"
vlog -work work "$RTL/soc_rom.v"
vlog -work work "$RTL/soc_ram.v"
vlog -work work "$RTL/picorv32.v"
vlog -work work "$RTL/soc_top.v"
vlog -work work "soc_top_de2.v"
vlog -sv -work work "tb_soc_de2.v"

echo "=== Compilation done. Loading simulation... ==="

# ─── Bước 3: Load simulation ────────────────────────────────────────────────────
vsim -t 1ns -L work -voptargs="+acc" work.tb_soc_de2

# ─── Bước 4: Chạy simulation ────────────────────────────────────────────────────
echo "=== Simulation started (500ms timeout) ==="
run 500ms

echo "=== Simulation finished. Exiting... ==="
quit -f
