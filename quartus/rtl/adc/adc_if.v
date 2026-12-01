// ============================================================================
//  adc_if  --  interface com o ADC do MAX 10 (DE10-Lite)
//
//  Entrada : adc_valid / adc_data[11:0]  (codigo binario deslocado, 0..4095)
//            -> na placa vem do "response" do IP Modular ADC (canal ADC1IN1 = A0)
//            -> no testbench vem do modelo comportamental adc_model.v
//  Saida   : x_valid / x_data[11:0] com sinal (complemento de 2), centrado em 0
//
//  Na DE10-Lite o header Arduino entra por um divisor /2 para o ADC de Vref = 2,5 V,
//  entao 0..5 V no pino -> codigo 0..4095 e o ponto medio de 2,5 V -> codigo 2048.
//  Converter para "com sinal" e so inverter o MSB:  s = codigo - 2048.
//  Ganho digital = 1 (unitario): +-2,5 V no pino = +-1,0 em escala cheia.
// ============================================================================
module adc_if (
    input  wire               clk,
    input  wire               rst_n,
    input  wire               adc_valid,
    input  wire        [11:0] adc_data,
    output reg                x_valid,
    output reg  signed [11:0] x_data
);
    always @(posedge clk) begin
        x_valid <= 1'b0;
        if (!rst_n) begin
            x_data <= 12'sd0;
        end else if (adc_valid) begin
            x_data  <= {~adc_data[11], adc_data[10:0]};
            x_valid <= 1'b1;
        end
    end
endmodule
