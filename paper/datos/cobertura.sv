`timescale 1ns/1ps
// Monitor pasivo de cobertura. Se compila como segundo módulo raíz junto a cualquiera de los dos
// testbenches; `RUTA es la instancia del DUT que se observa.
module cobertura;
    reg comb [0:255], arco [0:63], hold [0:6], rst [0:6];
    integer k, w = 0, nc = 0, na = 0, nh = 0, nr = 0, ciclos = 0;
    reg [2:0] ant = 0;  reg h_ant = 0, r_ant = 0;
    initial begin
        for (k = 0; k < 256; k = k + 1) comb[k] = 0;
        for (k = 0; k < 64; k = k + 1) arco[k] = 0;
        for (k = 0; k < 7; k = k + 1) begin hold[k] = 0; rst[k] = 0; end
    end
    always @(negedge `RUTA.reset_n) if ($time > 0 && r_ant && !rst[ant]) begin rst[ant] = 1; nr = nr + 1; end
    always @(negedge `RUTA.clk) begin
        if (`RUTA.reset_n && r_ant) begin
            if (!arco[{ant, `RUTA.state}]) begin arco[{ant, `RUTA.state}] = 1; na = na + 1; end
            if (`RUTA.HOLD && !h_ant && !hold[`RUTA.state]) begin hold[`RUTA.state] = 1; nh = nh + 1; end
            if (`RUTA.state == 1) w = 0;
            if (`RUTA.state == 4) w = w + 1;
            if (`RUTA.state == 5) begin
                ciclos = ciclos + 1;
                k = {`RUTA.write_en_q, `RUTA.m_io_q, `RUTA.segment_status_q, `RUTA.interrupt_enable_q, 3'b000} + w;
                if (w < 8 && !comb[k]) begin comb[k] = 1; nc = nc + 1; end
            end
        end
        ant = `RUTA.state; h_ant = `RUTA.HOLD; r_ant = `RUTA.reset_n;
    end
    // HOLD no puede subir en el estado HOLD: allí ya está activo. Quedan seis fases.
    final $display("COBERTURA combinaciones=%0d arcos=%0d hold=%0d reinicio=%0d ciclos=%0d", nc, na, nh, nr, ciclos);
endmodule
