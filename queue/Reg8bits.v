///////////////////////////////////////////////////////////////////////
//
//  Reg8bits.v
//  
//  This module serves as a register
//
///////////////////////////////////////////////////////////////////////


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