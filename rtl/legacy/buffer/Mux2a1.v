///////////////////////////////////////////////////////////////////////
//
//  Mux2a1.v
//  
//  This module serves as a MUX(2-1)
//
///////////////////////////////////////////////////////////////////////


module Mux2a1 (A, B, SEL, OUT);

    input [7:0] A, B;
    input SEL;
    output reg [7:0] OUT;

    always @(A or B or SEL) begin
        
        case (SEL)
            1'b0: OUT = A; 
            1'b1: OUT = B;
            default: OUT = 8'h00;
        endcase
    end
    
endmodule
