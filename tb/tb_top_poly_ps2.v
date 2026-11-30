`timescale 1ns/1ps
// teste rapido do TOPO: teclado falso -> receptor -> tradutor -> notes (e LEDs de diagnostico)
module tb_top_smoke;
    reg CLOCK_50 = 0; reg [3:0] KEY = 4'b1111; reg [9:0] SW = 0;
    reg PS2_CLK = 1, PS2_DAT = 1;
    wire [9:0] LEDR; wire [7:0] LEDG; wire I2C_SCLK, AUD_XCK, AUD_DACDAT; wire I2C_SDAT;
    de1_poly_top dut (.CLOCK_50(CLOCK_50), .KEY(KEY), .SW(SW), .LEDR(LEDR), .LEDG(LEDG),
        .I2C_SCLK(I2C_SCLK), .I2C_SDAT(I2C_SDAT), .AUD_XCK(AUD_XCK), .AUD_BCLK(1'b0), .AUD_DACLRCK(1'b0),
        .AUD_DACDAT(AUD_DACDAT), .AUD_ADCLRCK(1'b0), .AUD_ADCDAT(1'b0), .PS2_CLK(PS2_CLK), .PS2_DAT(PS2_DAT));
    always #10 CLOCK_50 = ~CLOCK_50;

    task envia(input [7:0] c);
        integer i; reg [10:0] q;
        begin
            q = {1'b1, ~^c, c, 1'b0};
            for (i = 0; i < 11; i = i + 1) begin
                PS2_DAT = q[i]; #20000 PS2_CLK = 0; #40000 PS2_CLK = 1; #20000;
            end
            #100000;
        end
    endtask

    integer falhas = 0;
    task confere(input [9:0] obtido, input [9:0] esperado, input [8*36-1:0] passo);
        begin
            if (obtido !== esperado) begin $display("FALHOU  %0s: %b (esperado %b)", passo, obtido, esperado); falhas = falhas + 1; end
            else $display("ok      %0s: %b", passo, obtido);
        end
    endtask

    initial begin
        KEY[0] = 0; #1000 KEY[0] = 1; #1000;      // reset
        force dut.done = 1'b1;                    // finge que o codec ja foi configurado
        SW[9] = 1;                                // chave mestre
        envia(8'h1C);                             confere(dut.notes, 10'b0000000001, "A toca Do (notes)");
        SW[2] = 1; #200;                          confere(dut.notes, 10'b0000000101, "A + chave SW2 (OU)");
        envia(8'hF0); envia(8'h1C);               confere(dut.notes, 10'b0000000100, "solta A: so a chave fica");
        SW[8] = 1; #200;                          confere(LEDR[7:0], 10'h1C,         "SW8: LEDs mostram ultimo codigo");
        SW[8] = 0; #200;                          confere(LEDR,      10'b1000000100, "SW8 desligada: LEDs = chaves");
        SW[9] = 0; envia(8'h23); #200;            confere(dut.notes, 10'b0000000000, "SW9 desligada: silencio");
        $display("falhas: %0d", falhas);
        $finish;
    end
endmodule
