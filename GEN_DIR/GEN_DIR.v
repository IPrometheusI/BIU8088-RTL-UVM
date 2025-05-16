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
