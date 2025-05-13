///////////////////////////////////////////////////////////////////////
//
//  DUT.v
//  
//  This module merges al the modules for DUT (GEN_DIR, buffer, SEG_Bank, queue)
//
///////////////////////////////////////////////////////////////////////


`include "GEN_DIR/GEN_DIR.v"
`include "GEN_DIR/ALU_16bits.v"
`include "GEN_DIR/ALU_20bits.v"
`include "GEN_DIR/Mux4a1.v"
`include "GEN_DIR/Mux8a1.v"

`include "buffer/buffer.v"
`include "buffer/Mux2a1.v"
`include "buffer/RegistroBUF.v"

`include "queue/queue.v"
`include "queue/Reg8bits.v"

`include "SEG_Bank/SEG_Bank.v"
`include "SEG_Bank/RegistroIP.v"
`include "SEG_Bank/Reg16bits.v"

module DUT (CLK, RST,                                                                               //General
            BUS_IN, BUS_EX, WR, RD, iWR, iRD,                                                       //buffer
            OP, SEL_SEG, SEL_Reg1, SEL_Reg2, Relativo, SP, BP, DI, SI, BX, DIR,                     //GEN_DIR
            INST, Q_ENA,                                                                            //queue
            WR_ENA, DATA_REG, IP_SUM);                                                              //SEG_Bank                                                         
    
    input CLK, RST;
    
    inout [7:0] BUS_IN, BUS_EX;
    input WR, RD;
    inout iWR, iRD;

    input [2:0] OP, SEL_Reg1, SEL_Reg2;
    input [1:0] SEL_SEG;

    //Registers
    input [15:0] SP, BP, DI, SI, BX, Relativo;
    reg [15:0] CS, ES, SS, DS, IP;
    output reg [31:0] INST;

    input WR_ENA, Q_ENA, IP_SUM;
    input [15:0] DATA_REG;

    output reg [19:0] DIR;

    //Banco de Interfaz
    /*
        Falta sumar a registro IP cuando OP lea una intruccion IP = IP + 1
    */
    SEG_Bank Bank(CLK, WR_ENA, SEL_SEG, DATA_REG, CS, SS, ES, DS, IP, IP_WR, IP_SUM);


    //Generador de direccion
    GEN_DIR Generator(CLK, OP, SEL_SEG, SEL_Reg1, SEL_Reg2,
                      CS, ES, SS, DS, IP, Relativo,
                      SP, BP, DI, SI, BX, 
                      DIR);

    //Buffer
    buffer BUF(CLK, RST, BUS_IN, BUS_EX, WR, RD, iWR, iRD);

    
    //Pila de instrucciones
    queue INST_QUEUE(CLK, RST, Q_ENA, BUS_EX, INST);



endmodule