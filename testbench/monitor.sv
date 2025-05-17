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
