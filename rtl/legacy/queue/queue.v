///////////////////////////////////////////////////////////////////////
//
//  queue.v
//  
//  This module serves as the intructions pile
//
///////////////////////////////////////////////////////////////////////

//`include "queue/Reg8bits.v"

module queue (CLK, RST, ENA, IN, OUT);
    
    input CLK, RST, ENA;
    input [7:0] IN;
    output wire [31:0] OUT;

    wire [7:0] R1_OUT, R2_OUT, R3_OUT, R4_OUT;

    Reg8bits R1(CLK, RST, IN, R1_OUT, ENA);
    Reg8bits R2(CLK, RST, R1_OUT, R2_OUT, ENA);
    Reg8bits R3(CLK, RST, R2_OUT, R3_OUT, ENA);
    Reg8bits R4(CLK, RST, R3_OUT, R4_OUT, ENA);

    assign OUT = {R4_OUT, R3_OUT, R2_OUT, R1_OUT};

endmodule
