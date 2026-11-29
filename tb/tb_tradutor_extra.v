`timescale 1ns/1ps
// tb_tradutor_extra.v - casos de borda alem do teste oficial (so para simulacao).
module tb_tradutor_extra;
    reg clk = 0, reset = 1;
    reg [7:0] codigo = 0;
    reg pronto = 0;
    wire [7:0] teclas;
    tradutor_teclas dut (.clk(clk), .reset(reset), .codigo(codigo), .pronto(pronto), .teclas(teclas));
    always #10 clk = ~clk;

    task chega(input [7:0] c);
        begin
            @(negedge clk) codigo = c; pronto = 1;
            @(negedge clk) pronto = 0;
            repeat (3) @(negedge clk);
        end
    endtask

    integer falhas = 0;
    task confere(input [7:0] esperado, input [8*40-1:0] passo);
        begin
            if (teclas !== esperado) begin $display("FALHOU  %0s: %b (esperado %b)", passo, teclas, esperado); falhas = falhas + 1; end
            else $display("ok      %0s: %b", passo, teclas);
        end
    endtask

    initial begin
        #100 reset = 0;
        chega(8'h1C);                          confere(8'b00000001, "aperta A");
        // soltar tecla estendida: E0 F0 <codigo>. Nao pode mexer em nada (nem em um 1C "disfarcado")
        chega(8'hE0); chega(8'hF0); chega(8'h1C); confere(8'b00000001, "solta seta com codigo 1C: A segue");
        // marca do F0 deve valer so para UM codigo
        chega(8'hF0); chega(8'h1D);            confere(8'b00000001, "solta W (fora da tabela)");
        chega(8'h23);                          confere(8'b00000101, "aperta D: F0 nao 'vazou'");
        // pronto = 0: codigo mudando sem aviso nao pode ser lido
        @(negedge clk) codigo = 8'h42; repeat (4) @(negedge clk);
                                               confere(8'b00000101, "codigo sem pronto e ignorado");
        // E0 nao pode vazar para a tecla seguinte
        chega(8'hE0); chega(8'h75); chega(8'h42); confere(8'b10000101, "K logo depois de seta");
        // soltar tecla que nao estava apertada
        chega(8'hF0); chega(8'h2B);            confere(8'b10000101, "solta F que nao estava apertada");
        // reset no meio de F0: marca tem que zerar
        chega(8'hF0);
        @(negedge clk) reset = 1; @(negedge clk) reset = 0;
                                               confere(8'b00000000, "reset zera as notas");
        chega(8'h1C);                          confere(8'b00000001, "apos reset, A aperta (marca F0 zerada)");
        $display("falhas: %0d", falhas);
        $finish;
    end
endmodule
