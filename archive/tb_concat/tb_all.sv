`timescale 1ns/1ps






///////////////////////////////////////////////////////////////////////
//
//  interface.v
//  
//  This module act as bridge between DUT and tester
//
///////////////////////////////////////////////////////////////////////
interface BIU_interface;

    /*
        logic     -> funciona como wire o reg pero tiene 4 estados
        byte      -> 8 bits con signo tiene 
        bit       -> un solo bit tiene 2 estados
        int       -> 32 bits de longitud
        short int -> 16 bits
        long int  -> 64 bits
    */

    //Definiciones de señales
    logic CLK, RST;
    
    logic [7:0] BUS_IN, BUS_EX;
    logic WR, RD;
    logic iWR, iRD;

    logic [2:0] OP, SEL_Reg1, SEL_Reg2;
    logic [1:0] SEL_SEG;

    //Registers
    logic [15:0] SP, BP, DI, SI, BX, Relativo;
    logic [15:0] CS, ES, SS, DS, IP;
    logic [31:0] INST;

    logic WR_ENA, Q_ENA, IP_SUM;
    logic [15:0] DATA_REG;

   logic [19:0] DIR;

   typedef enum bit[1:0] { mult_op = 2'b00, 
                            divi_op = 2'b01, 
                            no_op = 2'b10, 
                            rst_op = 2'b11} operacion_t;

    //Declaración inicial de Reloj
    initial begin 
        CLK = 0;
        forever begin
            #10 CLK = ~CLK;
        end
    end
endinterface


interface BIU_if (input bit CLK);

    // ========= RESET =========
    logic RST;

    // ========= BUFFER =========
    tri   [7:0] BUS_IN , BUS_EX;
    logic       WR, RD, iWR, iRD;

    // ========= GEN_DIR / ALU =========
    logic [2:0] OP, SEL_Reg1, SEL_Reg2;
    logic [1:0] SEL_SEG;
    logic [15:0] Relativo, SP, BP, DI, SI, BX;
    logic [19:0] DIR;

    // ========= COLA DE INSTRUCCIÓN =========
    logic        Q_ENA;
    logic [7:0]  INST;

    // ========= SEG_Bank =========
    logic        WR_ENA;
    logic [15:0] DATA_REG;    // Dato a escribir en segmento
    logic        IP_SUM;      // Incrementa IP

    // ----------- clocking block ------------
    clocking cb @(posedge CLK);
        default input #1ns output #0ns;
        // señales manejadas por el DRIVER
        output WR, RD, iWR, iRD, Q_ENA, WR_ENA, OP,
               SEL_SEG, SEL_Reg1, SEL_Reg2,
               Relativo, SP, BP, DI, SI, BX,
               DATA_REG, IP_SUM;
        inout  BUS_IN, BUS_EX;

        // señales leídas por el MONITOR / SCOREBOARD
        input  DIR, INST;
    endclocking

    // ----------- modports ------------
    modport drv (clocking cb, output CLK, RST);
    modport mon (clocking cb, input  CLK, RST);

endinterface
package biu_pkg;
    import uvm_pkg::*;

    // ----------------- Transacción -----------------
    typedef struct packed {
        bit [7:0]  data_byte;        // byte que va al BUS_IN
        bit        write_byte;       // 1 → pulsar WR
        bit        read_byte;        // 1 → pulsar RD
        bit [2:0]  op;
        bit [1:0]  sel_seg;
        bit [15:0] offset;
    } biu_txn_t;

    // ----------------- Cobertura -------------------
    class cg_ops;
        covergroup ops_cg;
            coverpoint op        { bins all[8] = {[0:7]}; }
            coverpoint sel_seg   { bins all[4] = {[0:3]}; }
            cross op, sel_seg;
        endgroup
        function new();
            ops_cg = new;
        endfunction
    endclass

endpackage
class driver extends uvm_component;
    uvm_blocking_get_port #(biu_txn_t)  inbox;
    virtual BIU_if.drv vif;

    `uvm_component_utils(driver)

    function new(string name, uvm_component parent);
        super.new(name, parent);
        inbox = new("inbox", this);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        if (!uvm_config_db#(virtual BIU_if.drv)::get(this, "", "vif", vif))
            `uvm_fatal("DRV", "No se configuró el virtual interface");
    endfunction

    virtual task run_phase(uvm_phase phase);
        biu_txn_t t;
        forever begin
            inbox.get(t);
            // *** escribir en BUS_IN (tri-state) ***
            vif.cb.BUS_IN <= 8'hZZ;
            if (t.write_byte) begin
                vif.cb.BUS_IN <= t.data_byte;
                vif.cb.WR     <= 1'b1;
                @(vif.cb);              // 1 ciclo
                vif.cb.WR     <= 1'b0;
                vif.cb.BUS_IN <= 8'hZZ; // liberar bus
            end

            // *** ejemplo de manejo de selectores ***
            vif.cb.OP       <= t.op;
            vif.cb.SEL_SEG  <= t.sel_seg;
            vif.cb.Relativo <= t.offset;

            // Pulse Q_ENA para capturar en la cola
            vif.cb.Q_ENA    <= 1'b1;
            @(vif.cb);
            vif.cb.Q_ENA    <= 1'b0;
        end
    endtask
endclass
class env extends uvm_env;
    generator   gen;
    driver      drv;
    monitor     mon;
    scoreboard  scb;

    uvm_tlm_fifo #(biu_txn_t)   tlm_fifo;

    `uvm_component_utils(env)

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        tlm_fifo = new("tlm_fifo", this);

        gen = generator ::type_id::create("gen", this);
        drv = driver    ::type_id::create("drv", this);
        mon = monitor   ::type_id::create("mon", this);
        scb = scoreboard::type_id::create("scb", this);

        // conexiones TLM
        gen.outbox.connect(tlm_fifo.put_export);
        drv.inbox.connect(tlm_fifo.get_export);
        mon.ap.connect(scb.in);
    endfunction

    virtual function void connect_phase(uvm_phase phase);
        // pasa el virtual interface
        virtual BIU_if vif;
        if (!uvm_config_db#(virtual BIU_if)::get(this, "uvm_test_top", "vif", vif))
            `uvm_fatal("ENV", "No se encontró el VIF")

        uvm_config_db#(virtual BIU_if.drv)::set(this, "*drv", "vif", vif);
        uvm_config_db#(virtual BIU_if.mon)::set(this, "*mon", "vif", vif);
    endfunction
endclass
`include "uvm_macros.svh"
import uvm_pkg::*;
import biu_pkg::*;

class generator extends uvm_component;
    uvm_blocking_put_port #(biu_txn_t)  outbox;
    rand biu_txn_t tx;
    cg_ops        cov;

    `uvm_component_utils(generator)

    function new(string name, uvm_component parent);
        super.new(name, parent);
        outbox = new("outbox", this);
        cov    = new;
    endfunction

    virtual task run_phase(uvm_phase phase);
        repeat (1000) begin
            assert(randomize(tx) with {
                tx.write_byte dist {1:=60, 0:=40};
                tx.read_byte  dist {1:=30, 0:=70};
                tx.op inside {[0:7]};
                tx.sel_seg inside {[0:3]};
            }) else `uvm_fatal("GEN", "¡No pude randomizar!");

            outbox.put(tx);
            cov.ops_cg.sample(tx.op, tx.sel_seg);  // cobertura funcional
        end
    endtask
endclass
class monitor extends uvm_component;
    virtual BIU_if.mon vif;
    uvm_analysis_port #(biu_txn_t)  ap;   // hacia el SCOREBOARD

    `uvm_component_utils(monitor)

    function new(string name, uvm_component parent);
        super.new(name, parent);
        ap = new("ap", this);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        if (!uvm_config_db#(virtual BIU_if.mon)::get(this, "", "vif", vif))
            `uvm_fatal("MON", "No se configuró el virtual interface");
    endfunction

    virtual task run_phase(uvm_phase phase);
        forever begin
            @(vif.cb);   // cada ciclo de reloj
            if (vif.cb.WR)
                $display("[%0t] MON: Byte escrito = 0x%02h", $time, vif.cb.BUS_IN);

            // Crear transacción simplificada sólo con lecturas de salida
            if (vif.cb.Q_ENA)
                $display("[%0t] MON: INST en cola = 0x%02h", $time, vif.cb.INST);

            // Comparación con scoreboard: ejemplo
            biu_txn_t obs;
            obs.data_byte  = vif.cb.BUS_IN;
            obs.op         = vif.cb.OP;
            obs.sel_seg    = vif.cb.SEL_SEG;
            obs.offset     = vif.cb.Relativo;
            ap.write(obs);
        end
    endtask
endclass
class scoreboard extends uvm_component;
    uvm_analysis_imp #(biu_txn_t, scoreboard)  in;
    int error_cnt;

    `uvm_component_utils(scoreboard)

    function new(string name, uvm_component parent);
        super.new(name, parent);
        in = new("in", this);
    endfunction

    // ---------- comparación / referencia ----------
    virtual function void write(biu_txn_t obs);
        // ejemplo de cálculo de dirección física = seg*16 + offset
        bit [19:0] expected_dir = {obs.sel_seg, 4'b0} + obs.offset;
        if (obs.read_byte) begin
            if (expected_dir !== obs.data_byte) begin
                `uvm_error("SCB",
                    $sformatf("DIR mismatch: exp=%h obs=%h",
                              expected_dir, obs.data_byte))
                error_cnt++;
            end
        end
    endfunction

    function void report_phase(uvm_phase phase);
        if (error_cnt == 0)
            `uvm_info("SCB", "✅ Sin discrepancias", UVM_LOW)
        else
            `uvm_error("SCB", $sformatf("Se encontraron %0d errores", error_cnt))
    endfunction
endclass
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
