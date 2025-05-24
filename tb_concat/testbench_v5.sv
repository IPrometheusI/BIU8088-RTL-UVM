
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