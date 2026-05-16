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