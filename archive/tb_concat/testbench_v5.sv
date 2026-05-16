`timescale 1ns/1ns
`include "uvm_macros.svh"

//------------------------------------------------------------
//  PACKAGE – tipos, transacción y grupos de cobertura
//  Contiene la definición de la transacción (biu_txn_t)
//  y la clase de cobertura funcional mejorada.
//------------------------------------------------------------
package biu_pkg;
   import uvm_pkg::*;
   
   //---------------------------------------------------------
   //  TRANSACCIÓN – biu_txn_t
   //  Estructura compacta que describe una operación del BIU
   //  (Byte de datos, señales de control, registros, etc.).
   //---------------------------------------------------------
   typedef struct packed {
      bit [7:0]  data_byte;
      bit        write_byte, read_byte;
      bit [2:0]  op, sel_r1, sel_r2;
      bit [1:0]  sel_seg;
      bit [15:0] offset, bx, bp, di, si, sp;
      bit [15:0] data_reg;          // 16-bits completos
      bit [19:0] obs_dir;
      bit [31:0] obs_inst;
      bit [15:0] ip;
      // bit [15:0] op1,op2;  // Comentado - no usado sin OP1_MON/OP2_MON 
   } biu_txn_t;

   //---------------------------------------------------------
   //  COVERAGE MEJORADO PARA RIVIERA-PRO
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
         
         // Register selection coverage (R2)
         cp_reg2: coverpoint reg2_val {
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
   //  Clase legacy para compatibilidad con el generator
   //---------------------------------------------------------
   class cg_ops;
      bit [2:0] op_cp;
      bit [1:0] seg_cp;
      covergroup ops_cg;
         cp_op  : coverpoint op_cp  { bins all[8] = {[0:7]}; }
         cp_seg : coverpoint seg_cp { bins all[4] = {[0:3]}; }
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
//  Declara todos los buses y señales que conectan al DUT.
//  Incluye clocking blocks y modports para driver/monitor.
//------------------------------------------------------------

import uvm_pkg::*;
import biu_pkg::*;

interface BIU_if (input bit CLK);
  // ── control de reset ──
  logic RST;

  // ── buses de datos ──
  tri  [7:0] BUS_IN, BUS_EX;

  // ── control del buffer ──
  logic WR, RD;
  logic iWR, iRD;

  // ── generador de dirección ──
  logic [2:0] OP, SEL_Reg1, SEL_Reg2;
  logic [1:0] SEL_SEG;
  logic [15:0] Relativo, SP, BP, DI, SI, BX;
  logic [19:0] DIR;

  // ── cola de instrucciones ──
  logic        Q_ENA;
  logic [31:0] INST;

  // ── banco de segmentos ──
  logic        WR_ENA;
  logic [15:0] DATA_REG;

  // ── nuevas señales del enunciado ──
  logic [15:0] IP_SUM;   // contador 16-bits
  logic [15:0] IP_WR;    // pulso aleatorio

  // logic [15:0] OP1_MON, OP2_MON;  // Comentado - no existe en DUT
  
  // ---------- inicialización ----------
  initial begin
    iWR = 0; iRD = 0;
    {WR,RD,WR_ENA,Q_ENA,
     OP,SEL_SEG,SEL_Reg1,SEL_Reg2,
     Relativo,SP,BP,DI,SI,BX,
     DATA_REG} = '0;
  end

  // ---------- lógica IP_SUM / IP_WR ----------
  always_ff @(posedge CLK or posedge RST) begin
    if (RST) begin
      IP_SUM <= 16'd0;
      IP_WR  <= 1'b0;
    end
    else begin
      IP_SUM <= IP_SUM + 1;           // cuenta +1
      IP_WR  <= 1'b0; //$urandom_range(0,1);  // 0 ó 1 aleatorio
    end
  end

  // ---------- clocking block ----------
  clocking cb @(posedge CLK);
    default input #1ns output #0ns;
    output WR,RD,iWR,iRD,WR_ENA,Q_ENA,
           OP,SEL_SEG,Relativo,
           SEL_Reg1,SEL_Reg2,
           SP,BP,DI,SI,BX,
           DATA_REG;
    inout  BUS_IN,BUS_EX;
    input  DIR,INST,IP_SUM,IP_WR;   // ← sólo lectura
  endclocking

  // ---------- driver ----------
  modport drv (clocking cb,
               input  CLK, RST,
               inout  BUS_IN, BUS_EX);

  // ---------- monitor ----------
  modport mon (
      input  CLK, RST,
      inout  BUS_IN, BUS_EX,

      // señales del DUT que el monitor sólo lee
      input  Q_ENA, WR, WR_ENA, DATA_REG,
      input  OP, SEL_SEG, Relativo,
      input  SEL_Reg1, SEL_Reg2,
      input  BX, BP, DI, SI, SP,
      input  DIR, INST,
      input  IP_SUM, IP_WR
      // input OP1_MON, OP2_MON  // Comentado - no existe en DUT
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
      repeat (1000) begin
         // Generación aleatoria de transacciones (bias: 60% write, 30% read)
         assert(randomize(tx) with {
            tx.write_byte dist { 1 := 60, 0 := 40 };
            tx.read_byte  dist { 1 := 30, 0 := 70 };
            !(tx.write_byte && tx.read_byte);
            (tx.write_byte || tx.read_byte);
            tx.op       inside { [0:7] };
            tx.sel_seg  inside { [0:3] };
            tx.data_byte dist { [8'h00:8'hFF] := 100 };
         }) else `uvm_fatal("GEN","Rand failed");
         outbox.put(tx);
         cov.sample(tx.op, tx.sel_seg);
         @(posedge vif.CLK); // esperar un ciclo entre transacciones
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
   virtual BIU_if.drv                    vif;

   rand bit [7:0]  rand_bus_in,  rand_bus_ex;
   rand bit [15:0] rand_data_reg, rand_sp, rand_bp, rand_di, rand_si, rand_bx;

   `uvm_component_utils(driver)

   function new(string n, uvm_component p);
      super.new(n,p);
      inbox = new("inbox", this);
   endfunction

   function void build_phase(uvm_phase phase);
      if(!uvm_config_db#(virtual BIU_if.drv)::get(this,"","vif",vif))
         `uvm_fatal("DRV","No VIF");
   endfunction

   // ---------- helper -----------------
   task idle_bus();              // sin alta-Z
      vif.cb.WR      <= 0; vif.cb.RD <= 0;
      vif.cb.iWR     <= 0; vif.cb.iRD <= 0;
      vif.cb.WR_ENA  <= 0; vif.cb.Q_ENA <= 0;
      @(vif.cb);
   endtask

   // ---------- main -------------------
   task run_phase(uvm_phase phase);
      biu_txn_t t;
      forever begin
         inbox.get(t);

         if(!randomize(rand_bus_in, rand_bus_ex, rand_data_reg,
                       rand_sp,     rand_bp,     rand_di,
                       rand_si,     rand_bx))
            `uvm_fatal("DRV","Randomization failed");

         // ciclo 0 – reposo
         idle_bus();
         vif.cb.BUS_IN <= rand_bus_in;
         vif.cb.BUS_EX <= rand_bus_ex;

         // ciclo 1 – cargar operandos
         vif.cb.OP        <= t.op;
         vif.cb.SEL_SEG   <= t.sel_seg;
         vif.cb.SEL_Reg1  <= t.sel_r1;
         vif.cb.SEL_Reg2  <= t.sel_r2;
         vif.cb.Relativo  <= t.offset;
         vif.cb.SP <= rand_sp;  vif.cb.BP <= rand_bp;
         vif.cb.DI <= rand_di;  vif.cb.SI <= rand_si;
         vif.cb.BX <= rand_bx;
         @(vif.cb);

         // WRITE
         if (t.write_byte) begin
            vif.cb.BUS_IN   <= rand_bus_in;
            vif.cb.DATA_REG <= rand_data_reg;
            vif.cb.WR_ENA   <= 1;  vif.cb.WR <= 1; @(vif.cb);
            vif.cb.WR_ENA   <= 0;  vif.cb.WR <= 0;
         end

         // READ
         if (t.read_byte) begin
            vif.cb.BUS_EX <= rand_bus_ex;
            vif.cb.iRD    <= 1;  vif.cb.Q_ENA <= 1; @(vif.cb);
            vif.cb.iRD    <= 0;  vif.cb.Q_ENA <= 0;
         end

         // volver a reposo un ciclo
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
   virtual BIU_if.mon             vif;
   uvm_analysis_port#(biu_txn_t)  ap;
   `uvm_component_utils(monitor)

   function new(string name, uvm_component parent);
      super.new(name, parent);
      ap = new("ap", this);
   endfunction

   function void build_phase(uvm_phase phase);
      if (!uvm_config_db#(virtual BIU_if.mon)::get(this, "", "vif", vif))
        `uvm_fatal("MON","No VIF");
   endfunction

   task run_phase(uvm_phase phase);
      biu_txn_t obs;
      forever begin
         @(posedge vif.CLK);
         // limpiar campos de transacción observada
         obs = '0;

         if (vif.WR_ENA) begin                 // ciclo de escritura de segmento
            obs.write_byte = 1;
            obs.data_byte  = vif.BUS_IN;       // byte bajo
            obs.data_reg   = vif.DATA_REG;     // 16-bits completos
            $display("MONITOR: WR_ENA activo en ciclo %0t, capturando IP =%h", $time, vif.IP_SUM);
         end
         else if (vif.Q_ENA) begin             // ciclo de lectura / fetch
            obs.read_byte  = 1;
            obs.data_byte  = vif.BUS_EX;
         end

         // Capturar el resto de señales para el análisis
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
         obs.ip       = vif.IP_SUM;
         // obs.op1      = vif.OP1_MON;  // Comentado - no existe en DUT
         // obs.op2      = vif.OP2_MON;  // Comentado - no existe en DUT
         
         // enviar la transacción observada al scoreboard
         if (vif.WR_ENA || vif.Q_ENA) begin
            ap.write(obs);
         end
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

   int err_cnt;
   int trans_cnt;
   bit [7:0] expected_queue [0:3];
   bit [15:0] seg_model [0:3];   // Modelo de registros de segmento CS, ES, SS, DS

   // Pipeline para cola de instrucciones
   bit shift_pending = 0;
   bit [7:0] byte_delay;

   function new (string name, uvm_component parent);
      super.new(name, parent);
      in = new("in", this);
      // Inicializar modelo de segmentos en 0
      for(int i=0; i<4; i++) seg_model[i] = 16'h0;
      for(int i=0; i<4; i++) expected_queue[i] = 8'h00;
   endfunction

   //----------------------------------------------------------------
   // write() – recibe cada transacción observada por el monitor
   //----------------------------------------------------------------
   function void write (biu_txn_t t);
      bit dir_match, inst_match;
      bit [15:0] seg_val, reg1_val, reg2_val;
      bit [15:0] sum1, sum2, sum3, op2;
      bit [19:0] expected_dir, actual_dir;
      bit [31:0] expected_inst, actual_inst;
      string op_type;
      int j;

      // ── 0) filtros rápidos ──────────────────────────────────────
      if (!t.write_byte && !t.read_byte) return;

      trans_cnt++;

      // -------- 1) modelo de dirección ----------------------------
      seg_val = seg_model[t.sel_seg];
      case (t.sel_r1)
         3'd0: reg1_val = t.sp;  3'd1: reg1_val = t.bp;
         3'd2: reg1_val = t.di;  3'd3: reg1_val = t.si;
         3'd4: reg1_val = t.bx;  default: reg1_val = 16'h0;
      endcase
      case (t.sel_r2)
         3'd0: reg2_val = t.sp;  3'd1: reg2_val = t.bp;
         3'd2: reg2_val = t.di;  3'd3: reg2_val = t.si;
         3'd4: reg2_val = t.bx;  default: reg2_val = 16'h0;
      endcase
      sum1 = t.offset + reg1_val;
      sum2 = reg1_val + reg2_val;
      sum3 = sum2 + t.offset;
      unique case (t.op)
         3'd0: op2 = t.offset;
         3'd1: op2 = t.ip - 16'h0001;       // Usa el IP capturado del IP_SUM
         3'd2: op2 = reg1_val;
         3'd3: op2 = sum1;
         3'd4: op2 = sum2;
         3'd5: op2 = sum3;
         default: op2 = 16'h0;
      endcase

      expected_dir = {seg_val,4'b0000} + {4'b0000,op2};
      actual_dir   = t.obs_dir;

      // -------- 2) modelo de instrucción con pipeline ------------
      if (shift_pending) begin
         for (j = 3; j > 0; j--)
            expected_queue[j] = expected_queue[j-1];
         expected_queue[0] = byte_delay;
         shift_pending = 0;
      end
      if (t.read_byte) begin
         byte_delay = t.data_byte;
         shift_pending = 1;
      end
      expected_inst = {expected_queue[3], expected_queue[2], expected_queue[1], expected_queue[0]};
      actual_inst   = t.obs_inst;

      // -------- 3) comprobaciones de resultados -------------------
      dir_match  = t.write_byte ? (expected_dir  === actual_dir ) : 1;
      inst_match = t.read_byte  ? (expected_inst === actual_inst) : 1;

      // -------- 4) Reporte de resultados --------------------------
      op_type = t.read_byte  ? "READ"  :
                t.write_byte ? "WRITE" : "IDLE";

      if (dir_match && inst_match) begin
         `uvm_info("SCOREBOARD",
                   $sformatf("Txn %0d [%s] PASS  DIR=0x%05x INST=0x%08x",
                             trans_cnt, op_type, actual_dir, actual_inst),
                   UVM_LOW)
      end else begin
         err_cnt++;
         if (!dir_match) begin
            `uvm_error("SCOREBOARD",
              $sformatf("Txn %0d WRITE ERROR DIR exp=0x%05x got=0x%05x",
                        trans_cnt, expected_dir, actual_dir))
            $display("---- DEBUG WRITE ERROR ----");
            $display("TXN %0d:", trans_cnt);
            $display("  SEG MODEL: CS=%h ES=%h SS=%h DS=%h", seg_model[0], seg_model[1], seg_model[2], seg_model[3]);
            $display("  SEL_SEG=%0d, DATA_REG=%h", t.sel_seg, t.data_reg);
            $display("  OP=%0d SEL_Reg1=%0d SEL_Reg2=%0d", t.op, t.sel_r1, t.sel_r2);
            $display("  OFFSET=%h, SP=%h, BP=%h, DI=%h, SI=%h, BX=%h", t.offset, t.sp, t.bp, t.di, t.si, t.bx);
            $display("  expected_dir=%h, actual_dir=%h", expected_dir, actual_dir);
            $display("  operando 2: %h operando 1: %h", op2, seg_val);
            $display("----------------------------");
         end
         if (!inst_match) begin
            `uvm_error("SCOREBOARD",
              $sformatf("Txn %0d READ ERROR INST exp=0x%08x got=0x%08x",
                        trans_cnt, expected_inst, actual_inst))
         end
      end
      
      // -------- 5) Actualización de registros de segmento ---------
      if (t.write_byte)
         seg_model[t.sel_seg] = t.data_reg;
   endfunction
endclass

//------------------------------------------------------------
//  ENHANCED_COV_COLLECT – usa el nuevo coverage collector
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
      $display("Total transactions sampled for coverage: %0d", cov_collector.biu_operations_cg.get_inst_coverage());
      $display("Coverage percentage: %.2f%%", cov_collector.get_total_coverage());
   endfunction
endclass

//------------------------------------------------------------
//  ENV – agrupa generator, driver, monitor, scoreboard y
//  conexiones TLM. Ahora usa enhanced_cov_collect.
//------------------------------------------------------------
class env extends uvm_env;
   generator  gen;
   driver     drv;
   monitor    mon;
   scoreboard scb;
   enhanced_cov_collect cov;  // Cambiado a enhanced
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
      if(!uvm_config_db#(virtual BIU_if)::get(this,"uvm_test_top","vif",vif))
         `uvm_fatal("ENV","No VIF");
      uvm_config_db#(virtual BIU_if.drv)::set(this,"*drv","vif",vif);
      uvm_config_db#(virtual BIU_if.mon)::set(this,"*mon","vif",vif);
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
      
      $display("\n=== FINAL TEST REPORT ===");
      $display("Total Transactions: %0d", e.scb.trans_cnt);
      $display("Total Errors: %0d", e.scb.err_cnt);
      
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

  initial begin
    $dumpfile("dump.vcd");
    $dumpvars(0, tb_top);
  end

  // Instancia del DUT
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
    uvm_config_db#(virtual BIU_if)    ::set(null, "*", "vif", IF);
    uvm_config_db#(virtual BIU_if.drv)::set(null, "*", "vif", IF);
    uvm_config_db#(virtual BIU_if.mon)::set(null, "*", "vif", IF);
    run_test("biu_test");
  end
endmodule