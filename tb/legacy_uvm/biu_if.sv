`timescale 1ns/1ps
interface BIU_if (input bit CLK);

    // ========= RESET =========
    logic RST;

    // ========= BUFFER =========
    tri   [7:0] BUS_IN , BUS_EX;
    logic       WR, RD, iWR, iRD;

    // ========= GEN_DIR / ALU =========
    logic [2:0] OP, SEL_Reg1, SEL_Reg2;
    logic [1:0] SEL_SEG;
    logic [15:0] Relativo, SP, BP, DI, SI, BX;
    logic [19:0] DIR;

    // ========= COLA DE INSTRUCCIÓN =========
    logic        Q_ENA;
    logic [7:0]  INST;

    // ========= SEG_Bank =========
    logic        WR_ENA;
    logic [15:0] DATA_REG;    // Dato a escribir en segmento
    logic        IP_SUM;      // Incrementa IP

    // ----------- clocking block ------------
    clocking cb @(posedge CLK);
        default input #1ns output #0ns;
        // señales manejadas por el DRIVER
        output WR, RD, iWR, iRD, Q_ENA, WR_ENA, OP,
               SEL_SEG, SEL_Reg1, SEL_Reg2,
               Relativo, SP, BP, DI, SI, BX,
               DATA_REG, IP_SUM;
        inout  BUS_IN, BUS_EX;

        // señales leídas por el MONITOR / SCOREBOARD
        input  DIR, INST;
    endclocking

    // ----------- modports ------------
    modport drv (clocking cb, output CLK, RST);
    modport mon (clocking cb, input  CLK, RST);

endinterface
