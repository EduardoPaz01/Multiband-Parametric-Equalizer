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
	
	// stimuli
	initial begin
		f = $fopen("output.csv", "w");
		clk_dsp = 0;
		clk_ds  = 0;
		reset   = 1;
		x       = 32'sd0;
		gain    = 16'd4096; // 0 dB (ganho unitário em Q4.12)
		#200;
		reset   = 0;

		// 1. Zona limpa (0,5 -> esperado: +16384)
		x = 32'sd8388608;
		#400;

		// 2. Zona de saturação suave (1,0 -> esperado: 24576 + 8192/2 = +28672)
		x = 32'sd16777216;
		#400;

		// 3. Teto máximo (1,5 -> esperado: +32767)
		x = 32'sd25165824;
		#400;

		// 4. Teto negativo (-1,5 -> esperado: -32768)
		x = -32'sd25165824;
		#400;

		$fclose(f);
		$finish;
	end
);
endmodule
