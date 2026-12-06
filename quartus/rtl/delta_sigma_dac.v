module delta_sigma_dac (
	input 				reset,
	input 				clk,
	input 	signed 	[15:0] x, //entrada de 16 bits para o modulador
	output 	reg 		y
);
	wire [15:0] x_unsigned;
	wire [16:0] sum;
	reg  [15:0] acc;

	// Converte signed [-32768, +32767] para unsigned [0, 65535]
	assign x_unsigned = {~x[15], x[14:0]};
	assign sum        = {1'b0, acc} + {1'b0, x_unsigned};
	
	always @(posedge clk) begin
		if (reset) begin
			acc <= 16'd0;
			y   <= 1'b0;
		end else begin
			acc <= sum[15:0];
			y   <= sum[16]; // carry-out gera o sinal PDM de 1 bit
		end
	end
	
endmodule
