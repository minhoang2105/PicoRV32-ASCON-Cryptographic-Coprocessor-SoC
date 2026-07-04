# ============================================================
# soc_top_acg525.sdc
# Timing constraint for ACG525 board wrapper.
# Clock source: CLK_G(50M) on pin T9.
# ============================================================
create_clock -name clk -period 20.000 [get_ports {clk}]
