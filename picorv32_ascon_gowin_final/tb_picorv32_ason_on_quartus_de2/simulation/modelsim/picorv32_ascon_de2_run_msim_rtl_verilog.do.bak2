transcript on
if {[file exists rtl_work]} {
	vdel -lib rtl_work -all
}
vlib rtl_work
vmap work rtl_work

vlog -vlog01compat -work work +incdir+D:/DoAnTotNghiep/picorv32_ascon_gowin_final/picorv32_ascon_gowin_final {D:/DoAnTotNghiep/picorv32_ascon_gowin_final/picorv32_ascon_gowin_final/ascon_top.v}
vlog -vlog01compat -work work +incdir+D:/DoAnTotNghiep/picorv32_ascon_gowin_final/picorv32_ascon_gowin_final {D:/DoAnTotNghiep/picorv32_ascon_gowin_final/picorv32_ascon_gowin_final/ascon_mmio.v}
vlog -vlog01compat -work work +incdir+D:/DoAnTotNghiep/picorv32_ascon_gowin_final/picorv32_ascon_gowin_final {D:/DoAnTotNghiep/picorv32_ascon_gowin_final/picorv32_ascon_gowin_final/gpio_mmio.v}
vlog -vlog01compat -work work +incdir+D:/DoAnTotNghiep/picorv32_ascon_gowin_final/picorv32_ascon_gowin_final {D:/DoAnTotNghiep/picorv32_ascon_gowin_final/picorv32_ascon_gowin_final/real_uart_mmio.v}
vlog -vlog01compat -work work +incdir+D:/DoAnTotNghiep/picorv32_ascon_gowin_final/picorv32_ascon_gowin_final {D:/DoAnTotNghiep/picorv32_ascon_gowin_final/picorv32_ascon_gowin_final/soc_rom.v}
vlog -vlog01compat -work work +incdir+D:/DoAnTotNghiep/picorv32_ascon_gowin_final/picorv32_ascon_gowin_final {D:/DoAnTotNghiep/picorv32_ascon_gowin_final/picorv32_ascon_gowin_final/soc_ram.v}
vlog -vlog01compat -work work +incdir+D:/DoAnTotNghiep/picorv32_ascon_gowin_final/picorv32_ascon_gowin_final {D:/DoAnTotNghiep/picorv32_ascon_gowin_final/picorv32_ascon_gowin_final/picorv32.v}
vlog -vlog01compat -work work +incdir+D:/DoAnTotNghiep/picorv32_ascon_gowin_final/picorv32_ascon_gowin_final {D:/DoAnTotNghiep/picorv32_ascon_gowin_final/picorv32_ascon_gowin_final/soc_top.v}
vlog -vlog01compat -work work +incdir+D:/DoAnTotNghiep/picorv32_ascon_gowin_final/picorv32_ascon_gowin_final/tb_picorv32_ason_on_quartus_de2 {D:/DoAnTotNghiep/picorv32_ascon_gowin_final/picorv32_ascon_gowin_final/tb_picorv32_ason_on_quartus_de2/soc_top_de2.v}

vlog -vlog01compat -work work +incdir+D:/DoAnTotNghiep/picorv32_ascon_gowin_final/picorv32_ascon_gowin_final/tb_picorv32_ason_on_quartus_de2 {D:/DoAnTotNghiep/picorv32_ascon_gowin_final/picorv32_ascon_gowin_final/tb_picorv32_ason_on_quartus_de2/tb_soc_de2.v}

vsim -t 1ps -L altera_ver -L lpm_ver -L sgate_ver -L altera_mf_ver -L altera_lnsim_ver -L cycloneii_ver -L rtl_work -L work -voptargs="+acc"  tb_soc_de2

add wave *
view structure
view signals
run -all
