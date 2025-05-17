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
