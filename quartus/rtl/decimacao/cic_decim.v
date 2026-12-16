// ============================================================================
//  cic_decim  --  filtro CIC decimador (N integradores, N combs, R = 2^LOG2R)
//
//  Opera por strobes (in_valid), independente da frequencia do clock.
//  Ganho DC = R^N = 2^(N*LOG2R).  Largura interna: CW = IW + N*LOG2R (aritmetica
//  modular de Hogenauer, sem perda).  Integradores em pipeline (usam o valor
//  anterior do estagio anterior): so adiciona atraso, a magnitude e a de um CIC.
//  Os combs rodam em serie, 1 por ciclo, apos cada decimacao.
// ============================================================================
module cic_decim #(
    parameter N     = 4,
    parameter LOG2R = 2,            // R = 4
    parameter IW    = 12,
    parameter CW    = IW + N*LOG2R
)(
    input  wire                   clk,
    input  wire                   rst_n,
    input  wire                   in_valid,
    input  wire signed [IW-1:0]   in_data,
    output reg                    out_valid,
    output reg  signed [CW-1:0]   out_data
);
    localparam R = (1 << LOG2R);

    reg signed [CW-1:0] integ [0:N-1];
    reg signed [CW-1:0] dly   [0:N-1];
    reg signed [CW-1:0] cur;
    reg [LOG2R-1:0]     cnt;
    reg [3:0]           stage;
    reg                 busy;
    integer k;

    wire signed [CW-1:0] comb_out = cur - dly[stage];

    always @(posedge clk) begin
        out_valid <= 1'b0;
        if (!rst_n) begin
            cnt <= {LOG2R{1'b0}}; busy <= 1'b0; stage <= 4'd0; cur <= {CW{1'b0}};
            out_data <= {CW{1'b0}};
            for (k = 0; k < N; k = k + 1) begin
                integ[k] <= {CW{1'b0}};
                dly[k]   <= {CW{1'b0}};
            end
        end else begin
            if (in_valid) begin
                integ[0] <= integ[0] + in_data;
                for (k = 1; k < N; k = k + 1)
                    integ[k] <= integ[k] + integ[k-1];
                if (cnt == R-1) begin           // decima: captura a saida do ultimo integrador
                    cnt   <= {LOG2R{1'b0}};
                    cur   <= integ[N-1];
                    stage <= 4'd0;
                    busy  <= 1'b1;
                end else begin
                    cnt <= cnt + 1'b1;
                end
            end
            if (busy) begin                     // cadeia de combs, 1 estagio por ciclo
                cur        <= comb_out;
                dly[stage] <= cur;
                if (stage == N-1) begin
                    busy      <= 1'b0;
                    out_data  <= comb_out;
                    out_valid <= 1'b1;
                end
                stage <= stage + 4'd1;
            end
        end
    end
endmodule
