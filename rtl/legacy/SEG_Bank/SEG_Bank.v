///////////////////////////////////////////////////////////////////////
//
//  SEG_Bank.v
//  
//  This module serves as the interface bank
//
///////////////////////////////////////////////////////////////////////

//`include "SEG_Bank/Reg16bits.v"
//`include "SEG_Bank/RegistroIP.v"

module SEG_Bank(CLK, RST, WR_ENA, SEL_SEG, DATA_REG, CS, SS, ES, DS, IP, IP_WR, IP_SUM);
    
    input CLK, RST, WR_ENA, IP_WR, IP_SUM;
    input [1:0] SEL_SEG;        
    input [15:0] DATA_REG;
    output reg [15:0] CS, SS, ES, DS, IP;

//-------------- Modificacion de REG de segmento --------------------//
//---------------------- Banco de Interfaz --------------------------//
    always @(posedge CLK or posedge RST) begin
        if (RST) begin
            CS <= 16'h0000;
            ES <= 16'h0000;
            SS <= 16'h0000;
            DS <= 16'h0000;
        end else if(WR_ENA) begin
            case (SEL_SEG)
                2'b00 : CS <= DATA_REG;
                2'b01 : ES <= DATA_REG;
                2'b10 : SS <= DATA_REG;
                2'b11 : DS <= DATA_REG;
            endcase
        end
    end

    RegistroIP IP_Reg(CLK, RST, DATA_REG, IP, IP_WR, IP_SUM);

endmodule
