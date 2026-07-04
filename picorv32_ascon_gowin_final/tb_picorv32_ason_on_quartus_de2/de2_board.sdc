# ============================================================
# de2_board.sdc
# Timing constraints for DE2 board (Cyclone II EP2C35F672C6)
# ============================================================

# 50 MHz system clock on PIN_N2
create_clock -name CLOCK_50 -period 20.000 [get_ports {CLOCK_50}]

# Derive PLL clocks if any (none in this design)
derive_pll_clocks

# Relax all I/O timing (not critical for simulation/test)
derive_clock_uncertainty

set_false_path -from [get_ports {KEY[*]}]
set_false_path -to   [get_ports {LEDG[*]}]
set_false_path -to   [get_ports {LEDR[*]}]
set_false_path -from [get_ports {UART_RXD}]
set_false_path -to   [get_ports {UART_TXD}]
