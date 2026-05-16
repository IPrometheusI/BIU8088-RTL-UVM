///////////////////////////////////////////////////////////////////////
//
//  ALU_16bits.v
//  
//  Este modulo realiza una suma de dos numeros de 16 bits (SEG + DESP)
//
///////////////////////////////////////////////////////////////////////


module ALU_16bits (A, B, S);


    input [15:0] A;     //Corresponde al registro de segmento
    input [15:0] B;     //Corresponde al desplazamiento 
    output wire [15:0] S;

    assign S = A + B;
    
endmodule