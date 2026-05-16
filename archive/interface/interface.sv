///////////////////////////////////////////////////////////////////////
//
//  interface.v
//  
//  This module act as bridge between DUT and tester
//
///////////////////////////////////////////////////////////////////////


    /*
        logic     -> funciona como wire o reg pero tiene 4 estados
        byte      -> 8 bits con signo tiene 
        bit       -> un solo bit tiene 2 estados
        int       -> 32 bits de longitud
        short int -> 16 bits
        long int  -> 64 bits
    */

    interface dut_if (
    input  logic CLK,
    input  logic RST
);
    // ――― Bus de datos ―――
    logic [7:0] BUS_IN;
    logic [7:0] BUS_EX;

    // ――― Control de buffer ―――
    logic WR, RD;
    logic iWR, iRD;

    // ――― Control GEN_DIR ―――
    logic [2:0] OP;
    logic [1:0] SEL_SEG;
    logic [2:0] SEL_Reg1, SEL_Reg2;
    logic [15:0] SP, BP, DI, SI, BX, Relativo;

    // ――― SEG_Bank / Queue ―――
    logic WR_ENA, Q_ENA, IP_SUM;
    logic [15:0] DATA_REG;

    // ――― Salidas del DUT ―――
    logic [31:0] INST;
    logic [19:0] DIR;

    // Ejemplo de modport: el DUT **consume** todas las entradas
    //   y produce las salidas.
    modport dut_mp (
        input  CLK, RST,
               BUS_IN, BUS_EX, WR, RD, iWR, iRD,
               OP, SEL_SEG, SEL_Reg1, SEL_Reg2,
               SP, BP, DI, SI, BX, Relativo,
               WR_ENA, Q_ENA, IP_SUM, DATA_REG,
        output INST, DIR
    );

endinterface


















///////////////////////////////////////////////////////////////////////