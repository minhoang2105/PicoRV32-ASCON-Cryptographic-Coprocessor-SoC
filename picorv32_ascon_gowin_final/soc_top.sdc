# ============================================================
# soc_top.sdc
# Timing constraints for PicoRV32 + ASCON SoC on Gowin ACG525.
#
# Default assumption: external FPGA clock = 50 MHz.
# 50 MHz => period = 20.000 ns.
# If your board/project clock is different, change the period:
#   27 MHz  => 37.037 ns
#   25 MHz  => 40.000 ns
#   100 MHz => 10.000 ns
# ============================================================
create_clock -name clk -period 20.000 [get_ports {clk}]
