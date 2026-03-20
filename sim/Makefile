# Brendan Lynskey 2025
# CRC — Simulation Makefile

IVERILOG = iverilog -g2012 -Wall
VVP = vvp

RTL_DIR = ../rtl
TB_DIR = ../tb

.PHONY: all clean serial parallel_table parallel_xor

all: serial parallel_table parallel_xor

serial:
	$(IVERILOG) -o tb_serial.vvp $(RTL_DIR)/crc_pkg.sv $(RTL_DIR)/crc_serial.sv $(TB_DIR)/tb_crc_serial.sv
	$(VVP) tb_serial.vvp

parallel_table:
	$(IVERILOG) -o tb_parallel_table.vvp $(RTL_DIR)/crc_pkg.sv $(RTL_DIR)/crc_serial.sv $(RTL_DIR)/crc_parallel_table.sv $(TB_DIR)/tb_crc_parallel_table.sv
	$(VVP) tb_parallel_table.vvp

parallel_xor:
	$(IVERILOG) -o tb_parallel_xor.vvp $(RTL_DIR)/crc_pkg.sv $(RTL_DIR)/crc_serial.sv $(RTL_DIR)/crc_parallel_table.sv $(RTL_DIR)/crc_parallel_xor.sv $(TB_DIR)/tb_crc_parallel_xor.sv
	$(VVP) tb_parallel_xor.vvp

clean:
	rm -f *.vvp *.vcd
