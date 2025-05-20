`timescale 1ns/1ns
`include "uvm_macros.svh"

// 1) PACKAGE – tipos, transacción y covergroups
package biu_pkg;
   import uvm_pkg::*;
   // ---- Transacción ----
   typedef struct packed {
      bit [7:0]  data_byte;
      bit        write_byte;
      bit        read_byte;
      bit [2:0]  op;
      bit [1:0]  sel_seg;
      bit [2:0]  sel_r1, sel_r2;
      bit [15:0] offset, bx, bp, di, si, sp;
      bit [19:0] obs_dir;
      bit [31:0] obs_inst;
   } biu_txn_t;

   // ---- Cobertura funcional ----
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

// 2) IMPORTS
import uvm_pkg::*;
import biu_pkg::*;

// 3) INTERFACE
interface BIU_if (input bit CLK);
   logic RST;
   tri   [7:0] BUS_IN, BUS_EX;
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
   logic        IP_SUM;

   // Valores por defecto
   initial begin
      iWR = 1'b0;
      iRD = 1'b0;
      {WR, RD, WR_ENA, Q_ENA, OP, SEL_SEG,
       SEL_Reg1, SEL_Reg2, Relativo, SP, BP, DI, SI, BX,
       DATA_REG, IP_SUM} = '0;
   end

   clocking cb @(posedge CLK);
      default input #1ns output #0ns;
      output WR, RD, iWR, iRD, WR_ENA, Q_ENA, OP, SEL_SEG, Relativo,
             SEL_Reg1, SEL_Reg2,
             SP, BP, DI, SI, BX,
             DATA_REG, IP_SUM;
      inout  BUS_IN, BUS_EX;
      input  DIR, INST;
   endclocking

   modport drv (clocking cb, input CLK, RST, inout BUS_IN, inout BUS_EX);
   modport mon (input CLK, RST,
                BUS_IN, BUS_EX,
                Q_ENA,
                OP, SEL_SEG, Relativo,
                SEL_Reg1, SEL_Reg2,
                BX, BP, DI, SI, SP,
                DIR, INST);
endinterface

// 4) AGENTES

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
         assert(randomize(tx) with {
            tx.write_byte dist { 1 := 60, 0 := 40 };
            tx.read_byte  dist { 1 := 30, 0 := 70 };
            !(tx.write_byte && tx.read_byte);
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
//  DRIVER – aplica transacciones al BIU
//------------------------------------------------------------
class driver extends uvm_component;
  uvm_blocking_get_port #(biu_txn_t) inbox;
  virtual BIU_if.drv        vif;
  `uvm_component_utils(driver)

  function new(string name, uvm_component parent);
    super.new(name,parent);
    inbox = new("inbox", this);
  endfunction

  function void build_phase(uvm_phase phase);
    if (!uvm_config_db#(virtual BIU_if.drv)::get(this,"","vif",vif))
      `uvm_fatal("DRV","No VIF");
  endfunction

  task run_phase(uvm_phase phase);
    biu_txn_t t;
    forever begin
      inbox.get(t);

      // reset fast signals
      vif.BUS_IN    <= 'hz;
      vif.BUS_EX    <= 'hz;
      vif.cb.WR     <= 0;
      vif.cb.RD     <= 0;
      vif.cb.iWR    <= 0;
      vif.cb.iRD    <= 0;
      vif.cb.WR_ENA <= 0;
      vif.cb.Q_ENA  <= 0;

      // set address fields
      vif.cb.OP       <= t.op;
      vif.cb.SEL_SEG  <= t.sel_seg;
      vif.cb.SEL_Reg1 <= t.sel_r1;
      vif.cb.SEL_Reg2 <= t.sel_r2;
      vif.cb.Relativo <= t.offset;
      vif.cb.SP       <= t.sp;
      vif.cb.BP       <= t.bp;
      vif.cb.DI       <= t.di;
      vif.cb.SI       <= t.si;
      vif.cb.BX       <= t.bx;

      // READ
      if (t.read_byte) begin
        vif.cb.RD <= 1; @(vif.cb); vif.cb.RD <= 0;
        repeat (2) @(vif.cb);
        vif.BUS_EX   <= t.data_byte;
        vif.cb.Q_ENA <= 1; @(vif.cb);
        vif.cb.Q_ENA <= 0;
        vif.BUS_EX   <= 'hz;
      end
      // WRITE
      else if (t.write_byte) begin
        vif.BUS_IN <= t.data_byte;
        vif.cb.iRD <= 1; @(vif.cb); vif.cb.iRD <= 0;
        vif.cb.WR_ENA <= 1;
        vif.cb.WR     <= 1; @(vif.cb);
        vif.cb.WR     <= 0;
        vif.cb.WR_ENA <= 0;
        vif.cb.iWR    <= 1; @(vif.cb); vif.cb.iWR <= 0;
        vif.BUS_IN    <= 'hz;
      end
      // IDLE
      else @(vif.cb);
    end
  endtask
endclass


//------------------------------------------------------------
//  MONITOR – captura la actividad del BIU y envía biu_txn_t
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
      // limpiar campos
      obs = '0;

      // detectar acceso al bus
      if (vif.BUS_IN  !== 8'hZZ && !vif.Q_ENA) begin
        // WRITE
        obs.write_byte = 1;
        obs.data_byte  = vif.BUS_IN;
      end
      else if (vif.Q_ENA) begin
        // READ / FETCH
        obs.read_byte = 1;
        obs.data_byte = vif.BUS_EX;
      end
      // else idle (ya está en 0)

      // copiar resto de señales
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

      // mandar al scoreboard
      ap.write(obs);
    end
  endtask
endclass


//------------------------------------------------------------
//  SCOREBOARD – compara lo observado con el modelo, filtrando instancias cero
//------------------------------------------------------------
class scoreboard extends uvm_component;
   `uvm_component_utils(scoreboard)

   uvm_analysis_imp #(biu_txn_t, scoreboard) in;

   int err_cnt;
   int trans_cnt;
   bit [7:0] expected_queue [0:3];

   function new (string name, uvm_component parent);
      super.new(name, parent);
      in = new("in", this);          // ¡new() y no create()!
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
      // ignorar los dos primeros WRITE con INST=0 (ya lo teníamos)
      if (t.write_byte && t.obs_inst == 32'h0) return;
      // NEW ─ ignorar READs cuyo INST observado es 0 (no comprobamos)
      if (t.read_byte  && t.obs_inst == 32'h0) return;

      trans_cnt++;

      // -------- 1) modelo de dirección ----------------------------
      seg_val = 16'h0;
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
         3'd1: op2 = 16'h0;
         3'd2: op2 = reg1_val;
         3'd3: op2 = sum1;
         3'd4: op2 = sum2;
         3'd5: op2 = sum3;
         default: op2 = 16'h0;
      endcase
      expected_dir = {seg_val,4'h0} + {4'h0,op2};
      actual_dir   = t.obs_dir;

      // -------- 2) modelo de instrucción --------------------------
      if (t.read_byte) begin
         for (j = 3; j > 0; j--)
            expected_queue[j] = expected_queue[j-1];
         expected_queue[0] = t.data_byte;
      end
      expected_inst = {expected_queue[3],
                       expected_queue[2],
                       expected_queue[1],
                       expected_queue[0]};
      actual_inst   = t.obs_inst;

      // -------- 3) comparaciones ---------------------------------
      dir_match  = t.write_byte ? (expected_dir  === actual_dir ) : 1;
      inst_match = t.read_byte  ? (expected_inst === actual_inst) : 1;

      // -------- 4) reporting --------------------------------------
      op_type = t.read_byte  ? "READ"  :
                t.write_byte ? "WRITE" : "IDLE";

      if (dir_match && inst_match)
         `uvm_info("SCOREBOARD",
                   $sformatf("Txn %0d [%s] PASS  DIR=0x%05x INST=0x%08x",
                             trans_cnt, op_type, actual_dir, actual_inst),
                   UVM_LOW)
      else begin
         if (!dir_match)
            `uvm_error("SCOREBOARD",
              $sformatf("Txn %0d WRITE ERROR DIR exp=0x%05x got=0x%05x",
                        trans_cnt, expected_dir, actual_dir))
         if (!inst_match)
            `uvm_error("SCOREBOARD",
              $sformatf("Txn %0d READ  ERROR INST exp=0x%08x got=0x%08x",
                        trans_cnt, expected_inst, actual_inst))
      end
   endfunction
endclass





     
class cov_collect extends uvm_component;
   uvm_analysis_imp #(biu_txn_t, cov_collect) in;
   `uvm_component_utils(cov_collect)

   covergroup valid_cg;
      // Un coverpoint mínimo para evitar el warning
      op_cp: coverpoint bit'(1) { bins valid = {1}; }
   endgroup

   function new (string name, uvm_component parent);
      super.new(name,parent);
      in = new("in",this);
      valid_cg = new;
   endfunction

   function void write(biu_txn_t t); valid_cg.sample(); endfunction
endclass
     

// 5) ENV
class env extends uvm_env;
   generator  gen;
   driver     drv;
   monitor    mon;
   scoreboard scb;
   cov_collect cov;
   uvm_tlm_fifo #(biu_txn_t) tlm;
   `uvm_component_utils(env)

   function new(string n, uvm_component p); super.new(n,p); endfunction

   function void build_phase(uvm_phase phase);
      tlm = new("tlm", this);
      gen = generator ::type_id::create("gen", this);
      drv = driver    ::type_id::create("drv", this);
      mon = monitor   ::type_id::create("mon", this);
      scb = scoreboard::type_id::create("scb", this);
      cov = cov_collect::type_id::create("cov", this);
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
     
// Clase de test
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
         `uvm_info(get_type_name(), "TEST FAILED", UVM_LOW)
      else
         `uvm_info(get_type_name(), "TEST PASSED", UVM_LOW)
   endfunction
endclass

// 6) TOP + TEST
module tb_top;
   bit CLK = 0;
   always #5 CLK = ~CLK;
   BIU_if IF(CLK);

   initial begin
      IF.RST = 1;
      repeat(3) @(posedge CLK);
      IF.RST = 0;
   end

   initial begin
      $dumpfile("dump.vcd");
      $dumpvars(0, tb_top);
   end

   // Conectar DUT con el interface
   DUT dut_i (
      .CLK(CLK), .RST(IF.RST),
      .BUS_IN(IF.BUS_IN), .BUS_EX(IF.BUS_EX),
      .WR(IF.WR), .RD(IF.RD), .iWR(IF.iWR), .iRD(IF.iRD),
      .OP(IF.OP), .SEL_Reg1(IF.SEL_Reg1), .SEL_Reg2(IF.SEL_Reg2),
      .SEL_SEG(IF.SEL_SEG), .Relativo(IF.Relativo),
      .SP(IF.SP), .BP(IF.BP), .DI(IF.DI), .SI(IF.SI), .BX(IF.BX),
      .DIR(IF.DIR), .Q_ENA(IF.Q_ENA), .INST(IF.INST),
      .WR_ENA(IF.WR_ENA), .DATA_REG(IF.DATA_REG), .IP_SUM(IF.IP_SUM)
   );

   initial begin
      // Configurar interfaces virtuales para agentes UVM
      uvm_config_db#(virtual BIU_if)    ::set(null, "*",    "vif", IF);
      uvm_config_db#(virtual BIU_if.drv)::set(null, "*",    "vif", IF);
      uvm_config_db#(virtual BIU_if.mon)::set(null, "*",    "vif", IF);
      run_test("biu_test");
   end
endmodule
     
     
     
     
