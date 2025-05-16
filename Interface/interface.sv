///////////////////////////////////////////////////////////////////////
//
//  interface.v
//  
//  This module act as bridge between DUT and tester
//
///////////////////////////////////////////////////////////////////////
interface BIU_interface;

    /*
        logic     -> funciona como wire o reg pero tiene 4 estados
        byte      -> 8 bits con signo tiene 
        bit       -> un solo bit tiene 2 estados
        int       -> 32 bits de longitud
        short int -> 16 bits
        long int  -> 64 bits
    */

    //Definiciones de señales
    logic CLK, RST;
    
    logic [7:0] BUS_IN, BUS_EX;
    logic WR, RD;
    logic iWR, iRD;

    logic [2:0] OP, SEL_Reg1, SEL_Reg2;
    logic [1:0] SEL_SEG;

    //Registers
    logic [15:0] SP, BP, DI, SI, BX, Relativo;
    logic [15:0] CS, ES, SS, DS, IP;
    logic [31:0] INST;

    logic WR_ENA, Q_ENA, IP_SUM;
    logic [15:0] DATA_REG;

   logic [19:0] DIR;

   typedef enum bit[1:0] { mult_op = 2'b00, 
                            divi_op = 2'b01, 
                            no_op = 2'b10, 
                            rst_op = 2'b11} operacion_t;

    //Declaración inicial de Reloj
    initial begin 
        CLK = 0;
        forever begin
            #10 CLK = ~CLK;
        end
    end
endinterface


















///////////////////////////////////////////////////////////////////////