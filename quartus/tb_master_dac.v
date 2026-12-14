`timescale 100ns/100ns
module tb_master_dac(

	integer f;
	reg reset;
	reg clk_dsp;
	reg clk_ds;

	reg  signed [31:0] x;
	reg         [15:0] gain;
	wire signed [15:0] y_lim;
	wire               y_dac;
	
	always #100 clk_dsp = ~clk_dsp; // clock lento do DSP (48 kHz simulado)
	always #1   clk_ds  = ~clk_ds;  // clock rápido do Delta-Sigma (100x maior)

	master_limiter dut_lim (
		.reset(reset), .clk(clk_dsp), .x(x), .gain(gain), .y(y_lim)
	);

	delta_sigma_dac dut_dac (
		.reset(reset), .clk(clk_ds), .x(y_lim), .y(y_dac)
	);

	always @(posedge clk_ds) begin
		if (!reset)
			$fwrite(f, "%d, %d, %b\n", x, y_lim, y_dac);
	end

);
endmodule
