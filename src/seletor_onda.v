// =====================================================================================
// seletor_onda.v - escolhe a forma de onda pelas teclas 1 a 4 do teclado PS/2
// =====================================================================================
//
// O QUE FAZ: escuta os mesmos codigos que o receptor entrega ao tradutor_teclas e, quando
// uma das teclas 1, 2, 3 ou 4 e APERTADA, guarda a forma de onda correspondente. A escolha
// fica guardada ate outra dessas teclas ser apertada (nao e preciso segurar).
//
//   Tecla:  1      2         3      4
//   Codigo: 16     1E        26     25     (Microsoft, Keyboard Scan Code Specification, set 2)
//   Onda:   seno   quadrada  serra  triangular
//   Saida:  0      1         2      3      (o mesmo codigo de onda que o wave_gen usa)
//
// As teclas do teclado numerico (keypad) tem codigos diferentes (69, 72, 7A, 6B) e nao
// interferem.
//
// POR QUE PRECISA ENTENDER O F0 (soltar): soltar uma tecla manda F0 seguido do codigo dela.
// Sem tratar o F0, o codigo de "soltar" pareceria "apertar". Na maior parte do tempo isso nao
// faria diferenca (reescolheria a mesma onda), mas falha quando duas teclas se sobrepoem:
// segurar 2, apertar 3 e soltar 2 voltaria para a quadrada, e o certo e ficar na serra.
// Por isso, igual ao tradutor_teclas, guardamos uma marca para o F0 e outra para o E0.
//
// OBSERVACAO DE ARQUITETURA: este modulo e o tradutor_teclas interpretam os mesmos codigos
// (F0, E0). Uma versao futura poderia ter um unico "decodificador de eventos" (apertou X /
// soltou X) alimentando os dois. Ficou separado para nao mexer no tradutor ja testado.
// =====================================================================================
module seletor_onda (
    input  wire       clk,        // 50 MHz
    input  wire       reset,      // 1 = volta para o seno
    input  wire [7:0] codigo,     // vem do receptor
    input  wire       pronto,     // vem do receptor: 1 por 1 ciclo quando chega um codigo
    output reg  [1:0] onda        // 0 seno, 1 quadrada, 2 serra, 3 triangular
);
    reg soltou;      // 1 = o proximo codigo e de uma tecla SOLTA (veio depois de F0)
    reg estendida;   // 1 = o proximo codigo e de uma tecla estendida (veio depois de E0)

    always @(posedge clk) begin
        if (reset) begin
            onda      <= 2'd0;
            soltou    <= 1'b0;
            estendida <= 1'b0;
        end else if (pronto) begin
            if (codigo == 8'hF0) begin
                soltou <= 1'b1;                    // so marca: o proximo codigo e de soltar
            end else if (codigo == 8'hE0) begin
                estendida <= 1'b1;                 // so marca: o proximo codigo e de tecla estendida
            end else begin
                if (!soltou && !estendida) begin   // so reage a tecla APERTADA e comum
                    case (codigo)
                        8'h16: onda <= 2'd0;       // tecla 1: seno
                        8'h1E: onda <= 2'd1;       // tecla 2: quadrada
                        8'h26: onda <= 2'd2;       // tecla 3: serra
                        8'h25: onda <= 2'd3;       // tecla 4: triangular
                        default: ;                 // outras teclas: nao mudam a onda
                    endcase
                end
                soltou    <= 1'b0;                 // as marcas valem para UM codigo so
                estendida <= 1'b0;
            end
        end
    end
endmodule
