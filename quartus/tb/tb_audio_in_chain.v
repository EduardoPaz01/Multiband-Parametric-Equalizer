`timescale 1ns/1ps
// ============================================================================
//  tb_audio_in_chain  --  seno (freq/amplitude configuraveis) -> ADC -> decimacao
//                         -> DC blocker -> saida, sem filtros do EQ nem DAC de saida.
//
//  Uso (iverilog):  vvp sim.vvp +F_SIN=1000 +A_SIN=1.25 +SIM_MS=100
//  Uso (ModelSim):  vsim -c work.tb_audio_in_chain +F_SIN=1000 +A_SIN=1.25 -do "run -all"
//  Arquivos gerados:
//     adc.csv : t_ns, codigo_adc, v_pino   (384 kS/s, o que o ADC enxerga)
//     out.csv : t_ns, dec_data, out_data   (48 kS/s: antes e depois do DC blocker, Q1.23)
//  Para ver as formas de onda no ModelSim, adicione out_data e dec_data com
//  "Format > Analog (automatic)"; 1,0 em Q1.23 (2^23) equivale a 2,5 V no pino.
// ============================================================================
module tb_audio_in_chain;
    integer sim_ms;
    reg clk = 1'b0, rst_n = 1'b0;
    always #10 clk = ~clk;                          // 50 MHz

    wire        adc_valid;
    wire [11:0] adc_data;
    wire        out_valid, dec_valid, clip, overrun;
    wire signed [23:0] out_data, dec_data;

    adc_model u_adc (.clk(clk), .adc_valid(adc_valid), .adc_data(adc_data));

    audio_in_chain dut (
        .clk(clk), .rst_n(rst_n),
        .adc_valid(adc_valid), .adc_data(adc_data),
        .out_valid(out_valid), .out_data(out_data),
        .dec_valid(dec_valid), .dec_data(dec_data),
        .clip(clip), .overrun(overrun)
    );

    integer fa, fo, n_adc, n_out, n_over, n_clip;
    initial begin
        n_adc = 0; n_out = 0; n_over = 0; n_clip = 0;
        if (!$value$plusargs("SIM_MS=%d", sim_ms)) sim_ms = 100;
        fa = $fopen("adc.csv", "w");
        fo = $fopen("out.csv", "w");
        if ($test$plusargs("VCD")) begin $dumpfile("tb.vcd"); $dumpvars(0, tb_audio_in_chain); end
        repeat (5) @(posedge clk);
        #1 rst_n = 1'b1;
        #(sim_ms * 1000000.0);
        $fclose(fa); $fclose(fo);
        $display("FIM: %0d amostras ADC, %0d saidas (48 kHz), overruns=%0d, clips=%0d", n_adc, n_out, n_over, n_clip);
        $finish;
    end

    always @(posedge clk) begin
        if (adc_valid) begin
            $fdisplay(fa, "%0.1f %0d %0.6f", $realtime, adc_data, u_adc.v_cl);
            n_adc = n_adc + 1;
        end
        if (out_valid) begin
            $fdisplay(fo, "%0.1f %0d %0d", $realtime, dec_data, out_data);
            n_out = n_out + 1;
        end
        if (overrun) n_over = n_over + 1;
        if (clip)    n_clip = n_clip + 1;
    end
endmodule
