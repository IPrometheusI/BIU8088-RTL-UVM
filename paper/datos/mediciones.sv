`timescale 1ns/1ps
// Mediciones del BIU para el artículo: ritmo de transferencia, espera de HOLD, líneas que se
// liberan durante HLDA y formas de onda. Escribe una línea de texto por dato.
module mediciones;
    reg clk = 0, reset_n = 0, req = 0, write_en = 0, m_io = 0, interrupt_enable = 1, READY = 1, HOLD = 0;
    reg [1:0] segment_status = 2'b11;  reg [19:0] address = 0;  reg [7:0] write_data = 0, dato = 8'hC3;
    wire [7:0] read_data;  tri [7:0] AD, A_high;  tri [3:0] A_upper;  tri RD_n, WR_n, IO_M, DT_R, DEN_n;
    wire [2:0] state;  wire busy, done, ALE, HLDA;
    DUT dut_i (.*);
    always #5 clk = ~clk;
    assign AD = RD_n ? 8'hZZ : dato;

    // Las 25 líneas que la hoja de datos deja en alta impedancia durante HLDA, con una fuente débil
    // en cada una: la línea sigue a la fuente solo si el DUT la ha soltado.
    reg sonda = 0, nivel = 0;
    wire [24:0] lineas = {AD, A_high, A_upper, RD_n, WR_n, IO_M, DT_R, DEN_n};
    assign (weak0, weak1) AD = sonda ? {8{nivel}} : 8'hZZ;
    assign (weak0, weak1) A_high = sonda ? {8{nivel}} : 8'hZZ;
    assign (weak0, weak1) A_upper = sonda ? {4{nivel}} : 4'hZ;
    wire debil = sonda ? nivel : 1'bz;
    assign (weak0, weak1) RD_n = debil;
    assign (weak0, weak1) WR_n = debil;
    assign (weak0, weak1) IO_M = debil;
    assign (weak0, weak1) DT_R = debil;
    assign (weak0, weak1) DEN_n = debil;
    reg [24:0] l0, l1, libres;

    integer n, k, e, w, t0, fase, sale_ale, cambia_ad;  integer rel = 0;
    always @(posedge clk) rel = rel + 1;
    // esperas: READY baja en T3 y vuelve cuando ya han pasado n relojes de espera
    always @(posedge clk) #1 begin
        if (state == 1) w = 0;
        if (state == 3 || state == 4) begin READY = w >= n; w = w + 1; end else READY = 1;
    end
    always @(negedge ALE) sale_ale = $time;
    always @(AD) if (state == 2) cambia_ad = $time;

    task paso; begin @(posedge clk); #1; end endtask
    task reinicia; begin HOLD = 0; req = 0; reset_n = 0; paso; paso; reset_n = 1; end endtask
    task pide(input wr, input io, input [19:0] a, input [7:0] d);
        begin write_en = wr; m_io = io; address = a; write_data = d; req = 1; end
    endtask
    task onda(input integer esc, input integer cuantos);
        repeat (cuantos) begin
            @(negedge clk);
            $display("ONDA %0d %0d %h %h %h %b %b %b %b %b %b %b %b %b %b %b", esc, state, AD, A_high, A_upper,
                     ALE, RD_n, WR_n, DEN_n, DT_R, IO_M, READY, HOLD, HLDA, done, req);
        end
    endtask

    initial begin
        // ritmo con solicitudes continuas
        for (n = 0; n <= 7; n = n + 1) begin
            reinicia; pide(n % 2, 0, 20'h12345, 8'h5A);
            @(posedge done); t0 = rel; repeat (1000) @(posedge done);
            $display("RITMO %0d %0d", n, rel - t0);
        end
        // HOLD activado justo después de entrar en cada reloj del ciclo; e: flancos hasta HLDA
        for (n = 0; n <= 3; n = n + 1) for (fase = 0; fase <= 4 + n; fase = fase + 1) begin
            reinicia; pide(1, 0, 20'h12345, 8'h5A); if (fase == 0) req = 1;
            repeat (fase) paso;
            HOLD = 1; e = 0;
            while (!HLDA) begin paso; e = e + 1; end
            $display("HOLD %0d %0d %0d", n, fase, e);
            HOLD = 0; paso;
        end
        // líneas liberadas durante HLDA
        n = 0; reinicia; HOLD = 1; paso; paso; sonda = 1;
        nivel = 0; #1 l0 = lineas; nivel = 1; #1 l1 = lineas; sonda = 0;
        libres = ~l0 & l1; e = 0; for (k = 0; k < 25; k = k + 1) e = e + (libres[k] === 1'b1);
        $display("LIBRES %0d %b", e, libres);
        // margen entre la bajada de ALE y el cambio de AD, y solicitud de un reloj durante un ciclo activo
        reinicia; pide(1, 0, 20'h12345, 8'h5A); paso; paso; req = 0;
        $display("RETENCION_PS %0d", (cambia_ad - sale_ale) * 1000);
        pide(1, 0, 20'h54321, 8'hA5); paso; req = 0; e = 0; repeat (12) begin paso; if (state == 1) e = e + 1; end
        $display("SOLICITUD_PERDIDA %0d", e == 0);
        // formas de onda: lectura de memoria con una espera, escritura en un puerto y HOLD en T2
        n = 1; reinicia; paso; fork onda(1, 13); begin
            pide(0, 0, 20'h12345, 0); paso; req = 0; repeat (5) paso;
            n = 0; pide(1, 1, 20'h003F8, 8'h5A); paso; req = 0; end join
        n = 0; reinicia; paso; fork onda(2, 10); begin
            pide(1, 0, 20'hB8000, 8'h41); paso; req = 0; paso; HOLD = 1; repeat (4) paso; HOLD = 0; end join
        $finish;
    end
endmodule
