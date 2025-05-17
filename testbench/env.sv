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
