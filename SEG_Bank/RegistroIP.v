///////////////////////////////////////////////////////////////////////
//
//  RegistroIP.v
//  
//  This module serves as a IP register
//
///////////////////////////////////////////////////////////////////////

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