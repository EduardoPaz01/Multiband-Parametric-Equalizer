`timescale 1ns/1ps
// ============================================================================
//  adc_model  --  MODELO COMPORTAMENTAL (so simulacao, nao sintetizavel)
//
//  Reproduz o circuito de entrada do esquematico + o ADC do MAX 10:
//    seno do P2 -> C1 10uF / (R1||R2) (passa-altas ~2,2 Hz) -> +2,5 V de polarizacao
//    -> AD711 (buffer, ganho 1) -> R3 -> clamp BAT54 (-0,25 V .. 4,75 V)
//    -> ADC 12 bits, faixa 0..5 V no pino (divisor /2 da placa, Vref 2,5 V)
//
//  Parametros configuraveis por +plusargs (ou edite os valores padrao):
//    +F_SIN=<Hz>   frequencia do seno       (padrao 1000)
//    +A_SIN=<V>    amplitude de pico, em V  (padrao 1.25)
//    +V_OFFS=<V>   erro de DC somado ao ponto de polarizacao (padrao 0.030)
//    +V_BIAS=<V>   polarizacao                (padrao 2.5)
//    +FS_ADC=<Hz>  taxa de amostragem do ADC  (padrao 384000)
//    +NOISE=<Vrms> ruido branco no sinal      (padrao 0)
//  Saidas: adc_valid (pulso de 1 ciclo de clk) e adc_data[11:0].
//  Variaveis reais legiveis por hierarquia: v_in (V do P2), v_pin (V no pino do ADC).
// ============================================================================
module adc_model (
    input  wire        clk,
    output reg         adc_valid,
    output reg  [11:0] adc_data
);
    real f_sin, a_sin, v_offs, v_bias, fs_adc, noise;
    real r_bias, c1, v_clamp_lo, v_clamp_hi, vfs;
    real ts_ns, tau, alpha;
    real v_in, v_in_prev, v_hp, v_pin, v_cl, t_s, lsb, u1, u2, gauss;
    integer code, seed;
    reg        pending;
    reg [11:0] code_q;

    initial begin
        f_sin = 1000.0; a_sin = 1.25; v_offs = 0.030; v_bias = 2.5; fs_adc = 384000.0; noise = 0.0;
        r_bias = 1.0 / (1.0/10000.0 + 1.0/24900.0);      // R1 || R2
        c1 = 10.0e-6; v_clamp_lo = -0.25; v_clamp_hi = 4.75; vfs = 5.0;
        if ($value$plusargs("F_SIN=%f",  f_sin));
        if ($value$plusargs("A_SIN=%f",  a_sin));
        if ($value$plusargs("V_OFFS=%f", v_offs));
        if ($value$plusargs("V_BIAS=%f", v_bias));
        if ($value$plusargs("FS_ADC=%f", fs_adc));
        if ($value$plusargs("NOISE=%f",  noise));
        ts_ns = 1.0e9 / fs_adc;
        tau   = c1 * r_bias;
        alpha = tau / (tau + 1.0/fs_adc);                // passa-altas discreto de 1a ordem
        lsb   = vfs / 4096.0;
        v_in_prev = 0.0; v_hp = 0.0; pending = 1'b0; seed = 7;
        adc_valid = 1'b0; adc_data = 12'd0;
        forever begin
            #(ts_ns);
            t_s  = $realtime * 1.0e-9;
            v_in = a_sin * $sin(6.283185307179586 * f_sin * t_s);
            v_hp = alpha * (v_hp + v_in - v_in_prev);    // acoplamento AC (C1)
            v_in_prev = v_in;
            gauss = 0.0;
            if (noise > 0.0) begin
                u1 = ($itor($random(seed) & 32'h7fffffff) + 1.0) / 2147483649.0;
                u2 = ($itor($random(seed) & 32'h7fffffff) + 1.0) / 2147483649.0;
                gauss = noise * $sqrt(-2.0 * $ln(u1)) * $cos(6.283185307179586 * u2);
            end
            v_pin = v_bias + v_offs + v_hp + gauss;      // buffer AD711, ganho 1
            v_cl  = v_pin;
            if (v_cl < v_clamp_lo) v_cl = v_clamp_lo;    // clamp dos BAT54
            if (v_cl > v_clamp_hi) v_cl = v_clamp_hi;
            code = $rtoi($floor(v_cl / lsb));            // quantizador do ADC
            if (code < 0)    code = 0;
            if (code > 4095) code = 4095;
            code_q  = code;
            pending = 1'b1;
        end
    end

    always @(posedge clk) begin
        adc_valid <= 1'b0;
        if (pending) begin
            adc_data  <= code_q;
            adc_valid <= 1'b1;
            pending   <= 1'b0;
        end
    end
endmodule
