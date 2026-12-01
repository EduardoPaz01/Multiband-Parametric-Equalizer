// ============================================================================
//  audio_in_chain  --  caminho de entrada: ADC -> decimacao -> DC blocker
//
//      adc_if --> cic_decim (/4) --> fir_decim2 (/2) --> dc_blocker --> out
//      12 b        384 kS/s          96 kS/s              48 kS/s        Q1.23
//
//  A taxa de saida = taxa de adc_valid / 8 (384 kS/s -> 48 kS/s). Nao depende do
//  clock: o bloco so reage aos strobes do ADC.
//  Ganho digital unitario: out = (codigo_ADC - 2048) * 2^12  ->  1,0 (Q1.23) = 2,5 V.
//  dec_* e o sinal depois da decimacao, antes do DC blocker (para depuracao).
// ============================================================================
module audio_in_chain #(
    parameter CIC_N     = 4,
    parameter CIC_LOG2R = 2,
    parameter FIR_NT    = 63,
    parameter FIR_CFR   = 17,
    parameter DCB_K     = 9
)(
    input  wire                clk,
    input  wire                rst_n,

    input  wire                adc_valid,
    input  wire        [11:0]  adc_data,

    output wire                out_valid,
    output wire signed [23:0]  out_data,
    output wire                dec_valid,
    output wire signed [23:0]  dec_data,
    output wire                clip,
    output wire                overrun
);
    localparam CIC_W = 12 + CIC_N*CIC_LOG2R;
    localparam SH    = FIR_CFR + CIC_N*CIC_LOG2R - 12;

    wire               x_valid;
    wire signed [11:0] x_data;
    wire               c_valid;
    wire signed [CIC_W-1:0] c_data;
    wire               f_clip, d_clip;

    adc_if u_adc_if (.clk(clk), .rst_n(rst_n), .adc_valid(adc_valid), .adc_data(adc_data),
                     .x_valid(x_valid), .x_data(x_data));

    cic_decim #(.N(CIC_N), .LOG2R(CIC_LOG2R), .IW(12)) u_cic (
        .clk(clk), .rst_n(rst_n), .in_valid(x_valid), .in_data(x_data),
        .out_valid(c_valid), .out_data(c_data));

    fir_decim2 #(.IW(CIC_W), .NT(FIR_NT), .CWD(18), .SH(SH), .OW(24)) u_fir (
        .clk(clk), .rst_n(rst_n), .in_valid(c_valid), .in_data(c_data),
        .out_valid(dec_valid), .out_data(dec_data), .clip(f_clip), .overrun(overrun));

    dc_blocker #(.DW(24), .K(DCB_K), .F(10)) u_dcb (
        .clk(clk), .rst_n(rst_n), .in_valid(dec_valid), .in_data(dec_data),
        .out_valid(out_valid), .out_data(out_data), .clip(d_clip));

    assign clip = f_clip | d_clip;
endmodule
