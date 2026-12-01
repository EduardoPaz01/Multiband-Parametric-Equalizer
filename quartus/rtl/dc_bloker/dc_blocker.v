// ============================================================================
//  dc_blocker  --  remove o nivel DC (polarizacao de 2,5 V, offset do ADC)
//
//  Estima o DC com um passa-baixas de 1a ordem com F bits fracionarios extras e o
//  subtrai da entrada  ->  passa-altas de 1a ordem:
//      dc[n+1] = dc[n] + (x[n]*2^F - dc[n]) / 2^K
//      y[n]    = x[n] - round(dc[n] / 2^F)
//  fc ~= Fs / (2*pi*2^K):  K = 9 -> ~15 Hz a 48 kHz  (constante de tempo ~10,7 ms)
//  Uma amostra por in_valid (48 kHz). Saida saturada em Q1.23.
// ============================================================================
module dc_blocker #(
    parameter DW = 24,
    parameter K  = 9,
    parameter F  = 10
)(
    input  wire                  clk,
    input  wire                  rst_n,
    input  wire                  in_valid,
    input  wire signed [DW-1:0]  in_data,
    output reg                   out_valid,
    output reg  signed [DW-1:0]  out_data,
    output reg                   clip
);
    localparam signed [DW-1:0] OMAX = {1'b0, {(DW-1){1'b1}}};
    localparam signed [DW-1:0] OMIN = {1'b1, {(DW-1){1'b0}}};

    reg  signed [DW+F-1:0] dc;
    wire signed [DW+F-1:0] x_sh   = {in_data, {F{1'b0}}};
    wire signed [DW+F:0]   diff   = x_sh - dc;
    wire signed [DW+F-1:0] dc_r   = dc + (1 <<< (F-1));
    wire signed [DW:0]     dc_q   = dc_r >>> F;
    wire signed [DW:0]     y_full = in_data - dc_q;
    wire y_pos = (y_full > OMAX);
    wire y_neg = (y_full < OMIN);

    always @(posedge clk) begin
        out_valid <= 1'b0;
        if (!rst_n) begin
            dc <= {(DW+F){1'b0}}; out_data <= {DW{1'b0}}; clip <= 1'b0;
        end else if (in_valid) begin
            dc        <= dc + (diff >>> K);
            out_data  <= y_pos ? OMAX : (y_neg ? OMIN : y_full[DW-1:0]);
            clip      <= y_pos | y_neg;
            out_valid <= 1'b1;
        end
    end
endmodule
