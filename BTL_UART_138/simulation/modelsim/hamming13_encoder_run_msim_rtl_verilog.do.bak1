transcript on
if {[file exists rtl_work]} {
	vdel -lib rtl_work -all
}
vlib rtl_work
vmap work rtl_work

vlog -vlog01compat -work work +incdir+E:/Nam4Ki1/Logic/BTL_UART_138 {E:/Nam4Ki1/Logic/BTL_UART_138/hamming13_encoder.v}

vlog -vlog01compat -work work +incdir+E:/Nam4Ki1/Logic/BTL_UART_138 {E:/Nam4Ki1/Logic/BTL_UART_138/tb_full_system_13.v}

vsim -t 1ps -L altera_ver -L lpm_ver -L sgate_ver -L altera_mf_ver -L altera_lnsim_ver -L cyclonev_ver -L cyclonev_hssi_ver -L cyclonev_pcie_hip_ver -L rtl_work -L work -voptargs="+acc"  tb_full_system_13

add wave *
view structure
view signals
run -all
