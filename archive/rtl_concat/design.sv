///////////////////////////////////////////////////////////////////////
//
//  buffer.v
//  
//  This module serves as the IN/OUT Reg module
//
///////////////////////////////////////////////////////////////////////

//`include "queue/Reg8bits.v"
//`include "buffer/Mux2a1.v"
//`include "buffer/RegistroBUF.v"

//`include "Reg8bits.v"
//`include "Mux2a1.v"
//`include "RegistroBUF.v"

`timescale 1ns/1ns
module buffer (CLK, RST, BUS_IN, BUS_EX, WR, RD, iWR, iRD);

    input CLK, RST, WR, RD, iWR, iRD;
    inout wire [7:0] BUS_IN, BUS_EX;


    wire [7:0] MUX_OUT;
    Mux2a1 MUX(BUS_IN, BUS_EX, WR, MUX_OUT);

    wire [7:0] Reg_OUT;
    Reg8bits Reg(CLK, RST, MUX_OUT, Reg_OUT, (WR | iRD));

    RegistroBUF B1(Reg_OUT, RD, BUS_IN);
    RegistroBUF B2(Reg_OUT, iWR, BUS_EX);
    
endmodule
///////////////////////////////////////////////////////////////////////
//
//  Mux2a1.v
//  
//  This module serves as a MUX(2-1)
//
///////////////////////////////////////////////////////////////////////

`timescale 1ns/1ns

module Mux2a1 (A, B, SEL, OUT);

    input [7:0] A, B;
    input SEL;
    output reg [7:0] OUT;

    always @(A or B or SEL) begin
        
        case (SEL)
            1'b0: OUT = A; 
            1'b1: OUT = B;
            default: ;
        endcase
    end
    
endmodule
///////////////////////////////////////////////////////////////////////
//
//  RegistroBUF.v
//  
//  This module serves as a buffer
//
///////////////////////////////////////////////////////////////////////
`timescale 1ns/1ns

module RegistroBUF (IN, ENA, OUT);

    input [7:0] IN;
    input ENA;
    output wire [7:0] OUT;

    assign OUT = ENA ? IN : 8'h00;
    
endmodule
///////////////////////////////////////////////////////////////////////
//
//  ALU_16bits.v
//  
//  Este modulo realiza una suma de dos numeros de 16 bits (SEG + DESP)
//
///////////////////////////////////////////////////////////////////////

`timescale 1ns/1ns

module ALU_16bits (A, B, S);


    input [15:0] A;     //Corresponde al registro de segmento
    input [15:0] B;     //Corresponde al desplazamiento 
    output wire [15:0] S;

    assign S = A + B;
    
endmodule
///////////////////////////////////////////////////////////////////////
//
//  ALU_20bits.v
//  
//  Este modulo realiza una suma de dos numeros de 20 bits (SEGx10H + DESP)
//
///////////////////////////////////////////////////////////////////////

`timescale 1ns/1ns

module ALU_20bits (A, B, S);


    input [19:0] A;     //Corresponde al registro de segmento
    input [19:0] B;     //Corresponde al desplazamiento 
    output wire [19:0] S;

    assign S = A + B;
    
endmodule
///////////////////////////////////////////////////////////////////////
//
//  GEN_DIR.v
//  
//  This module serves as a general block for GEN_DIR
//
///////////////////////////////////////////////////////////////////////


//`include "GEN_DIR/ALU_16bits.v"
//`include "GEN_DIR/ALU_20bits.v"
//`include "GEN_DIR/Mux4a1.v"
//`include "GEN_DIR/Mux8a1.v"
`timescale 1ns/1ns

module GEN_DIR (CLK, OP, SEL_SEG, SEL_Reg1, SEL_Reg2,
                CS, ES, SS, DS, IP, Relativo,
                SP, BP, DI, SI, BX, 
                DIR);
    
    input CLK;
    input [2:0] OP, SEL_Reg1, SEL_Reg2;
    input [1:0] SEL_SEG;
    input [15:0] CS, ES, SS, DS, IP, Relativo;
    input [15:0] SP, BP, DI, SI, BX;
    output [19:0] DIR;

    // Señales internas
    wire [15:0] Reg1, Reg2;
    reg [15:0] operando_1;
    wire [15:0] suma1, suma2, suma3;

    // Mux para seleccionar registros
    Mux8a1 M1(CLK, SP, BP, DI, SI, BX, 16'h0000, 16'h0000, 16'h0000, SEL_Reg1, Reg1);
    Mux8a1 M2(CLK, SP, BP, DI, SI, BX, 16'h0000, 16'h0000, 16'h0000, SEL_Reg2, Reg2);

    // Operando 1
    Mux4a1 M3(CLK, CS, ES, SS, DS, SEL_SEG, operando_1);

    // ALUs para combinaciones posibles
    ALU_16bits alu1(Relativo, Reg1, suma1);
    ALU_16bits alu2(Reg2, Reg1, suma2);
    ALU_16bits alu3(suma2, Relativo, suma3);

    // Operando 2
    reg [15:0] operando_2;
    always @(*) begin
        case (OP)
            3'b000: operando_2 = Relativo;
            3'b001: operando_2 = IP;
            3'b010: operando_2 = Reg1;
            3'b011: operando_2 = suma1;
            3'b100: operando_2 = suma2;
            3'b101: operando_2 = suma3;
            default: operando_2 = 16'h0000;
        endcase
    end

    // ALU final para generar la dirección
    wire [15:0] op_1, op_2;
    assign op_1 = operando_1;
    assign op_2 = operando_2;
    ALU_20bits alu_final({op_1, 4'b0000}, {4'b0000, op_2}, DIR);

endmodule
///////////////////////////////////////////////////////////////////////
//
//  Mux4a1.v
//  
//  This module serves as a Mux (4 inputs, 1 output)
//
///////////////////////////////////////////////////////////////////////

`timescale 1ns/1ns

module Mux4a1 (CLK, A, B, C, D, SEL, OUT);  

    input CLK;
    input [15:0] A, B, C, D;
    input [1:0] SEL;
    output reg [15:0] OUT;


    always @(posedge CLK or SEL) begin
        
        case (SEL)
            2'b00 : OUT = A;
            2'b01 : OUT = B;
            2'b10 : OUT = C;
            2'b11 : OUT = D;
            default: OUT = 16'h0000;
        endcase
    end
endmodule
///////////////////////////////////////////////////////////////////////
//
//  Mux8a1.v
//  
//  This module serves as a Mux (8 inputs, 1 output)
//
///////////////////////////////////////////////////////////////////////
`timescale 1ns/1ns

module Mux8a1 (CLK, A, B, C, D, E, F, G, H, SEL, OUT);

    input CLK;
    input [15:0] A, B, C, D, E, F, G, H;
    input [2:0] SEL;
    output reg [15:0] OUT;

    always @(posedge CLK or SEL) begin
        
        case (SEL)
            3'b000: OUT = A;
            3'b001: OUT = B;
            3'b010: OUT = C;
            3'b011: OUT = D;
            3'b100: OUT = E; 
            3'b101: OUT = F;
            3'b110: OUT = G;
            3'b111: OUT = H;
            default: OUT = 16'h0000;
        endcase
    end
    
endmodule
///////////////////////////////////////////////////////////////////////
//
//  queue.v
//  
//  This module serves as the intructions pile
//
///////////////////////////////////////////////////////////////////////

//`include "queue/Reg8bits.v"

`timescale 1ns/1ns
module queue (CLK, RST, ENA, IN, OUT);
    
    input CLK, RST, ENA;
    input [7:0] IN;
    output reg [31:0] OUT;

    wire [7:0] R1_OUT, R2_OUT, R3_OUT, R4_OUT;

    Reg8bits R1(CLK, RST, IN, R1_OUT, ENA);
    Reg8bits R2(CLK, RST, R1_OUT, R2_OUT, ENA);
    Reg8bits R3(CLK, RST, R2_OUT, R3_OUT, ENA);
    Reg8bits R4(CLK, RST, R3_OUT, R4_OUT, ENA);

    assign OUT = {R4_OUT, R3_OUT, R2_OUT, R1_OUT};

endmodule
///////////////////////////////////////////////////////////////////////
//
//  Reg8bits.v
//  
//  This module serves as a register
//
///////////////////////////////////////////////////////////////////////


`timescale 1ns/1ns
module Reg8bits (CLK, RST, IN, OUT, WR_ENA);

    input CLK, RST, WR_ENA;
    input [7:0] IN; 
    output reg [7:0] OUT;

    always @(posedge CLK or posedge RST) begin
        
        if (RST) 
            OUT = 8'h00;
        else if (WR_ENA)
            OUT = IN;
        else 
            OUT = OUT;
    end
    
endmodule
///////////////////////////////////////////////////////////////////////
//
//  Reg16bits.v
//  
//  This module serves as a register
//
///////////////////////////////////////////////////////////////////////

`timescale 1ns/1ns

module Reg16bits (CLK, RST, IN, OUT, WR_ENA);

    input CLK, RST, WR_ENA;
    input [15:0] IN; 
    output reg [15:0] OUT;

    always @(posedge CLK or posedge RST) begin
        
        if (RST) 
            OUT = 16'h0000;
        else if (WR_ENA)
            OUT = IN;
        else 
            OUT = OUT;
    end
    
endmodule
///////////////////////////////////////////////////////////////////////
//
//  RegistroIP.v
//  
//  This module serves as a IP register
//
///////////////////////////////////////////////////////////////////////

`timescale 1ns/1ns
module RegistroIP (CLK, RST, IN, IP, WR_ENA, IP_SUM);

    input CLK, RST, WR_ENA, IP_SUM;
    input [15:0] IN; 
    output reg [15:0] IP;


    always @(posedge CLK or posedge RST or IP_SUM) begin
        
        if (RST) 
            IP = 16'h0000;
        else if (WR_ENA && IP_SUM)
            IP = IN;
        else if (~WR_ENA && IP_SUM)
            IP = IP + 1;
        else 
            IP = IP;
    end
    
endmodule
///////////////////////////////////////////////////////////////////////
//
//  SEG_Bank.v
//  
//  This module serves as the interface bank
//
///////////////////////////////////////////////////////////////////////

//`include "SEG_Bank/Reg16bits.v"
//`include "SEG_Bank/RegistroIP.v"

`timescale 1ns/1ns

module SEG_Bank(CLK, RST, WR_ENA, SEL_SEG, DATA_REG, CS, SS, ES, DS, IP, IP_WR, IP_SUM);
    
    input CLK, RST, WR_ENA, IP_WR, IP_SUM;
    inout [1:0] SEL_SEG;        
    input [15:0] DATA_REG;
    output reg [15:0] CS, SS, ES, DS, IP;

//-------------- Modificacion de REG de segmento --------------------//
//---------------------- Banco de Interfaz --------------------------//
    always @(posedge CLK or WR_ENA) begin   
    
        if(WR_ENA) begin
            
            case (SEL_SEG)
                3'b000 : CS = DATA_REG;
                3'b001 : ES = DATA_REG;
                3'b010 : SS = DATA_REG;
                3'b011 : DS = DATA_REG;
                default: 16'h0000;
            endcase
        end
    end

    RegistroIP IP_Reg(CLK, RST, DATA_REG, IP, IP_WR, IP_SUM);

endmodule
///////////////////////////////////////////////////////////////////////
//
//  DUT.v
//  
//  This module merges al the modules for DUT (GEN_DIR, buffer, SEG_Bank, queue)
//
///////////////////////////////////////////////////////////////////////


//`include "GEN_DIR/GEN_DIR.v"
//`include "GEN_DIR/ALU_16bits.v"
//`include "GEN_DIR/ALU_20bits.v"
//`include "GEN_DIR/Mux4a1.v"
//`include "GEN_DIR/Mux8a1.v"

//`include "buffer/buffer.v"
//`include "buffer/Mux2a1.v"
//`include "buffer/RegistroBUF.v"

//`include "queue/queue.v"
//`include "queue/Reg8bits.v"

//`include "SEG_Bank/SEG_Bank.v"
//`include "SEG_Bank/RegistroIP.v"
//`include "SEG_Bank/Reg16bits.v"



`timescale 1ns/1ns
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
  	wire IP_WR = 1'b0;
  
  

    //Banco de Interfaz
    SEG_Bank Bank(CLK, RST, WR_ENA, SEL_SEG, DATA_REG, CS, SS, ES, DS, IP, IP_WR, IP_SUM);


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