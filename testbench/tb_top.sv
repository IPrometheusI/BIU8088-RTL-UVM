`timescale 1ns/1ps
`include "uvm_macros.svh"
import uvm_pkg::*;
import biu_pkg::*;

module tb_top;

    // ============= Clock & Reset =============
    bit CLK = 0;
    always #5 CLK = ~CLK;      // 100 MHz

    // ============= Interface =============
    BIU_if IF(CLK);

    // ============= DUT =============
    DUT dut_i (
        .CLK      (CLK),
        .RST      (IF.RST),
        .BUS_IN   (IF.BUS_IN),
        .BUS_EX   (IF.BUS_EX),
        .WR       (IF.WR),
        .RD       (IF.RD),
        .iWR      (IF.iWR),
        .iRD      (IF.iRD),
        .OP       (IF.OP),
        .SEL_Reg1 (IF.SEL_Reg1),
        .SEL_Reg2 (IF.SEL_Reg2),
        .SEL_SEG  (IF.SEL_SEG),
        .Relativo (IF.Relativo),
        .SP       (IF.SP),
        .BP       (IF.BP),
        .DI       (IF.DI),
        .SI       (IF.SI),
        .BX       (IF.BX),
        .DIR      (IF.DIR),
        .Q_ENA    (IF.Q_ENA),
        .INST     (IF.INST),
        .WR_ENA   (IF.WR_ENA),
        .DATA_REG (IF.DATA_REG),
        .IP_SUM   (IF.IP_SUM)
    );

    // ============= Reset sequence =============
    initial begin
        IF.RST = 1;
        repeat (3) @(posedge CLK);
        IF.RST = 0;
    end

    // ============= Lanzar UVM =============
    initial begin
        // pasar el interface a la base de datos
        uvm_config_db#(virtual BIU_if)::set(null, "uvm_test_top", "vif", IF);
        run_test("biu_test");
    end

endmodule

// ============= Prueba específica =============
class biu_test extends uvm_test;
    env m_env;
    `uvm_component_utils(biu_test)
    function new(string name="biu_test", uvm_component parent=null);
        super.new(name,parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        m_env = env::type_id::create("m_env", this);
    endfunction
endclass
