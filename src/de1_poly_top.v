// =====================================================================================
// de1_poly_top.v - TOPO do sintetizador polifonico (o modulo que representa a placa DE1)
// =====================================================================================
//
// O QUE E UM "TOPO": e o modulo de mais alto nivel. Cada porta dele e um pino fisico da
// placa (os nomes CLOCK_50, KEY, SW... sao ligados aos pinos reais no arquivo
// quartus/de1_poly.qsf). Ele nao gera som sozinho: so instancia os blocos e liga os fios.
//
// CAMINHO DO SOM (de onde vem a nota ate sair no fone):
//
//   SW[7:0] ----------+
//                      OU --> notes --> synth_poly_core --> AUD_DACDAT --> codec WM8731 --> LINE OUT / fone
//   teclado PS/2 --> receptor_ps2 --> tradutor_teclas --+   (poly_gen gera a amostra, i2s_tx manda bit a bit)
//
//   Antes de tocar, o i2c_config configura o codec (volume, formato do audio etc.).
//
// CONTROLES NA PLACA:
//   SW[0..7] = teclas C4 D4 E4 F4 G4 A4 B4 C5 (varias podem ficar ligadas ao mesmo tempo)
//   Teclado PS/2: A S D F G H J K tocam as mesmas 8 notas (as chaves continuam funcionando junto)
//   SW[8]    = diagnostico: ligada, os LEDs vermelhos mostram o ULTIMO CODIGO recebido do teclado
//   SW[9]    = chave mestre: desligada, nada toca
//   Teclado 1 2 3 4 = forma de onda (seno, quadrada, serra, triangular); fica escolhida ate trocar
//   KEY[2:1] = forma de onda, lida enquanto os botoes estao APERTADOS (passa na frente do teclado):
//              so KEY1 = quadrada, so KEY2 = dente de serra, os dois = triangular; nenhum = vale o teclado
//   KEY[0]   = reset (apertar reinicia tudo, inclusive a configuracao do codec)
//
// LEDS:
//   LEDR[9:0] = espelho das chaves SW (aceso = chave ligada); com SW[8] ligada, LEDR[7:0] = ultimo codigo do teclado
//   LEDG[0]   = codec configurado (o I2C terminou)
//   LEDG[1]   = erro de ACK no I2C (o codec nao respondeu a algum byte)
//
// DISPLAYS DE 7 SEGMENTOS:
//   HEX0 = forma de onda em uso (1 seno, 2 quadrada, 3 serra, 4 triangular)
//   HEX1 = quantas notas estao tocando agora (0 a 8)
//   HEX2 e HEX3 = apagados
//
// Os botoes KEY da DE1 valem 0 quando apertados (ativos em 0); por isso aparecem com ~.
// =====================================================================================
module de1_poly_top (
    input  wire        CLOCK_50,     // relogio de 50 MHz da placa: tudo aqui anda no ritmo dele
    input  wire [3:0]  KEY,          // 4 botoes (0 = apertado)
    input  wire [9:0]  SW,           // 10 chaves (1 = ligada, para cima)
    output wire [9:0]  LEDR,         // 10 LEDs vermelhos
    output wire [7:0]  LEDG,         // 8 LEDs verdes
    output wire        I2C_SCLK,     // I2C: relogio da configuracao do codec (nos geramos)
    inout  wire        I2C_SDAT,     // I2C: dado da configuracao (inout: o codec tambem escreve nele, no ACK)
    output wire        AUD_XCK,      // relogio mestre que mandamos para o codec (12,5 MHz)
    input  wire        AUD_BCLK,     // relogio de bit gerado PELO CODEC (ele e o mestre do audio)
    input  wire        AUD_DACLRCK,  // relogio de canal gerado pelo codec (left-justified, LRP=0: 1 = esquerdo, 0 = direito)
    output wire        AUD_DACDAT,   // bits do audio que mandamos para o conversor (DAC)
    input  wire        AUD_ADCLRCK,  // entrada de microfone: nao usada, so declarada para o pinout ficar completo
    input  wire        AUD_ADCDAT,   // idem
    input  wire        PS2_CLK,      // teclado PS/2: relogio (gerado pelo teclado; a placa so escuta)
    input  wire        PS2_DAT,      // teclado PS/2: dados
    output wire [6:0]  HEX0,         // display 0 (o da direita): forma de onda
    output wire [6:0]  HEX1,         // display 1: quantas notas tocando
    output wire [6:0]  HEX2,         // display 2: apagado
    output wire [6:0]  HEX3          // display 3 (o da esquerda): apagado
);
    // ---------------------------------------------------------------------------------
    // RESET: KEY[0] passa por 2 flip-flops antes de ser usado (sincronizador).
    // O botao muda a qualquer instante, sem respeitar o relogio. Se um flip-flop le o sinal
    // bem na hora em que ele muda, a saida pode ficar indecisa por um tempo (metaestabilidade).
    // O segundo flip-flop da tempo para isso se resolver. ~KEY[0]: apertado vira 1.
    // ---------------------------------------------------------------------------------
    reg [1:0] rs;
    always @(posedge CLOCK_50) rs <= {rs[0], ~KEY[0]};   // empurra o valor novo: rs[0] -> rs[1]
    wire reset = rs[1];                                   // reset ativo em 1, ja sincronizado

    // ---------------------------------------------------------------------------------
    // RELOGIO DO CODEC: 50 MHz / 4 = 12,5 MHz.
    // xdiv conta 0,1,2,3,0,1...; o bit 1 dele fica 2 ciclos em 0 e 2 ciclos em 1,
    // ou seja, uma onda quadrada com 1/4 da frequencia.
    // O codec divide esse relogio por 256 para achar a taxa de amostragem:
    // fs = 12,5 MHz / 256 = 48828,125 amostras por segundo.
    // ---------------------------------------------------------------------------------
    reg [1:0] xdiv = 2'd0;
    always @(posedge CLOCK_50) xdiv <= xdiv + 2'd1;
    assign AUD_XCK = xdiv[1];

    // ---------------------------------------------------------------------------------
    // CONFIGURACAO DO CODEC: logo apos o reset, escreve 9 registradores do WM8731 por I2C.
    // done = 1 quando terminou; ack_err = 1 se o codec deixou de responder a algum byte.
    // ---------------------------------------------------------------------------------
    wire done, ack_err;
    i2c_config u_cfg (.clk(CLOCK_50), .reset(reset), .i2c_sclk(I2C_SCLK), .i2c_sdat(I2C_SDAT),
                      .done(done), .ack_err(ack_err));

    // ---------------------------------------------------------------------------------
    // QUAIS NOTAS TOCAM (o "contrato" do projeto): um vetor de 8 bits, bit i = nota i ligada.
    // So toca se a chave mestre SW9 estiver ligada E o codec ja estiver configurado (done);
    // senao, todas as notas ficam desligadas (8'b0).
    // Qualquer nova fonte de notas (ex.: teclado PS/2) so precisa entrar nesta linha.
    // ---------------------------------------------------------------------------------
    // Fontes de notas: as chaves e o teclado PS/2. O OU faz a nota tocar se a chave dela estiver ligada
    // OU se a tecla dela estiver apertada; assim a demonstracao pelas chaves continua funcionando.
    wire [7:0] teclas_ps2;
    wire [7:0] notes = (SW[9] & done) ? (SW[7:0] | teclas_ps2) : 8'b0;

    // ---------------------------------------------------------------------------------
    // TECLADO PS/2: o receptor monta os codigos que o teclado manda (1C, F0...) e o tradutor
    // transforma em um vetor de 8 notas (teclas_ps2), no mesmo formato das chaves.
    // ---------------------------------------------------------------------------------
    wire [7:0] codigo_ps2;
    wire       pronto_ps2;
    receptor_ps2 u_rx (.clk(CLOCK_50), .reset(reset), .ps2_clk(PS2_CLK), .ps2_dat(PS2_DAT),
                       .codigo(codigo_ps2), .pronto(pronto_ps2));
    tradutor_teclas u_tec (.clk(CLOCK_50), .reset(reset), .codigo(codigo_ps2), .pronto(pronto_ps2),
                           .teclas(teclas_ps2));

    // Diagnostico: o codigo do receptor so vale por 1 ciclo (pronto = 1). Este registrador guarda o
    // ULTIMO codigo recebido para os LEDs poderem mostra-lo (SW8 ligada).
    reg [7:0] ultimo_codigo;
    always @(posedge CLOCK_50) begin
        if (reset)           ultimo_codigo <= 8'h00;
        else if (pronto_ps2) ultimo_codigo <= codigo_ps2;
    end

    // ---------------------------------------------------------------------------------
    // FORMA DE ONDA (0 seno, 1 quadrada, 2 serra, 3 triangular), de duas fontes:
    //   - teclado: o seletor_onda guarda a ultima escolhida pelas teclas 1 a 4;
    //   - botoes: {KEY2 apertado, KEY1 apertado} (~ porque o botao apertado vale 0).
    // Se algum botao estiver apertado, ele manda; senao, vale o teclado. Assim os botoes
    // continuam funcionando como antes.
    // ---------------------------------------------------------------------------------
    wire [1:0] onda_teclado;
    seletor_onda u_onda (.clk(CLOCK_50), .reset(reset), .codigo(codigo_ps2), .pronto(pronto_ps2),
                         .onda(onda_teclado));
    wire [1:0] botoes = {~KEY[2], ~KEY[1]};
    wire [1:0] wave   = (botoes != 2'b00) ? botoes : onda_teclado;

    // ---------------------------------------------------------------------------------
    // NUCLEO DO SINTETIZADOR: gera as amostras das notas ligadas e as envia ao codec.
    // bclk e lrck vem do codec; dacdat volta para ele.
    // ---------------------------------------------------------------------------------
    synth_poly_core u_synth (.clk(CLOCK_50), .reset(reset), .notes(notes), .wave(wave),
                             .bclk(AUD_BCLK), .lrck(AUD_DACLRCK), .dacdat(AUD_DACDAT));

    // ---------------------------------------------------------------------------------
    // LEDS
    // ---------------------------------------------------------------------------------
    assign LEDR = SW[8] ? {2'b00, ultimo_codigo} : SW;   // normal: LED acompanha a chave; SW8 ligada: ultimo codigo do teclado
    assign LEDG = {6'b0, ack_err, done};       // LEDG1 = erro de ACK, LEDG0 = configurado; o resto apagado

    // ---------------------------------------------------------------------------------
    // DISPLAYS: o que mostrar (numeros de 4 bits) e um display_7seg para cada um
    // num_onda:  a onda vale 0 a 3, mas para quem le e mais natural 1 a 4, por isso o + 1.
    // num_notas: soma os 8 bits de notes (cada bit 1 = uma nota tocando). O resultado vai
    //            de 0 a 8; como a soma e guardada em 4 bits, cabe (4 bits vao ate 15).
    // 15 nao e um digito, entao o display_7seg apaga tudo: e o que HEX2 e HEX3 recebem.
    // ---------------------------------------------------------------------------------
    wire [3:0] num_onda  = {2'b00, wave} + 4'd1;
    wire [3:0] num_notas = notes[0] + notes[1] + notes[2] + notes[3]
                         + notes[4] + notes[5] + notes[6] + notes[7];

    display_7seg u_hex0 (.digito(num_onda),  .seg(HEX0));
    display_7seg u_hex1 (.digito(num_notas), .seg(HEX1));
    display_7seg u_hex2 (.digito(4'd15),     .seg(HEX2));   // apagado
    display_7seg u_hex3 (.digito(4'd15),     .seg(HEX3));   // apagado
endmodule
