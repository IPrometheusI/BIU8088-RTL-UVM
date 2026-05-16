SIM ?= iverilog
RUN ?= vvp
BUILD_DIR ?= build

.PHONY: sim clean

sim:
	mkdir -p $(BUILD_DIR)
	$(SIM) -g2012 -Wall -o $(BUILD_DIR)/biu_8088_tb.vvp rtl/DUT.v tb/autocheck/tb_top.sv
	$(RUN) $(BUILD_DIR)/biu_8088_tb.vvp

clean:
	rm -rf $(BUILD_DIR) biu_8088.vcd
