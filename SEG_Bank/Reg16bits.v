///////////////////////////////////////////////////////////////////////
//
//  Reg16bits.v
//  
//  This module serves as a register
//
///////////////////////////////////////////////////////////////////////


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