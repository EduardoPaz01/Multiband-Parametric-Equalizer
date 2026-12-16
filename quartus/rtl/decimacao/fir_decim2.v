// ============================================================================
//  fir_decim2  --  FIR de fase linear com decimacao por 2 (MAC serial)
//
//  A cada 2 amostras de entrada calcula 1 saida: y = sum h[i]*x[n-i], i = 0..NT-1.
//  1 MAC por ciclo (NT+4 ciclos por saida), memoria de amostras de 64 posicoes.
//  Os coeficientes vem de fir_coef_rom (Q1.CFR, gerada por model/gen_fir_coef.py)
//  e ja compensam o droop do CIC, entao o ganho CIC+FIR e 1 na banda de audio.
//
//  Escala: out = round(acc >> SH), SH = CFR + N*LOG2R - (OUT_FRAC - IN_FRAC)
//          (12 bits Q1.11 na entrada do CIC -> Q1.23 na saida: diferenca = 12)
//  Q1.23: 1,0 = 2,5 V no pino do header (metade da faixa de 5 V).
// ============================================================================
module fir_decim2 #(
    parameter IW  = 20,        // largura da entrada (saida do CIC)
    parameter NT  = 63,        // taps (<= 64)
    parameter CWD = 18,        // largura do coeficiente
    parameter SH  = 13,        // deslocamento final
    parameter OW  = 24         // largura da saida (Q1.23)
)(
    input  wire                  clk,
    input  wire                  rst_n,
    input  wire                  in_valid,
    input  wire signed [IW-1:0]  in_data,
    output reg                   out_valid,
    output reg  signed [OW-1:0]  out_data,
    output reg                   clip,
    output reg                   overrun
);
    localparam ACCW = IW + CWD + 6;
    localparam signed [OW-1:0] OMAX = {1'b0, {(OW-1){1'b1}}};
    localparam signed [OW-1:0] OMIN = {1'b1, {(OW-1){1'b0}}};
    localparam signed [ACCW-1:0] HALF = 1 <<< (SH-1);

    // memoria de amostras (zerada na partida)
    reg signed [IW-1:0] mem [0:63];
    integer j;
    initial for (j = 0; j < 64; j = j + 1) mem[j] = {IW{1'b0}};

    reg  [5:0] wr, wr_new;
    reg        ph, run;
    reg  [6:0] i;

    wire [5:0] rd_addr = wr_new - i[5:0];
    reg  signed [IW-1:0] m_q;
    always @(posedge clk) m_q <= mem[rd_addr];

    wire signed [CWD-1:0] c_q;
    fir_coef_rom u_rom (.clk(clk), .addr(i[5:0]), .q(c_q));

    // pipeline: issue -> (m_q,c_q) -> prod -> acc
    reg v1, f1, l1, v2, f2, l2, v3, l3;
    reg signed [IW+CWD-1:0] prod;
    reg signed [ACCW-1:0]   acc;
    wire signed [ACCW-1:0]  prod_x = prod;

    always @(posedge clk) begin
        prod <= m_q * c_q;
        if (v2) acc <= (f2 ? {ACCW{1'b0}} : acc) + prod_x;
    end

    wire done = v3 & l3;
    wire signed [ACCW-1:0]    acc_r  = acc + HALF;
    wire signed [ACCW-SH-1:0] o_full = acc_r >>> SH;
    wire o_pos = (o_full > OMAX);
    wire o_neg = (o_full < OMIN);

    always @(posedge clk) begin
        out_valid <= 1'b0;
        overrun   <= 1'b0;
        v1 <= 1'b0;
        if (!rst_n) begin
            wr <= 6'd0; wr_new <= 6'd0; ph <= 1'b0; run <= 1'b0; i <= 7'd0;
            v2 <= 1'b0; v3 <= 1'b0; f1 <= 1'b0; f2 <= 1'b0; l1 <= 1'b0; l2 <= 1'b0; l3 <= 1'b0;
            clip <= 1'b0; out_data <= {OW{1'b0}};
        end else begin
            v2 <= v1; f2 <= f1; l2 <= l1;
            v3 <= v2; l3 <= l2;

            if (in_valid) begin
                mem[wr] <= in_data;
                wr_new  <= wr;
                wr      <= wr + 6'd1;
                ph      <= ~ph;
                if (run) overrun <= 1'b1;
                if (ph) begin run <= 1'b1; i <= 7'd0; end
            end

            if (run) begin                       // emite 1 par (amostra, coef) por ciclo
                v1 <= 1'b1;
                f1 <= (i == 7'd0);
                l1 <= (i == NT-1);
                if (i == NT-1) run <= 1'b0;
                else           i   <= i + 7'd1;
            end

            if (done) begin
                out_data  <= o_pos ? OMAX : (o_neg ? OMIN : o_full[OW-1:0]);
                out_valid <= 1'b1;
                clip      <= o_pos | o_neg;
            end
        end
    end
endmodule
