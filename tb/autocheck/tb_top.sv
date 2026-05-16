`timescale 1ns/1ps

module tb_top;
    localparam ST_IDLE = 3'd0;
    localparam ST_T1   = 3'd1;
    localparam ST_T2   = 3'd2;
    localparam ST_T3   = 3'd3;
    localparam ST_TW   = 3'd4;
    localparam ST_T4   = 3'd5;
    localparam ST_HOLD = 3'd6;

    reg         clk;
    reg         reset_n;
    reg         req;
    reg         write_en;
    reg         m_io;
    reg  [1:0]  segment_status;
    reg         interrupt_enable;
    reg  [19:0] address;
    reg  [7:0]  write_data;
    wire [7:0]  read_data;
    wire        busy;
    wire        done;

    tri  [7:0]  AD;
    wire [7:0]  A_high;
    wire [3:0]  A_upper;
    wire        ALE;
    wire        RD_n;
    wire        WR_n;
    reg         READY;
    reg         HOLD;
    wire        HLDA;
    wire        IO_M;
    wire        DT_R;
    wire        DEN_n;
    wire [2:0]  state;

    reg  [7:0]  mem_drive_data;
    reg         mem_drive_en;
    integer     failures;

    assign AD = mem_drive_en ? mem_drive_data : 8'hZZ;

    DUT dut_i (
        .clk              (clk),
        .reset_n          (reset_n),
        .req              (req),
        .write_en         (write_en),
        .m_io             (m_io),
        .segment_status   (segment_status),
        .interrupt_enable (interrupt_enable),
        .address          (address),
        .write_data       (write_data),
        .read_data        (read_data),
        .busy             (busy),
        .done             (done),
        .AD               (AD),
        .A_high           (A_high),
        .A_upper          (A_upper),
        .ALE              (ALE),
        .RD_n             (RD_n),
        .WR_n             (WR_n),
        .READY            (READY),
        .HOLD             (HOLD),
        .HLDA             (HLDA),
        .IO_M             (IO_M),
        .DT_R             (DT_R),
        .DEN_n            (DEN_n),
        .state            (state)
    );

    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    task automatic check;
        input condition;
        input [8*96-1:0] message;
        begin
            if (!condition) begin
                failures = failures + 1;
                $display("[%0t] ERROR: %0s", $time, message);
            end
        end
    endtask

    task automatic tick;
        begin
            @(posedge clk);
            #1;
        end
    endtask

    task automatic reset_dut;
        begin
            reset_n = 1'b0;
            req = 1'b0;
            write_en = 1'b0;
            m_io = 1'b0;
            segment_status = 2'b10;
            interrupt_enable = 1'b0;
            address = 20'h00000;
            write_data = 8'h00;
            READY = 1'b1;
            HOLD = 1'b0;
            mem_drive_data = 8'h00;
            mem_drive_en = 1'b0;
            repeat (3) tick();
            reset_n = 1'b1;
            tick();
            check(state == ST_IDLE, "reset deja el BIU en IDLE");
            check(RD_n == 1'b1 && WR_n == 1'b1, "reset desactiva RD_n y WR_n");
            check(AD === 8'hZZ, "reset libera el bus AD");
        end
    endtask

    task automatic start_cycle;
        input        is_write;
        input        is_io;
        input [19:0] addr;
        input [7:0]  data;
        begin
            address = addr;
            write_data = data;
            write_en = is_write;
            m_io = is_io;
            segment_status = 2'b11;
            interrupt_enable = 1'b1;
            req = 1'b1;
            tick();
            req = 1'b0;
        end
    endtask

    task automatic test_memory_write;
        begin
            $display("TEST: escritura de memoria T1-T4");
            READY = 1'b1;
            start_cycle(1'b1, 1'b0, 20'hABCDE, 8'h5A);

            check(state == ST_T1, "write: estado T1");
            check(ALE == 1'b1, "write: ALE activo en T1");
            check(AD === 8'hDE, "write: AD lleva A7-A0 en T1");
            check(A_high == 8'hBC, "write: A_high lleva A15-A8");
            check(A_upper == 4'hA, "write: A_upper lleva A19-A16");

            tick();
            check(state == ST_T2, "write: estado T2");
            check(ALE == 1'b0, "write: ALE inactivo despues de T1");
            check(WR_n == 1'b0 && RD_n == 1'b1, "write: WR_n activo bajo");
            check(DEN_n == 1'b0 && DT_R == 1'b1, "write: transceiver en transmision");
            check(AD === 8'h5A, "write: AD lleva el dato en T2");

            tick();
            check(state == ST_T3, "write: estado T3");
            check(WR_n == 1'b0, "write: WR_n sigue activo en T3");

            tick();
            check(state == ST_T4, "write: estado T4");
            check(done == 1'b1, "write: done activo en T4");
            check(WR_n == 1'b1, "write: WR_n inactivo en T4");

            tick();
            check(state == ST_IDLE, "write: retorna a IDLE");
            check(AD === 8'hZZ, "write: libera AD en IDLE");
        end
    endtask

    task automatic test_memory_read;
        begin
            $display("TEST: lectura de memoria");
            READY = 1'b1;
            mem_drive_data = 8'hC3;
            mem_drive_en = 1'b0;
            start_cycle(1'b0, 1'b0, 20'h12345, 8'h00);

            check(state == ST_T1, "read: estado T1");
            check(AD === 8'h45, "read: AD lleva A7-A0 en T1");

            tick();
            mem_drive_en = 1'b1;
            check(state == ST_T2, "read: estado T2");
            check(RD_n == 1'b0 && WR_n == 1'b1, "read: RD_n activo bajo");
            check(DT_R == 1'b0 && DEN_n == 1'b0, "read: transceiver en recepcion");

            tick();
            check(state == ST_T3, "read: estado T3");

            tick();
            mem_drive_en = 1'b0;
            check(state == ST_T4, "read: estado T4");
            check(read_data == 8'hC3, "read: captura dato desde AD");

            tick();
            check(state == ST_IDLE, "read: retorna a IDLE");
        end
    endtask

    task automatic test_wait_state;
        begin
            $display("TEST: READY bajo inserta Tw");
            READY = 1'b0;
            mem_drive_data = 8'h7E;
            mem_drive_en = 1'b0;
            start_cycle(1'b0, 1'b0, 20'h22220, 8'h00);

            tick();
            mem_drive_en = 1'b1;
            check(state == ST_T2, "wait: estado T2");

            tick();
            check(state == ST_T3, "wait: estado T3");

            tick();
            check(state == ST_TW, "wait: entra en Tw cuando READY=0");
            check(RD_n == 1'b0, "wait: mantiene RD_n activo en Tw");

            READY = 1'b1;
            tick();
            mem_drive_en = 1'b0;
            check(state == ST_T4, "wait: sale a T4 cuando READY=1");
            check(read_data == 8'h7E, "wait: captura dato al salir de Tw");

            tick();
            check(state == ST_IDLE, "wait: retorna a IDLE");
        end
    endtask

    task automatic test_io_cycle;
        begin
            $display("TEST: ciclo de I/O");
            READY = 1'b1;
            start_cycle(1'b1, 1'b1, 20'hF00AA, 8'h11);

            check(state == ST_T1, "io: estado T1");
            check(IO_M == 1'b1, "io: IO_M alto para I/O");
            check(A_upper == 4'h0, "io: A19-A16 en cero para I/O");

            tick();
            check(state == ST_T2, "io: estado T2");
            check(IO_M == 1'b1, "io: IO_M se mantiene durante el ciclo");

            tick();
            tick();
            check(state == ST_T4, "io: llega a T4");

            tick();
            check(state == ST_IDLE, "io: retorna a IDLE");
        end
    endtask

    task automatic test_hold;
        begin
            $display("TEST: HOLD/HLDA");
            HOLD = 1'b1;
            tick();
            check(state == ST_HOLD, "hold: IDLE concede HOLD");
            check(HLDA == 1'b1, "hold: HLDA activo");
            check(AD === 8'hZZ, "hold: AD en alta impedancia");

            HOLD = 1'b0;
            tick();
            check(state == ST_IDLE, "hold: retorna a IDLE al liberar HOLD");

            HOLD = 1'b0;
            READY = 1'b1;
            start_cycle(1'b1, 1'b0, 20'h33330, 8'hA5);
            tick();
            HOLD = 1'b1;
            check(state == ST_T2, "hold activo durante ciclo: aun T2");
            check(HLDA == 1'b0, "hold activo durante ciclo: no concede antes de T4");

            tick();
            check(state == ST_T3, "hold activo durante ciclo: aun T3");
            check(HLDA == 1'b0, "hold activo durante ciclo: HLDA sigue bajo");

            tick();
            check(state == ST_T4, "hold activo durante ciclo: completa T4");

            tick();
            check(state == ST_HOLD, "hold activo durante ciclo: concede despues de T4");
            check(HLDA == 1'b1, "hold activo durante ciclo: HLDA alto");

            HOLD = 1'b0;
            tick();
            check(state == ST_IDLE, "hold activo durante ciclo: retorna a IDLE");
        end
    endtask

    initial begin
        failures = 0;
        $dumpfile("biu_8088.vcd");
        $dumpvars(0, tb_top);

        reset_dut();
        test_memory_write();
        test_memory_read();
        test_wait_state();
        test_io_cycle();
        test_hold();

        if (failures == 0) begin
            $display("PASS: todos los tests del BIU 8088 pasaron");
        end else begin
            $display("FAIL: %0d errores encontrados", failures);
            $fatal(1);
        end
        $finish;
    end

endmodule
