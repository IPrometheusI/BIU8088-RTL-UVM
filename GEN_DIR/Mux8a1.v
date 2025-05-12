///////////////////////////////////////////////////////////////////////
//
//  Mux8a1.v
//  
//  This module serves as a Mux (8 inputs, 1 output)
//
///////////////////////////////////////////////////////////////////////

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