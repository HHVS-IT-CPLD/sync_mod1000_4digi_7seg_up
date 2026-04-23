module sync_mod1000_4digi_7seg_up (
	input  wire clk,          // CPLD Pin 11
	input  wire rst,          // CPLD Pin 12, active-high synchronous reset
	output reg  a,            // CPLD Pin 1
	output reg  b,            // CPLD Pin 2
	output reg  c,            // CPLD Pin 3
	output reg  d,            // CPLD Pin 4
	output reg  e,            // CPLD Pin 5
	output reg  f,            // CPLD Pin 6
	output reg  g,            // CPLD Pin 7
	output reg  [3:0] com     // 4-digit common pins (ones,tens,hund,thou), active-low
);

	// Divide-by-1000 synchronous down counter: 999 -> ... -> 0 -> 999
	reg [9:0] div_cnt;
	reg       tick_1k;

	// Scan/multiplex and BCD digits
	reg [15:0] scan_cnt;
	reg [1:0]  scan_sel;
	reg [3:0]  digit_val;
	reg [3:0]  thou;
	reg [3:0]  hund;
	reg [3:0]  tens;
	reg [3:0]  ones;
	reg [6:0]  seg;

	// mod-1000 down counter + tick generation
	always @(posedge clk) begin
		if (rst) begin
			div_cnt <= 10'd999;
			tick_1k <= 1'b0;
		end else begin
			if (div_cnt == 10'd0) begin
				div_cnt <= 10'd999;
				tick_1k <= 1'b1;
			end else begin
				div_cnt <= div_cnt - 10'd1;
				tick_1k <= 1'b0;
			end
		end
	end

	// 0 -> 1000 loop in BCD, update only when tick_1k pulses
	always @(posedge clk) begin
		if (rst) begin
			thou <= 4'd0;
			hund <= 4'd0;
			tens <= 4'd0;
			ones <= 4'd0;
		end else if (tick_1k) begin
			if ((thou == 4'd1) && (hund == 4'd0) && (tens == 4'd0) && (ones == 4'd0)) begin
				thou <= 4'd0;
				hund <= 4'd0;
				tens <= 4'd0;
				ones <= 4'd0;
			end else begin
				if (ones != 4'd9) begin
					ones <= ones + 4'd1;
				end else begin
					ones <= 4'd0;
					if (tens != 4'd9) begin
						tens <= tens + 4'd1;
					end else begin
						tens <= 4'd0;
						if (hund != 4'd9) begin
							hund <= hund + 4'd1;
						end else begin
							hund <= 4'd0;
							if (thou != 4'd1) begin
								thou <= thou + 4'd1;
							end
						end
					end
				end
			end
		end
	end

	// Scan counter for multiplex refresh
	always @(posedge clk) begin
		if (rst) begin
			scan_cnt <= 16'd0;
		end else begin
			scan_cnt <= scan_cnt + 16'd1;
		end
	end

	always @(*) begin
		// Use lower bits to keep multiplex refresh fast enough on low-frequency lab clocks.
		scan_sel = scan_cnt[4:3];
	end

	// Select current digit and common enable (active-low)
	always @(*) begin
		case (scan_sel)
			2'b00: begin
				com      = 4'b1110;
				digit_val = ones;
			end
			2'b01: begin
				com      = 4'b1101;
				digit_val = tens;
			end
			2'b10: begin
				com      = 4'b1011;
				digit_val = hund;
			end
			default: begin
				com      = 4'b0111;
				digit_val = thou;
			end
		endcase
	end

	// 7-seg decode for common-anode (active-low): seg = {a,b,c,d,e,f,g}
	always @(*) begin
		case (digit_val)
			4'd0: seg = 7'b0000001;
			4'd1: seg = 7'b1001111;
			4'd2: seg = 7'b0010010;
			4'd3: seg = 7'b0000110;
			4'd4: seg = 7'b1001100;
			4'd5: seg = 7'b0100100;
			4'd6: seg = 7'b0100000;
			4'd7: seg = 7'b0001111;
			4'd8: seg = 7'b0000000;
			4'd9: seg = 7'b0000100;
			default: seg = 7'b1111111;
		endcase
	end

	// Drive segment outputs
	always @(*) begin
		a = seg[6];
		b = seg[5];
		c = seg[4];
		d = seg[3];
		e = seg[2];
		f = seg[1];
		g = seg[0];
	end

endmodule