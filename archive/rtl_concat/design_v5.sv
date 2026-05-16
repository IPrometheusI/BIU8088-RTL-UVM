///////////////////////////////////////////////////////////////////////
//  buffer.v  - Módulo de buffer IN/OUT de 8 bits
///////////////////////////////////////////////////////////////////////
`timescale 1ns/1ns
module buffer (CLK, RST, BUS_IN, BUS_EX, WR, RD, iWR, iRD);
    input CLK, RST, WR, RD, iWR, iRD;
    inout wire [7:0] BUS_IN, BUS_EX;

    wire [7:0] MUX_OUT;
    Mux2a1 MUX(BUS_IN, BUS_EX, WR, MUX_OUT);

    wire [7:0] Reg_OUT;
    Reg8bits Reg(CLK, RST, MUX_OUT, Reg_OUT, (WR | iRD));

    RegistroBUF B1(Reg_OUT, RD,  BUS_IN);
    RegistroBUF B2(Reg_OUT, iWR, BUS_EX);
endmodule

///////////////////////////////////////////////////////////////////////
//  Mux2a1.v  - Mux de 2 a 1 de 8 bits
///////////////////////////////////////////////////////////////////////
`timescale 1ns/1ns
module Mux2a1 (A, B, SEL, OUT);
    input [7:0] A, B;
    input SEL;
    output reg [7:0] OUT;
    always @(*) begin
        case (SEL)
            1'b0: OUT = A; 
            1'b1: OUT = B;
            default: OUT = 8'h00;
        endcase
    end
endmodule

///////////////////////////////////////////////////////////////////////
//  RegistroBUF.v  - Buffer tri-estado de 8 bits
///////////////////////////////////////////////////////////////////////
`timescale 1ns/1ns
module RegistroBUF (IN, ENA, OUT);
    input [7:0] IN;
    input ENA;
    output wire [7:0] OUT;
    assign OUT = ENA ? IN : 8'hZZ;
endmodule

///////////////////////////////////////////////////////////////////////
//  ALU_16bits.v  - Suma de dos números de 16 bits (SEG + DESP)
///////////////////////////////////////////////////////////////////////
`timescale 1ns/1ns
module ALU_16bits (A, B, S);
    input [15:0] A;   // operando A de 16 bits
    input [15:0] B;   // operando B de 16 bits
    output wire [15:0] S;
    assign S = A + B;
endmodule

///////////////////////////////////////////////////////////////////////
//  ALU_20bits.v  - Suma de dos números de 20 bits (SEGx10H + DESP)
///////////////////////////////////////////////////////////////////////
`timescale 1ns/1ns
module ALU_20bits (A, B, S);
    input [19:0] A;   // parte de segmento << 4
    input [19:0] B;   // parte de desplazamiento
    output wire [19:0] S;
    assign S = A + B;
endmodule

///////////////////////////////////////////////////////////////////////
//  Mux4a1.v  - Mux de 4 a 1 de 16 bits (selección de segmento)
///////////////////////////////////////////////////////////////////////
`timescale 1ns/1ns
module Mux4a1 (CLK, A0, A1, A2, A3, SEL, OUT);
    input CLK;
    input [15:0] A0, A1, A2, A3;
    input [1:0] SEL;
    output reg [15:0] OUT;
    always @(*) begin
        case (SEL)
            2'b00: OUT = A0;
            2'b01: OUT = A1;
            2'b10: OUT = A2;
            2'b11: OUT = A3;
            default: OUT = 16'h0000;
        endcase
    end
endmodule





///////////////////////////////////////////////////////////////////////
//  Mux8a1.v  - Mux de 8 a 1 de 16 bits (selección de registros índice)
////////////////////////////////////////////////////////////////////
`timescale 1ns/1ns
module Mux8a1 (CLK, A0, A1, A2, A3, A4, A5, A6, A7, SEL, OUT);
    input CLK;
    input [15:0] A0, A1, A2, A3, A4, A5, A6, A7;
    input [2:0] SEL;
    output reg [15:0] OUT;
    always @(*) begin
        case (SEL)
            3'd0: OUT = A0;
            3'd1: OUT = A1;
            3'd2: OUT = A2;
            3'd3: OUT = A3;
            3'd4: OUT = A4;
            3'd5: OUT = A5;
            3'd6: OUT = A6;
            3'd7: OUT = A7;
        endcase
    end
endmodule

///////////////////////////////////////////////////////////////////////
//  GEN_DIR.v  - Generador de Dirección de 20 bits 
///////////////////////////////////////////////////////////////////////
`timescale 1ns/1ns
module GEN_DIR (
    CLK, OP, SEL_SEG, SEL_Reg1, SEL_Reg2,
    CS, ES, SS, DS, IP, Relativo,
    SP, BP, DI, SI, BX,
    DIR
);
    input CLK;
    input [2:0] OP, SEL_Reg1, SEL_Reg2;
    input [1:0] SEL_SEG;
    input [15:0] CS, ES, SS, DS, IP, Relativo;
    input [15:0] SP, BP, DI, SI, BX;
    output [19:0] DIR;

    // Señales internas
    wire [15:0] Reg1, Reg2;
    reg  [15:0] operando_1;
    wire [15:0] suma1, suma2, suma3;

    // Mux para seleccionar registros (Reg1 y Reg2)
    Mux8a1 M1(CLK, SP, BP, DI, SI, BX, 16'h0000, 16'h0000, 16'h0000, SEL_Reg1, Reg1);
    Mux8a1 M2(CLK, SP, BP, DI, SI, BX, 16'h0000, 16'h0000, 16'h0000, SEL_Reg2, Reg2);

    // Selección del registro de segmento (Operando 1)
    Mux4a1 M3(CLK, CS, ES, SS, DS, SEL_SEG, operando_1);

    // ALUs para combinaciones posibles de desplazamiento (16 bits)
    ALU_16bits alu1(Relativo, Reg1, suma1);
    ALU_16bits alu2(Reg2, Reg1, suma2);
    ALU_16bits alu3(suma2, Relativo, suma3);

    // Selección del operando 2 según OP
  reg [15:0] operando_2; 
    always @(*) begin
        case (OP)
            3'b000: operando_2 = Relativo;
            3'b001: operando_2 = IP;
            3'b010: operando_2 = Reg1;
            3'b011: operando_2 = suma1;
            3'b100: operando_2 = suma2;
            3'b101: operando_2 = suma3;
            default: operando_2 = 16'h0000;
        endcase
    end
 
    // ALU final para generar la dirección de 20 bits
    wire [15:0] op_1, op_2;
    assign op_1 = operando_1;
    assign op_2 = operando_2;
    ALU_20bits alu_final({op_1, 4'b0000}, {4'b0000, op_2}, DIR);
endmodule

///////////////////////////////////////////////////////////////////////
//  queue.v  - Cola de instrucciones de 32 bits (4 bytes)
///////////////////////////////////////////////////////////////////////
`timescale 1ns/1ns
module queue (CLK, RST, ENA, IN, OUT);
    input CLK, RST, ENA;
    input [7:0] IN;
    output reg [31:0] OUT;

    wire [7:0] R1_OUT, R2_OUT, R3_OUT, R4_OUT;
    Reg8bits R1(CLK, RST, IN,    R1_OUT, ENA);
    Reg8bits R2(CLK, RST, R1_OUT, R2_OUT, ENA);
    Reg8bits R3(CLK, RST, R2_OUT, R3_OUT, ENA);
    Reg8bits R4(CLK, RST, R3_OUT, R4_OUT, ENA);

    assign OUT = {R4_OUT, R3_OUT, R2_OUT, R1_OUT};
endmodule

///////////////////////////////////////////////////////////////////////
//  Reg8bits.v  - Registro de 8 bits con enable
///////////////////////////////////////////////////////////////////////
`timescale 1ns/1ns
module Reg8bits (CLK, RST, IN, OUT, WR_ENA);
    input CLK, RST, WR_ENA;
    input [7:0] IN;
    output reg [7:0] OUT;
    always @(posedge CLK or posedge RST) begin
        if (RST)
            OUT <= 8'h00;
        else if (WR_ENA)
            OUT <= IN;
        // else: mantiene su valor
    end
endmodule

///////////////////////////////////////////////////////////////////////
//  Reg16bits.v  - Registro de 16 bits con enable
///////////////////////////////////////////////////////////////////////
`timescale 1ns/1ns
module Reg16bits (CLK, RST, IN, OUT, WR_ENA);
    input CLK, RST, WR_ENA;
    input [15:0] IN;
    output reg [15:0] OUT;
    always @(posedge CLK or posedge RST) begin
        if (RST)
            OUT <= 16'h0000;
        else if (WR_ENA)
            OUT <= IN;
    end
endmodule

///////////////////////////////////////////////////////////////////////
//  RegistroIP.v  - Registro especial para IP (con incremento)
///////////////////////////////////////////////////////////////////////
`timescale 1ns/1ns
module RegistroIP (CLK, RST, IN, IP, WR_ENA, IP_WR);
  input  CLK, RST, WR_ENA, IP_WR;
  input  [15:0] IN;
  output reg [15:0] IP;

  always @(posedge CLK or posedge RST) begin
    if (RST)             IP <= 16'h0000;
    else if (WR_ENA && IP_WR)  IP <= IN;   // carga cuando IP_WR=1
    else                      IP <= IP + 1; // si no, incrementa
  end
endmodule



///////////////////////////////////////////////////////////////////////
//  SEG_Bank.v  - Banco de registros de segmento (CS, ES, SS, DS, IP)
///////////////////////////////////////////////////////////////////////
`timescale 1ns/1ns    
module SEG_Bank (
    CLK, RST, WR_ENA, SEL_SEG, DATA_REG,
    CS, SS, ES, DS, IP, IP_WR
);
  input CLK, RST, WR_ENA, IP_WR;
  input [1:0]  SEL_SEG;
  input [15:0] DATA_REG;
  output reg [15:0] CS, SS, ES, DS, IP;

  // escritura de CS-ES-SS-DS
  always @(posedge CLK or posedge RST) begin
    if (RST) begin
      CS <= 0; ES <= 0; SS <= 0; DS <= 0;
    end
    else if (WR_ENA) begin
      case (SEL_SEG)
        2'b00: CS <= DATA_REG;
        2'b01: ES <= DATA_REG;
        2'b10: SS <= DATA_REG;
        2'b11: DS <= DATA_REG;
      endcase
    end
  end

  // registro de IP
  RegistroIP IP_Reg(
      .CLK    (CLK),
      .RST    (RST),
      .IN     (DATA_REG),
      .IP     (IP),
      .WR_ENA (WR_ENA),
      .IP_WR  (IP_WR)
  );
endmodule


///////////////////////////////////////////////////////////////////////
//  DUT.v  - Top-level del DUT que integra GEN_DIR, buffer, SEG_Bank, queue
///////////////////////////////////////////////////////////////////////
`timescale 1ns/1ns
module DUT (
    CLK, RST,
    // Buffer (buses y control)
    BUS_IN, BUS_EX, WR, RD, iWR, iRD,
    // Generador de direcciones
    OP, SEL_SEG, SEL_Reg1, SEL_Reg2, Relativo, SP, BP, DI, SI, BX, DIR,
    // Cola de instrucciones
    INST, Q_ENA,
    // Banco de segmentos
    WR_ENA, DATA_REG, IP_SUM, IP_WR
);
    input CLK, RST;
    inout [7:0] BUS_IN, BUS_EX;
    input WR, RD;
    input iWR, iRD;
    input [2:0] OP, SEL_Reg1, SEL_Reg2;
    input [1:0] SEL_SEG;
    input [15:0] SP, BP, DI, SI, BX, Relativo;
    output [31:0] INST;
    input WR_ENA, Q_ENA;
    input [15:0] DATA_REG;
    output [19:0] DIR;
    input IP_WR;  // no se usa escritura directa de IP en este diseño
  	input [15:0] IP_SUM;

    // Registros de segmento internos (se actualizan vía SEG_Bank)
    reg [15:0] CS, ES, SS, DS, IP;

    // Instanciar banco de registros de segmento
    SEG_Bank Bank(
        .CLK     (CLK),
        .RST     (RST),
        .WR_ENA  (WR_ENA),
        .SEL_SEG (SEL_SEG),
        .DATA_REG(DATA_REG),
        .CS (CS), .SS (SS), .ES (ES), .DS (DS), .IP (IP),
        .IP_WR (IP_WR)      // IP_SUM ya no se conecta
    );

    // Generador de dirección efectiva (usa los registros de segmento)
    GEN_DIR Generator (
      .CLK      (CLK),
      .OP       (OP),       // antes estaba mal como “OT”
      .SEL_SEG  (SEL_SEG),
      .SEL_Reg1 (SEL_Reg1),
      .SEL_Reg2 (SEL_Reg2),
      .CS       (CS),
      .ES       (ES),
      .SS       (SS),
      .DS       (DS),
      .IP       (IP),
      .Relativo (Relativo),
      .SP       (SP),
      .BP       (BP),
      .DI       (DI),
      .SI       (SI),
      .BX       (BX),
      .DIR      (DIR)
    );

    // Buffer de datos (conexión bus interno <-> bus externo)
    buffer BUF(
        CLK, RST, BUS_IN, BUS_EX,
        WR, RD, iWR, iRD
    );

    // Cola de instrucciones (4 bytes) que captura desde BUS_EX cuando Q_ENA está activa
    queue INST_QUEUE(
        CLK, RST, Q_ENA, BUS_EX, INST
    );
endmodule




  