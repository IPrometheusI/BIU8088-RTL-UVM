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
