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
