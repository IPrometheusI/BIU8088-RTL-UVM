///////////////////////////////////////////////////////////////////////
//
//  ALU_20bits.v
//  
//  Este modulo realiza una suma de dos numeros de 20 bits (SEGx10H + DESP)
//
///////////////////////////////////////////////////////////////////////


module ALU_20bits (A, B, S);


    input [19:0] A;     //Corresponde al registro de segmento
    input [19:0] B;     //Corresponde al desplazamiento 
    output wire [19:0] S;

    assign S = A + B;
    
endmodule