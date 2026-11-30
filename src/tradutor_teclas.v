// tradutor_teclas.v - transforma os codigos do teclado no vetor de 8 notas (o mesmo formato das chaves SW[7:0]).
//
// Entrada: o receptor entrega um codigo de 8 bits e, por 1 ciclo, pronto = 1.
// Saida:   teclas[7:0], bit i ligado = nota i tocando (bit 0 = Do ... bit 7 = Do agudo).
//
//   Tecla:  A    S    D    F    G    H    J    K
//   Codigo: 1C   1B   23   2B   34   33   3B   42
//   Bit:    0    1    2    3    4    5    6    7
//
// Como o teclado fala:
//   apertar (e segurar): codigo da tecla, repetido enquanto ela esta apertada
//   soltar:              F0, depois o codigo da tecla
//   tecla estendida:     E0, depois o codigo (setas etc.): ignorada aqui
module tradutor_teclas (
    input  wire       clk,
    input  wire       reset,
    input  wire [7:0] codigo,     // vem do receptor
    input  wire       pronto,     // vem do receptor: 1 quando chega um codigo novo
    output reg  [7:0] teclas      // bit ligado = nota tocando
);

    // ---------------------------------------------------------------------------------
    // PARTE 1: A TABELA (logica pura, sem memoria)
    // Para o codigo que esta em "codigo", diz qual bit de "teclas" ele controla.
    // O resultado e uma "mascara": 8 bits com UM so bit ligado, na posicao da nota.
    // Codigo fora da tabela da mascara toda em 0, e uma mascara em 0 nao liga nem desliga nada.
    // ---------------------------------------------------------------------------------
    reg [7:0] mascara;
    always @* begin
        case (codigo)
            8'h1C:   mascara = 8'b0000_0001;   // A -> Do    (bit 0)
            8'h1B:   mascara = 8'b0000_0010;   // S -> Re    (bit 1)
            8'h23:   mascara = 8'b0000_0100;   // D -> Mi    (bit 2)
            8'h2B:   mascara = 8'b0000_1000;   // F -> Fa    (bit 3)
            8'h34:   mascara = 8'b0001_0000;   // G -> Sol   (bit 4)
            8'h33:   mascara = 8'b0010_0000;   // H -> La    (bit 5)
            8'h3B:   mascara = 8'b0100_0000;   // J -> Si    (bit 6)
            8'h42:   mascara = 8'b1000_0000;   // K -> Do agudo (bit 7)
            default: mascara = 8'b0000_0000;   // qualquer outra tecla: ignorada
        endcase
    end

    // ---------------------------------------------------------------------------------
    // PARTE 2: A MEMORIA (duas marcas de 1 bit)
    // O codigo 1C sozinho nao diz se a tecla foi apertada ou solta: depende do que veio antes.
    //   soltou    = 1 depois que chegou F0 (o proximo codigo e de uma tecla SOLTA)
    //   estendida = 1 depois que chegou E0 (o proximo codigo e de uma tecla estendida)
    // Elas ficam na PARTE 3, junto com o resto do circuito que muda a cada batida do relogio.
    // ---------------------------------------------------------------------------------
    reg soltou;
    reg estendida;

    // ---------------------------------------------------------------------------------
    // PARTE 3: LIGAR OU DESLIGAR O BIT
    // So age quando pronto = 1 (chegou um codigo novo).
    //   F0 ou E0:        so acende a marca correspondente; nada mais muda.
    //   outro codigo:    se NAO veio depois de E0, liga o bit (apertou) ou desliga (veio depois de F0);
    //                    depois apaga as duas marcas, porque elas valem so para UM codigo.
    // Ligar = OU com a mascara ("teclas | mascara" acende so aquele bit).
    // Desligar = E com a mascara invertida ("teclas & ~mascara" apaga so aquele bit).
    // Nos dois casos, as outras notas ficam como estavam.
    // ---------------------------------------------------------------------------------
    always @(posedge clk) begin
        if (reset) begin
            teclas    <= 8'b0;
            soltou    <= 1'b0;
            estendida <= 1'b0;
        end else if (pronto) begin
            if (codigo == 8'hF0) begin
                soltou <= 1'b1;
            end else if (codigo == 8'hE0) begin
                estendida <= 1'b1;
            end else begin
                if (!estendida) begin
                    if (soltou) teclas <= teclas & ~mascara;
                    else        teclas <= teclas |  mascara;
                end
                soltou    <= 1'b0;
                estendida <= 1'b0;
            end
        end
    end

endmodule
