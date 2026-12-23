`timescale 1ns/1ps
// Ensayo aleatorio del BIU con modelo de referencia y memoria externa.
//
// La referencia no copia la FSM del DUT: numera los relojes de cada ciclo (c = 1 .. 4+n, con n
// esperas decididas por el entorno) y deduce de c el valor de cada salida. Describe el comportamiento
// previsto del módulo, incluidas las diferencias con el 8088 real que recoge el artículo.
// La memoria solo ve los terminales: retiene la dirección con ALE y responde a RD_n y WR_n.
// Uso: vvp ensayo.vvp +relojes=N +semilla=S [+corto]     (+corto: termina en el primer error)
module ensayo;
    reg clk = 0, reset_n = 0, req = 0, write_en = 0, m_io = 0, interrupt_enable = 0, READY = 1, HOLD = 0;
    reg [1:0] segment_status = 0;  reg [19:0] address = 0;  reg [7:0] write_data = 0;
    wire [7:0] read_data, A_high;  wire [3:0] A_upper;  wire [2:0] state;  tri [7:0] AD;
    wire busy, done, ALE, RD_n, WR_n, HLDA, IO_M, DT_R, DEN_n;

    DUT dut_i (.*);
    always #5 clk = ~clk;

    // ---------------- memoria externa de 1 MiB y 64 Ki puertos ----------------
    // Una sola tabla: las direcciones {1, 4'h0, A15-A0} son los puertos. Lo no escrito vale ini(dirección).
    reg [7:0] mem [0:2097151], esp [0:2097151];   // contenido real y esperado
    reg [20:0] toc [0:262143];  integer nt = 0, escr = 0;    // direcciones escritas por cualquiera de los dos
    function [7:0] ini(input [20:0] a); ini = a[7:0] ^ a[15:8] ^ {a[20:16], 3'b101}; endfunction
    function [7:0] val(input [7:0] x, input [20:0] a); val = x === 8'hxx ? ini(a) : x; endfunction
    reg [19:0] dir_l = 0;  reg io_l = 0;  reg [7:0] dato_l = 0;
    always @(negedge clk) begin                                                  // mitad del reloj
        if (ALE) begin dir_l <= {A_upper, A_high, AD}; io_l <= IO_M; end
        if (!WR_n) dato_l <= AD;
    end
    wire [20:0] sel = {io_l, dir_l};
    assign AD = RD_n ? 8'hZZ : val(mem[sel], sel);
    // WR_n se decodifica del estado y da pulsos de ancho cero al cambiar este: solo cuenta si se mantiene
    always @(posedge WR_n) begin
        #0.5 if (WR_n && reset_n) begin mem[sel] = dato_l; toc[nt] = sel; nt = nt + 1; escr = escr + 1; end
    end

    // ---------------- referencia ----------------
    integer c = 0, n = 0;                         // c: 0 libre, -1 cedido, 1..4+n reloj del ciclo
    reg [19:0] ra = 0;  reg [7:0] rd = 0, rl = 0;  reg rw = 0, rio = 0, rie = 0;  reg [1:0] rs = 0;
    wire act = c > 0, t1 = c == 1, dat = c >= 2 && c <= 3 + n, fin = act && c == 4 + n;
    wire [19:0] rfis = {rio ? 4'h0 : ra[19:16], ra[15:0]};
    wire [20:0] rsel = {rio, rfis};
    wire [7:0]  resp = val(esp[rsel], rsel);

    integer semilla, relojes, k, errores = 0, comp = 0, transf = 0, lect = 0, cesiones = 0, reinicios = 0, rst = 0;
    integer porsenal [0:13];  reg corto;
    function integer azar(input integer m); azar = $unsigned($random(semilla)) % m; endfunction

    task ver(input integer s, input [8*9-1:0] nombre, input [7:0] obs, input [7:0] esperado);
        begin
            comp = comp + 1; porsenal[s] = porsenal[s] + 1;
            if (obs !== esperado) begin
                errores = errores + 1;
                if (errores <= 5) $display("ERROR t=%0t c=%0d n=%0d %0s=%b esperado=%b", $time, c, n, nombre, obs, esperado);
                if (corto) begin $display("DETECTADO"); $finish; end
            end
        end
    endtask

    function [2:0] cod(input integer x);          // código de estado que publica el DUT
        cod = x == 0 ? 0 : x == -1 ? 6 : x <= 3 ? x : x == 4 + n ? 5 : 4;
    endfunction

    initial begin
        if (!$value$plusargs("relojes=%d", relojes)) relojes = 100000;
        if (!$value$plusargs("semilla=%d", semilla)) semilla = 8088;
        corto = $test$plusargs("corto");
        for (k = 0; k < 14; k = k + 1) porsenal[k] = 0;
        repeat (3) @(posedge clk);
        #1 reset_n = 1;
        for (k = 0; k < relojes; k = k + 1) begin
            @(posedge clk);
            // avance de la referencia con las entradas presentes en el flanco
            if (!reset_n) c = 0;
            else if (c == 0) begin
                if (HOLD) begin c = -1; cesiones = cesiones + 1; end
                else if (req) begin
                    c = 1; n = azar(3) == 0 ? 0 : azar(8);
                    ra = address; rd = write_data; rw = write_en; rio = m_io; rs = segment_status; rie = interrupt_enable;
                end
            end else if (c == -1) c = HOLD ? -1 : 0;
            else if (c < 4 + n) begin
                c = c + 1;
                if (c == 4 + n) begin                    // aquí sube WR_n o RD_n: la transferencia queda hecha
                    transf = transf + 1; if (!rw) begin lect = lect + 1; rl = resp; end
                    else begin esp[rsel] = rd; toc[nt] = rsel; nt = nt + 1; end
                end
            end else begin
                if (HOLD) begin c = -1; cesiones = cesiones + 1; end else c = 0;
            end
            // estímulos nuevos; todos cambian en cada reloj, también a mitad de un ciclo
            #1;
            if (rst > 0) begin rst = rst - 1; if (rst == 0) reset_n = 1; end
            else if (azar(400) == 0) begin rst = 1 + azar(3); reset_n = 0; c = 0; rl = 0; reinicios = reinicios + 1; end
            req = azar(2); write_en = azar(2); m_io = azar(2); interrupt_enable = azar(2); segment_status = azar(4);
            address = azar(2) ? $random(semilla) : {azar(4), 6'd0, 8'hA5, 4'd0} + azar(4);
            write_data = $random(semilla);
            HOLD = HOLD ? azar(3) != 0 : azar(10) == 0;
            READY = (c >= 3 && c <= 3 + n) ? c == 3 + n : azar(2);        // fuera de T3 y Tw no debe influir
            // comprobación con las señales estables
            #7;
            ver(0, "state", state, cod(c));                 ver(1, "busy", busy, act);
            ver(2, "done", done, fin);                      ver(3, "ALE", ALE, t1);
            ver(4, "RD_n", RD_n, !(dat && !rw));            ver(5, "WR_n", WR_n, !(dat && rw));
            ver(6, "DEN_n", DEN_n, !dat);                   ver(7, "HLDA", HLDA, c == -1);
            ver(8, "IO_M", IO_M, act && rio);               ver(9, "DT_R", DT_R, act && rw);
            ver(10, "A_high", A_high, act ? ra[15:8] : 8'h00);
            ver(11, "A_upper", A_upper, t1 ? rfis[19:16] : act ? {1'b0, rie, rs} : 4'h0);
            ver(12, "AD", AD, t1 ? ra[7:0] : act && rw ? rd : dat ? resp : 8'hZZ);
            ver(13, "read_data", read_data, rl);
        end
        // al terminar, todo lo escrito debe coincidir con lo esperado
        if (escr != transf - lect) begin errores = errores + 1; $display("ERROR escrituras=%0d", escr); end
        for (k = 0; k < nt; k = k + 1) if (mem[toc[k]] !== esp[toc[k]]) errores = errores + 1;
        if (corto && errores > 0) $display("DETECTADO");
        $display("RESUMEN errores=%0d comparaciones=%0d transferencias=%0d lecturas=%0d cesiones=%0d reinicios=%0d relojes=%0d",
                 errores, comp, transf, lect, cesiones, reinicios, relojes);
        $finish;
    end
endmodule
