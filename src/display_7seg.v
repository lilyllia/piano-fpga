// =====================================================================================
// display_7seg.v - mostra um digito de 0 a 9 num display de 7 segmentos da DE1
// =====================================================================================
//
// O QUE FAZ: recebe um numero de 4 bits e acende os segmentos que desenham aquele digito.
// Valores de 10 a 15 apagam o display (o topo usa 15 para deixar um display desligado).
// E logica combinacional pura (always @*): sem relogio nem memoria; o Quartus transforma
// o case numa pequena tabela.
//
// NOMES DOS SEGMENTOS (manual da DE1, figura 4.7):
//                                aaa
//   seg[0] = a  seg[4] = e     f   b
//   seg[1] = b  seg[5] = f      ggg
//   seg[2] = c  seg[6] = g     e   c
//   seg[3] = d                  ddd
//
// Na DE1 cada segmento ACENDE COM 0 (manual da DE1, secao 4.3). Por isso o 8, que acende
// tudo, e 0000000, e o "apagado" e 1111111.
//
// COMO LER A TABELA: os 7 bits estao na ordem g f e d c b a (seg[6] a seg[0]).
//   Ex.: o 1 acende so b e c -> g=1 f=1 e=1 d=1 c=0 b=0 a=1 -> 1111001.
//
// TESTE: tb/tb_display_7seg.v desenha cada digito na tela com '#'.
// =====================================================================================
module display_7seg (
    input  wire [3:0] digito,   // numero a mostrar (0 a 9; 10 a 15 = apagado)
    output reg  [6:0] seg       // um bit por segmento, 0 = aceso
);
    always @* begin
        case (digito)          //  gfedcba      segmentos acesos
            4'd0: seg = 7'b1000000;   // a b c d e f    (todos menos g)
            4'd1: seg = 7'b1111001;   // b c
            4'd2: seg = 7'b0100100;   // a b d e g
            4'd3: seg = 7'b0110000;   // a b c d g
            4'd4: seg = 7'b0011001;   // b c f g
            4'd5: seg = 7'b0010010;   // a c d f g
            4'd6: seg = 7'b0000010;   // a c d e f g    (todos menos b)
            4'd7: seg = 7'b1111000;   // a b c
            4'd8: seg = 7'b0000000;   // todos
            4'd9: seg = 7'b0010000;   // a b c d f g    (todos menos e)
            default: seg = 7'b1111111;  // 10 a 15: tudo apagado
        endcase
    end
endmodule
