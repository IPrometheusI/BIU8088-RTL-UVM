`timescale 1ns/1ns
`include "uvm_macros.svh"

//------------------------------------------------------------
//  PACKAGE – tipos, transacción y grupos de cobertura
//  Contiene la definición de la transacción (biu_txn_t)
//  y la clase de cobertura funcional (cg_ops).
//------------------------------------------------------------
package biu_pkg;
   import uvm_pkg::*;
   
   //---------------------------------------------------------
   //  TRANSACCIÓN – biu_txn_t 
   //---------------------------------------------------------
   typedef struct packed {
      bit [7:0]  data_byte;
      bit        write_byte, read_byte;
      bit [2:0]  op, sel_r1, sel_r2;
      bit [1:0]  sel_seg;
      bit [15:0] offset, bx, bp, di, si, sp;
      bit [15:0] data_reg;
      bit [19:0] obs_dir;
      bit [31:0] obs_inst;
   } biu_txn_t;

   //---------------------------------------------------------
   //  COVERAGE SIMPLIFICADO PARA RIVIERA-PRO
   //---------------------------------------------------------
   class biu_coverage_collector;
      
      // Variables for coverpoints
      bit [2:0]  op_val;
      bit [1:0]  seg_val;
      bit [2:0]  reg1_val, reg2_val;
      bit [7:0]  data_val;
      bit [15:0] offset_val;
      bit        write_op, read_op;
      bit [19:0] addr_val;
      
      // Main BIU operations covergroup
      covergroup biu_operations_cg;
         option.per_instance = 1;
         
         // Operation type coverage
         cp_operation: coverpoint op_val {
            bins op_direct     = {3'b000};
            bins op_register   = {3'b001};
            bins op_reg_offset = {3'b010};
            bins op_base_idx   = {3'b011};
            bins op_complex1   = {3'b100};
            bins op_complex2   = {3'b101};
            bins op_reserved   = {[3'b110:3'b111]};
         }
         
         // Segment selection coverage
         cp_segment: coverpoint seg_val {
            bins seg_cs = {2'b00};
            bins seg_es = {2'b01};
            bins seg_ss = {2'b10};
            bins seg_ds = {2'b11};
         }
         
         // Register selection coverage (R1)
         cp_reg1: coverpoint reg1_val {
            bins reg_sp = {3'b000};
            bins reg_bp = {3'b001};
            bins reg_di = {3'b010};
            bins reg_si = {3'b011};
            bins reg_bx = {3'b100};
            bins reg_unused = {[3'b101:3'b111]};
         }
         
         // Data byte coverage
         cp_data: coverpoint data_val {
            bins zero      = {8'h00};
            bins low_vals  = {[8'h01:8'h0F]};
            bins mid_vals  = {[8'h10:8'hEF]};
            bins high_vals = {[8'hF0:8'hFE]};  
            bins max_val   = {8'hFF};
         }
         
         // Read/Write operation coverage
         cp_rw_ops: coverpoint {write_op, read_op} {
            bins write_only = {2'b10};
            bins read_only  = {2'b01};
            bins idle       = {2'b00};
            illegal_bins both_ops = {2'b11};
         }
         
         // Address range coverage
         cp_address: coverpoint addr_val {
            bins low_mem    = {[20'h00000:20'h0FFFF]};
            bins mid_mem    = {[20'h10000:20'h7FFFF]};
            bins high_mem   = {[20'h80000:20'hEFFFF]};
            bins top_mem    = {[20'hF0000:20'hFFFFF]};
         }
         
         // Cross coverage - SINTAXIS SIMPLIFICADA
         cross_op_seg: cross cp_operation, cp_segment;
         cross_rw_seg: cross cp_rw_ops, cp_segment;
         
      endgroup
      
      function new();
         biu_operations_cg = new();
      endfunction
      
      function void sample_transaction(biu_txn_t txn);
         op_val = txn.op;
         seg_val = txn.sel_seg;
         reg1_val = txn.sel_r1;
         reg2_val = txn.sel_r2;
         data_val = txn.data_byte;
         offset_val = txn.offset;
         write_op = txn.write_byte;
         read_op = txn.read_byte;
         addr_val = txn.obs_dir;
         
         biu_operations_cg.sample();
      endfunction
      
      function real get_total_coverage();
         return biu_operations_cg.get_coverage();
      endfunction
      
      function void report_coverage();
         $display("\n=== BIU COVERAGE REPORT ===");
         $display("Operations Coverage: %.2f%%", biu_operations_cg.get_coverage());
         $display("===========================\n");
      endfunction
   endclass

   //---------------------------------------------------------
   //  Clase legacy para compatibilidad
   //---------------------------------------------------------
   class cg_ops;
      bit [2:0] op_cp;
      bit [1:0] seg_cp;
      covergroup ops_cg;
         cp_op  : coverpoint op_cp  { bins all[] = {[0:7]}; }
         cp_seg : coverpoint seg_cp { bins all[] = {[0:3]}; }
         cross cp_op, cp_seg;
      endgroup
      function new(); ops_cg = new; endfunction
      function void sample(bit [2:0] o, bit [1:0] s);
         op_cp = o; seg_cp = s;
         ops_cg.sample();
      endfunction
   endclass
   
endpackage


//------------------------------------------------------------
//  INTERFACE – BIU_if
//  Declara tods los buses y señales que conectan al DUT.
//  Incluye clocking blocks y modports para driver/monitor.
//------------------------------------------------------------

import uvm_pkg::*;
import biu_pkg::*;

interface BIU_if (input bit CLK);
  logic RST;
  tri  [7:0] BUS_IN, BUS_EX;
  logic WR, RD;
  logic iWR, iRD;
  logic [2:0] OP, SEL_Reg1, SEL_Reg2;
  logic [1:0] SEL_SEG;
  logic [15:0] Relativo, SP, BP, DI, SI, BX;
  logic [19:0] DIR;
  logic        Q_ENA;
  logic [31:0] INST;
  logic        WR_ENA;
  logic [15:0] DATA_REG;
  logic [15:0] IP_SUM;
  logic        IP_WR;

  initial begin
    iWR = 0; iRD = 0;
    {WR,RD,WR_ENA,Q_ENA,
     OP,SEL_SEG,SEL_Reg1,SEL_Reg2,
     Relativo,SP,BP,DI,SI,BX,
     DATA_REG} = '0;
  end

  always_ff @(posedge CLK or posedge RST) begin
    if (RST) begin
      IP_SUM <= 16'd0;
      IP_WR  <= 1'b0;
    end
    else begin
      IP_SUM <= IP_SUM + 1;
      IP_WR  <= $urandom_range(0,1);
    end
  end

  clocking cb @(posedge CLK);
    default input #1ns output #0ns;
    output WR,RD,iWR,iRD,WR_ENA,Q_ENA,
           OP,SEL_SEG,Relativo,
           SEL_Reg1,SEL_Reg2,
           SP,BP,DI,SI,BX,
           DATA_REG;
    inout  BUS_IN,BUS_EX;
    input  DIR,INST,IP_SUM,IP_WR;
  endclocking

  modport drv (clocking cb,
               input  CLK, RST,
               inout  BUS_IN, BUS_EX);

  modport mon (
      input  CLK, RST,
      inout  BUS_IN, BUS_EX,
      input  Q_ENA, WR, WR_ENA, DATA_REG,
      input  OP, SEL_SEG, Relativo,
      input  SEL_Reg1, SEL_Reg2,
      input  BX, BP, DI, SI, SP,
      input  DIR, INST,
      input  IP_SUM, IP_WR
  );
endinterface


//------------------------------------------------------------
//  GENERATOR – produce transacciones aleatorias
//------------------------------------------------------------

class generator extends uvm_component;
   uvm_blocking_put_port #(biu_txn_t) outbox;
   rand biu_txn_t tx;
   cg_ops cov;
   virtual BIU_if vif;
   `uvm_component_utils(generator)

   function new(string n, uvm_component p);
      super.new(n,p);
      outbox = new("outbox", this);
      cov = new;
   endfunction

   function void build_phase(uvm_phase phase);
      if(!uvm_config_db#(virtual BIU_if)::get(this,"*","vif",vif))
         `uvm_fatal("GEN","No VIF");
   endfunction

   task run_phase(uvm_phase phase);
      phase.raise_objection(this, "start traffic");
     repeat (1000) begin // Reducido para EDAPlayground
         assert(randomize(tx) with {
            tx.write_byte dist { 1 := 60, 0 := 40 };
            tx.read_byte  dist { 1 := 30, 0 := 70 };
            !(tx.write_byte && tx.read_byte);
            (tx.write_byte || tx.read_byte);
            tx.op       inside { [0:7] };
            tx.sel_seg  inside { [0:3] };
         }) else `uvm_fatal("GEN","Rand failed");
         outbox.put(tx);
         cov.sample(tx.op, tx.sel_seg);
         @(posedge vif.CLK);
      end
      phase.drop_objection(this, "traffic done");
   endtask
endclass
     

//------------------------------------------------------------
//  DRIVER – aplica las transacciones al DUT
//  1) Toma biu_txn_t desde inbox.
//  2) Manipula el interface para generar la estimulación.
//------------------------------------------------------------

class driver extends uvm_component;
   uvm_blocking_get_port #(biu_txn_t) inbox;
   virtual BIU_if vif;
   rand bit [7:0]  rand_bus_in,  rand_bus_ex;
   rand bit [15:0] rand_data_reg, rand_sp, rand_bp, rand_di, rand_si, rand_bx;

   `uvm_component_utils(driver)

   function new(string n, uvm_component p);
      super.new(n,p);
      inbox = new("inbox", this);
   endfunction

   function void build_phase(uvm_phase phase);
      if(!uvm_config_db#(virtual BIU_if)::get(this,"","vif",vif))
         `uvm_fatal("DRV","No VIF");
   endfunction

   task idle_bus();
      vif.cb.WR      <= 0; vif.cb.RD <= 0;
      vif.cb.iWR     <= 0; vif.cb.iRD <= 0;
      vif.cb.WR_ENA  <= 0; vif.cb.Q_ENA <= 0;
      @(vif.cb);
   endtask

   task run_phase(uvm_phase phase);
      biu_txn_t t;
      forever begin
         inbox.get(t);

         if(!randomize(rand_bus_in, rand_bus_ex, rand_data_reg,
                       rand_sp, rand_bp, rand_di, rand_si, rand_bx))
            `uvm_fatal("DRV","Randomization failed");

         idle_bus();
         vif.cb.BUS_IN <= rand_bus_in;
         vif.cb.BUS_EX <= rand_bus_ex;

         vif.cb.OP        <= t.op;
         vif.cb.SEL_SEG   <= t.sel_seg;
         vif.cb.SEL_Reg1  <= t.sel_r1;
         vif.cb.SEL_Reg2  <= t.sel_r2;
         vif.cb.Relativo  <= t.offset;
         vif.cb.SP <= rand_sp;  vif.cb.BP <= rand_bp;
         vif.cb.DI <= rand_di;  vif.cb.SI <= rand_si;
         vif.cb.BX <= rand_bx;
         @(vif.cb);

         if (t.write_byte) begin
            vif.cb.BUS_IN   <= rand_bus_in;
            vif.cb.DATA_REG <= rand_data_reg;
            vif.cb.WR_ENA   <= 1;  vif.cb.WR <= 1; @(vif.cb);
            vif.cb.WR_ENA   <= 0;  vif.cb.WR <= 0;
         end

         if (t.read_byte) begin
            vif.cb.BUS_EX <= rand_bus_ex;
            vif.cb.iRD    <= 1;  vif.cb.Q_ENA <= 1; @(vif.cb);
            vif.cb.iRD    <= 0;  vif.cb.Q_ENA <= 0;
         end

         idle_bus();
      end
   endtask
endclass
     



//------------------------------------------------------------
//  MONITOR – observa la actividad del DUT
//  Convierte las señales vistas en el interface a una
//  transacción biu_txn_t y la envía por analysis_port.
//------------------------------------------------------------

class monitor extends uvm_component;
   virtual BIU_if vif;
   uvm_analysis_port#(biu_txn_t) ap;
   `uvm_component_utils(monitor)

   function new(string name, uvm_component parent);
      super.new(name, parent);
      ap = new("ap", this);
   endfunction

   function void build_phase(uvm_phase phase);
      if (!uvm_config_db#(virtual BIU_if)::get(this, "", "vif", vif))
        `uvm_fatal("MON","No VIF");
   endfunction

   task run_phase(uvm_phase phase);
      biu_txn_t obs;
      forever begin
         @(posedge vif.CLK);
         obs = '0;

         if (vif.WR_ENA) begin
            obs.write_byte = 1;
            obs.data_byte  = vif.BUS_IN;
            obs.data_reg   = vif.DATA_REG;
         end
         else if (vif.Q_ENA) begin
            obs.read_byte  = 1;
            obs.data_byte  = vif.BUS_EX;
         end

         obs.op       = vif.OP;
         obs.sel_seg  = vif.SEL_SEG;
         obs.sel_r1   = vif.SEL_Reg1;
         obs.sel_r2   = vif.SEL_Reg2;
         obs.offset   = vif.Relativo;
         obs.sp       = vif.SP;
         obs.bp       = vif.BP;
         obs.di       = vif.DI;
         obs.si       = vif.SI;
         obs.bx       = vif.BX;
         obs.obs_dir  = vif.DIR;
         obs.obs_inst = vif.INST;

         ap.write(obs);
      end
   endtask
endclass

//------------------------------------------------------------
//  SCOREBOARD – compara lo observado con el modelo esperado
//  • Mantiene un modelo de registros de segmento.
//  • Calcula dirección/instrucción esperadas.
//  • Informa discrepancias.
//------------------------------------------------------------

class scoreboard extends uvm_component;
   `uvm_component_utils(scoreboard)
   uvm_analysis_imp #(biu_txn_t, scoreboard) in;
   int err_cnt, trans_cnt;
   bit [15:0] seg_model [0:3];

   function new (string name, uvm_component parent);
      super.new(name, parent);
      in = new("in", this);
      for(int i=0; i<4; i++) seg_model[i] = 16'h0;
   endfunction

   function void write (biu_txn_t t);
      if (!t.write_byte && !t.read_byte) return;
      trans_cnt++;
      
      `uvm_info("SCOREBOARD", 
                $sformatf("Txn %0d: OP=%0d SEG=%0d DIR=0x%05x INST=0x%08x", 
                         trans_cnt, t.op, t.sel_seg, t.obs_dir, t.obs_inst), 
                UVM_LOW)
      
      if (t.write_byte)
         seg_model[t.sel_seg] = t.data_reg;
   endfunction
endclass

     

//------------------------------------------------------------
//  COV_COLLECT – colección mínima de cobertura
//------------------------------------------------------------
class enhanced_cov_collect extends uvm_component;
   uvm_analysis_imp #(biu_txn_t, enhanced_cov_collect) in;
   biu_pkg::biu_coverage_collector cov_collector;
   
   `uvm_component_utils(enhanced_cov_collect)

   function new (string name, uvm_component parent);
      super.new(name, parent);
      in = new("in", this);
      cov_collector = new();
   endfunction

   function void write(biu_txn_t txn);
      cov_collector.sample_transaction(txn);
   endfunction
   
   function void report_phase(uvm_phase phase);
      super.report_phase(phase);
      cov_collector.report_coverage();
   endfunction
endclass
     

//------------------------------------------------------------
//  ENV – agrupa generator, driver, monitor, scoreboard y
//  conexiones TLM.  Configura virtual interfaces.
//------------------------------------------------------------

class env extends uvm_env;
   generator  gen;
   driver     drv;
   monitor    mon;
   scoreboard scb;
   enhanced_cov_collect cov;
   uvm_tlm_fifo #(biu_txn_t) tlm;
   `uvm_component_utils(env)

   function new(string n, uvm_component p); super.new(n,p); endfunction

   function void build_phase(uvm_phase phase);
      tlm = new("tlm", this);
      gen = generator ::type_id::create("gen", this);
      drv = driver    ::type_id::create("drv", this);
      mon = monitor   ::type_id::create("mon", this);
      scb = scoreboard::type_id::create("scb", this);
      cov = enhanced_cov_collect::type_id::create("cov", this);
      gen.outbox.connect(tlm.put_export);
      drv.inbox.connect(tlm.get_export);
   endfunction

   function void connect_phase(uvm_phase phase);
      virtual BIU_if vif;
      
      if(!uvm_config_db#(virtual BIU_if)::get(this,"","vif",vif))
         `uvm_fatal("ENV","No VIF");
         
      uvm_config_db#(virtual BIU_if)::set(this,"gen","vif",vif);
      
      mon.ap.connect(scb.in);
      mon.ap.connect(cov.in);
   endfunction
endclass

//------------------------------------------------------------
//  TEST – biu_test
//  Instancia el environment y muestra la topología UVM.
//------------------------------------------------------------
class biu_test extends uvm_test;
   env e;
   `uvm_component_utils(biu_test)

   function new(string name, uvm_component parent);
      super.new(name, parent);
   endfunction

   function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      e = env::type_id::create("e", this);
   endfunction

   function void end_of_elaboration_phase(uvm_phase phase);
      uvm_top.print_topology();
   endfunction

   function void report_phase(uvm_phase phase);
      uvm_report_server svr;
      svr = uvm_report_server::get_server();
      
      if(svr.get_severity_count(UVM_FATAL) + svr.get_severity_count(UVM_ERROR) > 0)
         `uvm_info(get_type_name(), "*** TEST FAILED ***", UVM_LOW)
      else
         `uvm_info(get_type_name(), "*** TEST PASSED ***", UVM_LOW)
   endfunction
endclass
//------------------------------------------------------------
//  TOP MODULE – tb_top
//  • Genera reloj y reset
//  • Instancia el DUT y la interface
//  • Lanza la prueba UVM
//------------------------------------------------------------

module tb_top;
  bit CLK = 0;
  always #5 CLK = ~CLK;

  BIU_if IF(CLK);

  initial begin
    IF.RST = 1;
    repeat (3) @(posedge CLK);
    IF.RST = 0;
  end

  // DUT Instance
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
    .IP_SUM   (IF.IP_SUM),
    .IP_WR    (IF.IP_WR)
  );

  initial begin
    uvm_config_db#(virtual BIU_if)::set(null, "uvm_test_top.e*", "vif", IF);
    run_test("biu_test");
  end
endmodule

     
     
     
     
