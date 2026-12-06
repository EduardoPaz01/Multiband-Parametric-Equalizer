module master_limiter #(
	input 						reset,
	input 						clk,
	input 		signed [31:0] x,
	input 		       [15:0] gain,
	output reg 	signed [15:0] y
);

	localparam signed [23:0] KNEE_POS =  24'sd24576,
									 KNEE_NEG = -24'sd24576,
									 CEIL_POS =  24'sd40960,
									 CEIL_NEG = -24'sd40960;

	wire signed [16:0] gain_s;
	wire signed [48:0] prod;
	wire signed [48:0] prod_round;
	reg  signed [23:0] x_scaled;
	
	wire signed [23:0] exc_pos, exc_neg;
	wire signed [23:0] soft_pos, soft_neg;

	// Ganho master (Q8.24 * Q4.12 -> alinhado e arredondado para Q9.15)
	assign gain_s     = {1'b0, gain};
	assign prod       = x * gain_s;
	assign prod_round = prod + 49'sd1048576;

	// Aproximação linear por partes (inclinação 1/2 acima do joelho)
	assign exc_pos  = x_scaled - KNEE_POS;
	assign exc_neg  = KNEE_NEG - x_scaled;
	assign soft_pos = KNEE_POS + {1'b0, exc_pos[23:1]}; // divide por 2 por shift
	assign soft_neg = KNEE_NEG - {1'b0, exc_neg[23:1]}; // divide por 2 por shift

	always @(posedge clk) begin
		if (reset) begin
			x_scaled <= 24'sd0;
			y        <= 16'sd0;
		end else begin
			x_scaled <= prod_round[44:21];

			if (x_scaled >= CEIL_POS)
				y <= 16'sd32767;
			else if (x_scaled <= CEIL_NEG)
				y <= -16'sd32768;
			else if (x_scaled > KNEE_POS)
				y <= soft_pos[15:0];
			else if (x_scaled < KNEE_NEG)
				y <= soft_neg[15:0];
			else
				y <= x_scaled[15:0];
		end
	end
endmodule
