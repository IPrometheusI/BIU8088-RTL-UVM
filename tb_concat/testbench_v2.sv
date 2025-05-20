`timescale 1ns/1ns
`include "uvm_macros.svh"

//───────────────────────────────────────────────────────────────
// 1) PACKAGE – tipos, transacción y covergroups
//───────────────────────────────────────────────────────────────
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

      // método helper
      function void sample(bit [2:0] o, bit [1:0] s);
         op_cp  = o;   seg_cp = s;
         ops_cg.sample();
      endfunction
   endclass
endpackage

//───────────────────────────────────────────────────────────────
// 2) IMPORTS
//───────────────────────────────────────────────────────────────
import uvm_pkg::*;
import biu_pkg::*;

//───────────────────────────────────────────────────────────────
// 3) INTERFACE
//───────────────────────────────────────────────────────────────
interface BIU_if (input bit CLK);

   logic RST;
   tri   [7:0] BUS_IN , BUS_EX;
   logic WR, RD; 
   tri iWR, iRD; //puede ser wire


   logic [2:0] OP, SEL_Reg1, SEL_Reg2;
   logic [1:0] SEL_SEG;
   logic [15:0] Relativo, SP, BP, DI, SI, BX;
   logic [19:0] DIR;

   logic        Q_ENA;
   logic [31:0]  INST;

   logic        WR_ENA;
   logic [15:0] DATA_REG;
   logic        IP_SUM;
  
  
  // Valores por defecto
  initial begin
    {WR,RD,WR_ENA,Q_ENA,OP,SEL_SEG,
     SEL_Reg1,SEL_Reg2,Relativo,SP,BP,DI,SI,BX,
     DATA_REG,IP_SUM} = '0;
  end
  
	assign iWR = 1'b0;
	assign iRD = 1'b0;
  //assign BUS_IN = 8'hZZ;
  //assign BUS_EX = 8'hZZ;

    clocking cb @(posedge CLK);
     default input #1ns output #0ns;
     //              ↓↓↓ añadimos los cuatro signals ↓↓↓
     output WR, RD, iWR, iRD, WR_ENA, Q_ENA, OP, SEL_SEG, Relativo,
            SEL_Reg1, SEL_Reg2,
            SP, BP, DI, SI, BX,
            DATA_REG, IP_SUM;
     inout  BUS_IN, BUS_EX;
     input  DIR, INST;
  endclocking

   // Modified modports to include BUS_IN and other required signals
    modport drv (clocking cb, input CLK, RST, inout BUS_IN, inout BUS_EX);

    modport mon (input  CLK, RST,
                    BUS_IN,
                    Q_ENA,
                    OP, SEL_SEG,
                    Relativo,
                    SEL_Reg1, SEL_Reg2,
                    BX, BP, DI, SI, SP );
endinterface

//───────────────────────────────────────────────────────────────
// 4) AGENTES
//───────────────────────────────────────────────────────────────
class generator extends uvm_component;
   uvm_blocking_put_port #(biu_txn_t) outbox;
   rand biu_txn_t tx;
   cg_ops           cov;
   virtual BIU_if   vif;
   `uvm_component_utils(generator)
  
  
  // ctor primero ➜ aquí inicializas cov/outbox\n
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
        tx.op       inside { [0:7] };
        tx.sel_seg  inside { [0:3] };
        tx.data_byte dist { [8'h00:8'hFF] := 100 };
        }) else `uvm_fatal("GEN","Rand failed");
         outbox.put(tx);
         cov.sample(tx.op, tx.sel_seg);
         @(posedge vif.CLK); // ← un ciclo cada transacción
      end
     phase.drop_objection(this, "traffic done");
   endtask
endclass

class driver extends uvm_component;
   uvm_blocking_get_port #(biu_txn_t) inbox;
   virtual BIU_if.drv vif;
   `uvm_component_utils(driver)

   function new(string n, uvm_component p); super.new(n,p);
      inbox = new("inbox", this);
   endfunction

   function void build_phase(uvm_phase phase);
      if(!uvm_config_db#(virtual BIU_if.drv)::get(this,"","vif",vif))
         `uvm_fatal("DRV","No VIF");
   endfunction

   task run_phase(uvm_phase phase);
      biu_txn_t t;
      forever begin
         inbox.get(t);
         // Access BUS_IN through the interface properly
         vif.BUS_IN <= 'hz;
         if(t.write_byte) begin
            vif.BUS_IN <= t.data_byte;
            vif.cb.WR  <= 1;  @(vif.cb);
            vif.cb.WR  <= 0;  vif.BUS_IN <= 'hz;
         end
         // Use clocking block for these signals
         vif.cb.OP       <= t.op;
         vif.cb.SEL_SEG  <= t.sel_seg;
         vif.cb.Relativo <= t.offset;
         vif.cb.Q_ENA <= 1; @(vif.cb); vif.cb.Q_ENA <= 0;
      end
   endtask
endclass

class monitor extends uvm_component;
   virtual BIU_if.mon vif;
   uvm_analysis_port #(biu_txn_t) ap;
   `uvm_component_utils(monitor)

   function new(string n, uvm_component p); super.new(n,p); ap=new("ap",this); endfunction

   function void build_phase(uvm_phase phase);
      if(!uvm_config_db#(virtual BIU_if.mon)::get(this,"","vif",vif))
         `uvm_fatal("MON","No VIF");
   endfunction
  
   task run_phase(uvm_phase phase);
      forever begin
        @(posedge vif.CLK);
        if(vif.Q_ENA) begin
          biu_txn_t obs;
          obs.data_byte = vif.BUS_IN;
          obs.op = vif.OP; 
          obs.sel_seg = vif.SEL_SEG;
          obs.offset = vif.Relativo;
          obs.sel_r1 = vif.SEL_Reg1;
          obs.sel_r2 = vif.SEL_Reg2;
          obs.bx     = vif.BX;
          obs.bp     = vif.BP;
          obs.di     = vif.DI;
          obs.si     = vif.SI;
          obs.sp     = vif.SP;
          ap.write(obs);
        end
      end
   endtask
endclass

class scoreboard extends uvm_component;
   uvm_analysis_imp #(biu_txn_t, scoreboard) in;
   int err_cnt;
   `uvm_component_utils(scoreboard)

   function new(string n, uvm_component p); super.new(n,p); in=new("in",this); endfunction

   function void write(biu_txn_t tr);
      // placeholder: añade tu comparación real
   endfunction
endclass



//--------------------------------------------------------------
//  COVERAGE  COLLECTOR
//--------------------------------------------------------------
class cov_collect extends uvm_component;
   uvm_analysis_imp #(biu_txn_t, cov_collect) in;
   `uvm_component_utils(cov_collect)

   // ── Covergroups ────────────────────────────────────────────
   // 1) Operación vs Segmento (ya teníamos algo parecido)
   covergroup cg_ops_seg;
      cp_op  : coverpoint op  { bins all[8]  = {[0:7]}; }
      cp_seg : coverpoint seg { bins all[4]  = {[0:3]}; }
      cross cp_op, cp_seg;
   endgroup

   // 2) Selectores de registro (Reg1, Reg2)
   covergroup cg_sel_regs;
      cp_r1 : coverpoint sel_r1 { bins all[8] = {[0:7]}; }
      cp_r2 : coverpoint sel_r2 { bins all[8] = {[0:7]}; }
      cross cp_r1, cp_r2;
   endgroup

   // 3) Uso de registros BX/BP/SP/DI/SI (basta con saber si fueron ≠ 0)
    covergroup cg_index_regs;
    bx : coverpoint bx_used { bins used = {1}; bins notused = {0}; }
    bp : coverpoint bp_used { bins used = {1}; bins notused = {0}; }
    di : coverpoint di_used { bins used = {1}; bins notused = {0}; }
    si : coverpoint si_used { bins used = {1}; bins notused = {0}; }
    sp : coverpoint sp_used { bins used = {1}; bins notused = {0}; }
    endgroup

   // señales sombra para samplear
   bit [2:0] op, sel_r1, sel_r2;
   bit [1:0] seg;
   bit bx_used, bp_used, di_used, si_used, sp_used;

   function new(string name, uvm_component parent);
      super.new(name, parent);
      cg_ops_seg  = new;
      cg_sel_regs = new;
      cg_index_regs = new;
      in = new("in", this);
   endfunction

   // recibe transacción del monitor
   function void write(biu_txn_t tr);
      // mapear campos
      op      = tr.op;
      seg     = tr.sel_seg;
      sel_r1  = tr.sel_r1;
      sel_r2  = tr.sel_r2;
      // “uso” = ¿el valor aleatorio fue distinto de 0?
      bx_used = (tr.bx != 16'h0);
      bp_used = (tr.bp != 16'h0);
      di_used = (tr.di != 16'h0);
      si_used = (tr.si != 16'h0);
      sp_used = (tr.sp != 16'h0);

      // ¡samplear!
      cg_ops_seg.sample();
      cg_sel_regs.sample();
      cg_index_regs.sample();
   endfunction
endclass


//───────────────────────────────────────────────────────────────
// 5) ENV
//───────────────────────────────────────────────────────────────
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
      tlm = new("tlm",this);
      gen = generator ::type_id::create("gen", this);
      drv = driver    ::type_id::create("drv", this);
      mon = monitor   ::type_id::create("mon", this);
      scb = scoreboard::type_id::create("scb", this);
      cov = cov_collect::type_id::create("cov", this);


      gen.outbox.connect(tlm.put_export);
      drv.inbox .connect(tlm.get_export);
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

//───────────────────────────────────────────────────────────────
// 6) TOP + TEST
//───────────────────────────────────────────────────────────────
module tb_top;
   bit CLK = 0; always #5 CLK = ~CLK;
   BIU_if IF(CLK);

   initial begin
      IF.RST = 1; repeat(3) @(posedge CLK); IF.RST = 0;
   end
  
    initial begin
     $dumpfile("dump.vcd");
     $dumpvars(0, tb_top);
  end


   // workaround para IP_WR warning
   wire IP_WR = 1'b0;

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
     // publica las tres variantes que usan tus componentes
     uvm_config_db#(virtual BIU_if)     ::set(null, "*", "vif", IF); // ← env
     uvm_config_db#(virtual BIU_if.drv) ::set(null, "*", "vif", IF); // ← driver
     uvm_config_db#(virtual BIU_if.mon) ::set(null, "*", "vif", IF); // ← monitor
     run_test("biu_test");
  end


endmodule

class biu_test extends uvm_test;
   env m_env;
   `uvm_component_utils(biu_test)
   function new(string n="biu_test", uvm_component p=null); super.new(n,p); endfunction
   function void build_phase(uvm_phase phase);
      m_env = env::type_id::create("m_env", this);
   endfunction
endclass