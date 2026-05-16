`timescale 1ns/1ps

// BIU simplificado para un 8088 en modo minimo.
//
// Modela el comportamiento de ciclo de bus descrito en la hoja de datos:
// - T1: direccion en AD[7:0], A_high[7:0] y A_upper[3:0]; ALE activo.
// - T2/T3/Tw: bus AD usado como datos; RD_n/WR_n activos bajos.
// - Tw: insertado mientras READY esta bajo.
// - T4: finaliza el ciclo y emite DONE por un ciclo.
// - HOLD/HLDA: el bus se cede al terminar T4 o desde IDLE.
module DUT (
    input  wire        clk,
    input  wire        reset_n,

    // Interfaz interna tipo EU/BIU
    input  wire        req,
    input  wire        write_en,
    input  wire        m_io,
    input  wire [1:0]  segment_status,
    input  wire        interrupt_enable,
    input  wire [19:0] address,
    input  wire [7:0]  write_data,
    output reg  [7:0]  read_data,
    output wire        busy,
    output wire        done,

    // Bus externo minimo 8088
    inout  wire [7:0]  AD,
    output reg  [7:0]  A_high,
    output reg  [3:0]  A_upper,
    output reg         ALE,
    output reg         RD_n,
    output reg         WR_n,
    input  wire        READY,
    input  wire        HOLD,
    output reg         HLDA,
    output reg         IO_M,
    output reg         DT_R,
    output reg         DEN_n,

    // Observabilidad para verificacion
    output wire [2:0]  state
);

    localparam ST_IDLE = 3'd0;
    localparam ST_T1   = 3'd1;
    localparam ST_T2   = 3'd2;
    localparam ST_T3   = 3'd3;
    localparam ST_TW   = 3'd4;
    localparam ST_T4   = 3'd5;
    localparam ST_HOLD = 3'd6;

    reg [2:0]  state_r;
    reg [2:0]  state_next;
    reg [19:0] address_q;
    reg [7:0]  write_data_q;
    reg        write_en_q;
    reg        m_io_q;
    reg [1:0]  segment_status_q;
    reg        interrupt_enable_q;
    reg [7:0]  ad_out;
    reg        ad_oe;

    assign AD    = ad_oe ? ad_out : 8'hZZ;
    assign state = state_r;
    assign busy  = (state_r != ST_IDLE) && (state_r != ST_HOLD);
    assign done  = (state_r == ST_T4);

    always @(*) begin
        state_next = state_r;

        case (state_r)
            ST_IDLE: begin
                if (HOLD) begin
                    state_next = ST_HOLD;
                end else if (req) begin
                    state_next = ST_T1;
                end
            end

            ST_T1: begin
                state_next = ST_T2;
            end

            ST_T2: begin
                state_next = ST_T3;
            end

            ST_T3: begin
                state_next = READY ? ST_T4 : ST_TW;
            end

            ST_TW: begin
                state_next = READY ? ST_T4 : ST_TW;
            end

            ST_T4: begin
                state_next = HOLD ? ST_HOLD : ST_IDLE;
            end

            ST_HOLD: begin
                state_next = HOLD ? ST_HOLD : ST_IDLE;
            end

            default: begin
                state_next = ST_IDLE;
            end
        endcase
    end

    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            state_r            <= ST_IDLE;
            address_q          <= 20'h00000;
            write_data_q       <= 8'h00;
            write_en_q         <= 1'b0;
            m_io_q             <= 1'b0;
            segment_status_q   <= 2'b10;
            interrupt_enable_q <= 1'b0;
            read_data          <= 8'h00;
        end else begin
            state_r <= state_next;

            if (state_r == ST_IDLE && req && !HOLD) begin
                address_q          <= address;
                write_data_q       <= write_data;
                write_en_q         <= write_en;
                m_io_q             <= m_io;
                segment_status_q   <= segment_status;
                interrupt_enable_q <= interrupt_enable;
            end

            if (!write_en_q && (state_r == ST_T3 || state_r == ST_TW) && READY) begin
                read_data <= AD;
            end
        end
    end

    always @(*) begin
        ad_out  = 8'h00;
        ad_oe   = 1'b0;
        A_high  = 8'h00;
        A_upper = 4'h0;
        ALE     = 1'b0;
        RD_n    = 1'b1;
        WR_n    = 1'b1;
        HLDA    = 1'b0;
        IO_M    = m_io_q;
        DT_R    = write_en_q;
        DEN_n   = 1'b1;

        case (state_r)
            ST_IDLE: begin
                IO_M  = 1'b0;
                DT_R  = 1'b0;
                DEN_n = 1'b1;
            end

            ST_T1: begin
                ad_out  = address_q[7:0];
                ad_oe   = 1'b1;
                A_high  = address_q[15:8];
                A_upper = m_io_q ? 4'h0 : address_q[19:16];
                ALE     = 1'b1;
                IO_M    = m_io_q;
                DT_R    = write_en_q;
            end

            ST_T2,
            ST_T3,
            ST_TW: begin
                A_high  = address_q[15:8];
                A_upper = {1'b0, interrupt_enable_q, segment_status_q};
                IO_M    = m_io_q;
                DT_R    = write_en_q;
                DEN_n   = 1'b0;

                if (write_en_q) begin
                    ad_out = write_data_q;
                    ad_oe  = 1'b1;
                    WR_n   = 1'b0;
                end else begin
                    RD_n   = 1'b0;
                end
            end

            ST_T4: begin
                A_high  = address_q[15:8];
                A_upper = {1'b0, interrupt_enable_q, segment_status_q};
                IO_M    = m_io_q;
                DT_R    = write_en_q;
                DEN_n   = 1'b1;

                if (write_en_q) begin
                    ad_out = write_data_q;
                    ad_oe  = 1'b1;
                end
            end

            ST_HOLD: begin
                HLDA  = 1'b1;
                IO_M  = 1'b0;
                DT_R  = 1'b0;
                DEN_n = 1'b1;
            end
        endcase
    end

endmodule
