`include "uvm_macros.svh"
import uvm_pkg::*;
import biu_pkg::*;

class generator extends uvm_component;
    uvm_blocking_put_port #(biu_txn_t)  outbox;
    rand biu_txn_t tx;
    cg_ops        cov;

    `uvm_component_utils(generator)

    function new(string name, uvm_component parent);
        super.new(name, parent);
        outbox = new("outbox", this);
        cov    = new;
    endfunction

    virtual task run_phase(uvm_phase phase);
        repeat (1000) begin
            assert(randomize(tx) with {
                tx.write_byte dist {1:=60, 0:=40};
                tx.read_byte  dist {1:=30, 0:=70};
                tx.op inside {[0:7]};
                tx.sel_seg inside {[0:3]};
            }) else `uvm_fatal("GEN", "¡No pude randomizar!");

            outbox.put(tx);
            cov.ops_cg.sample(tx.op, tx.sel_seg);  // cobertura funcional
        end
    endtask
endclass
