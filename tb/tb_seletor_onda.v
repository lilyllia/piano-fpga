`timescale 1ns/1ps
// =====================================================================================
// tb_seletor_onda.v - TESTE do seletor_onda (so simulacao)
// =====================================================================================
// Faz o papel do receptor: entrega codigos com pronto = 1 por um ciclo e confere a onda
// escolhida depois de cada caso. No fim, mostra quantas falhas houve.
//
// Rodar, na raiz do projeto:
//   iverilog -o sim/onda.vvp tb/tb_seletor_onda.v src/seletor_onda.v
//   vvp sim/onda.vvp
// Esperado: todas as linhas "ok" e "falhas: 0".
// =====================================================================================
module tb_seletor_onda;
    reg clk = 0, reset = 1;
    reg [7:0] codigo = 0;
    reg pronto = 0;
    wire [1:0] onda;
    seletor_onda dut (.clk(clk), .reset(reset), .codigo(codigo), .pronto(pronto), .onda(onda));
    always #10 clk = ~clk;             // 50 MHz

    // imita o receptor: poe o codigo e avisa "pronto" por 1 ciclo
    task chega(input [7:0] c);
        begin
            @(negedge clk) codigo = c; pronto = 1;
            @(negedge clk) pronto = 0;
            repeat (3) @(negedge clk);
        end
    endtask

    integer falhas = 0;
    task confere(input [1:0] esperado, input [8*44-1:0] passo);
        begin
            if (onda !== esperado) begin $display("FALHOU  %0s: onda=%0d (esperado %0d)", passo, onda, esperado); falhas = falhas + 1; end
            else $display("ok      %0s: onda=%0d", passo, onda);
        end
    endtask

    initial begin
        #100 reset = 0; #100;
                                               confere(2'd0, "depois do reset: seno");
        chega(8'h1E);                          confere(2'd1, "aperta 2: quadrada");
        chega(8'hF0); chega(8'h1E);            confere(2'd1, "solta 2: continua quadrada");
        chega(8'h26);                          confere(2'd2, "aperta 3: serra");
        chega(8'h25);                          confere(2'd3, "aperta 4: triangular");
        chega(8'h16);                          confere(2'd0, "aperta 1: seno");
        // teclas sobrepostas: segura 2, aperta 3, solta 2 -> deve ficar na serra
        chega(8'h1E); chega(8'h26); chega(8'hF0); chega(8'h1E);
                                               confere(2'd2, "segura 2, aperta 3, solta 2");
        chega(8'h1C);                          confere(2'd2, "tecla de nota (A) nao muda a onda");
        chega(8'h69);                          confere(2'd2, "keypad 1 nao muda a onda");
        chega(8'hE0); chega(8'h25);            confere(2'd2, "codigo 25 depois de E0 e ignorado");
        chega(8'h16);                          confere(2'd0, "E0 nao vaza para a tecla seguinte");
        @(negedge clk) codigo = 8'h25; repeat (4) @(negedge clk);
                                               confere(2'd0, "codigo sem pronto e ignorado");
        chega(8'h26); @(negedge clk) reset = 1; @(negedge clk) reset = 0;
                                               confere(2'd0, "reset volta para o seno");
        $display("falhas: %0d", falhas);
        $finish;
    end
endmodule
