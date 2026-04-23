module sync_mod1000_4digi_7seg_up (
	input  wire clk,          // 系統時脈輸入，接 CPLD 第 11 腳
	input  wire rst,          // 同步重置信號，rst=1 時執行重置、rst=0 時正常運作，屬高態動作，接 CPLD 第 12 腳
	output reg  a,            // 七段顯示器 a 段輸出，接 CPLD 第 1 腳
	output reg  b,            // 七段顯示器 b 段輸出，接 CPLD 第 2 腳
	output reg  c,            // 七段顯示器 c 段輸出，接 CPLD 第 3 腳
	output reg  d,            // 七段顯示器 d 段輸出，接 CPLD 第 4 腳
	output reg  e,            // 七段顯示器 e 段輸出，接 CPLD 第 5 腳
	output reg  f,            // 七段顯示器 f 段輸出，接 CPLD 第 6 腳
	output reg  g,            // 七段顯示器 g 段輸出，接 CPLD 第 7 腳
	output reg  [3:0] com     // 四位數共用端控制，順序為個/十/百/千位，低電位有效
);

	// -------------------------------------------------------------------------
	// 模組功能說明：
	// 1. 先利用 div_cnt 把輸入時脈除頻，週期性產生單拍脈波 tick_1k。
	// 2. 每次收到 tick_1k 時，BCD 四位數字從 0000 開始往上計數到 1000。
	// 3. 到達 1000 後下一次再回到 0000，形成 0000 -> 1000 -> 0000 的循環。
	// 4. 透過 scan_cnt 持續切換目前啟用的位數，使用動態掃描方式驅動四位七段顯示器。
	// -------------------------------------------------------------------------

	// 除頻計數器：從 999 倒數到 0。
	// 歸零時表示經過 1000 個 clk 週期，並在同一拍送出 tick_1k = 1。
	reg [9:0] div_cnt;
	reg       tick_1k;

	// 掃描與顯示相關暫存器。
	// scan_cnt  : 自由遞增計數器，用來產生位掃描節奏。
	// scan_sel  : 由 scan_cnt 的部分位元決定目前顯示哪一位。
	// digit_val : 目前被選中那一位要送去解碼的 BCD 數值。
	// thou/hund/tens/ones : 千、百、十、個位的 BCD 數字。
	// seg       : 七段解碼結果，位元順序為 {a,b,c,d,e,f,g}。
	reg [15:0] scan_cnt;
	reg [1:0]  scan_sel;
	reg [3:0]  digit_val;
	reg [3:0]  thou;
	reg [3:0]  hund;
	reg [3:0]  tens;
	reg [3:0]  ones;
	reg [6:0]  seg;

	// 1000 分頻倒數器與單拍更新脈波產生。
	// 這段 always block 完全同步於 clk，rst 為同步重置。
	always @(posedge clk) begin
		if (rst) begin
			// 重置後先回到倒數起點，且不輸出更新脈波。
			div_cnt <= 10'd999;
			tick_1k <= 1'b0;
		end else begin
			if (div_cnt == 10'd0) begin
				// 倒數結束時重新載入 999，並輸出一個時脈寬度的 tick。
				div_cnt <= 10'd999;
				tick_1k <= 1'b1;
			end else begin
				// 尚未倒數完成時持續遞減，tick 維持為 0。
				div_cnt <= div_cnt - 10'd1;
				tick_1k <= 1'b0;
			end
		end
	end

	// BCD 四位數遞增計數器，只在 tick_1k 為 1 的那一拍更新。
	// 計數流程如下：
	// 0000, 0001, ... , 0999, 1000, 0000, ...
	// 因為題目只需要顯示到 1000，所以千位只會用到 0 或 1。
	always @(posedge clk) begin
		if (rst) begin
			// 重置後顯示 0000。
			thou <= 4'd0;
			hund <= 4'd0;
			tens <= 4'd0;
			ones <= 4'd0;
		end else if (tick_1k) begin
			if ((thou == 4'd1) && (hund == 4'd0) && (tens == 4'd0) && (ones == 4'd0)) begin
				// 若目前已經是 1000，下一次更新就回到 0000。
				thou <= 4'd0;
				hund <= 4'd0;
				tens <= 4'd0;
				ones <= 4'd0;
			end else begin
				if (ones != 4'd9) begin
					// 個位尚未到 9，直接加 1。
					ones <= ones + 4'd1;
				end else begin
					// 個位由 9 進位回 0，檢查十位是否需要進位。
					ones <= 4'd0;
					if (tens != 4'd9) begin
						// 十位尚未到 9，十位加 1 即可。
						tens <= tens + 4'd1;
					end else begin
						// 十位由 9 進位回 0，繼續檢查百位。
						tens <= 4'd0;
						if (hund != 4'd9) begin
							// 百位尚未到 9，百位加 1 即可。
							hund <= hund + 4'd1;
						end else begin
							// 百位由 9 進位回 0，最後再檢查千位。
							hund <= 4'd0;
							if (thou != 4'd1) begin
								// 千位只允許從 0 變成 1，不會再往上增加。
								thou <= thou + 4'd1;
							end
						end
					end
				end
			end
		end
	end

	// 位掃描計數器。
	// 此計數器不影響顯示內容，只負責提供快速切換四位顯示器的節奏。
	always @(posedge clk) begin
		if (rst) begin
			scan_cnt <= 16'd0;
		end else begin
			scan_cnt <= scan_cnt + 16'd1;
		end
	end

	always @(*) begin
		// 取 scan_cnt 的較低位元作為掃描選擇。
		// 使用較低位元可在較低頻實驗時脈下仍維持足夠快的切換速度，
		// 讓人眼看起來像是四位數同時亮起。
		scan_sel = scan_cnt[4:3];
	end

	// 依照 scan_sel 決定目前要顯示哪一位數字，並啟用對應的共用端。
	// com 為低電位有效，因此只有一個位元會被拉成 0，其餘保持 1。
	always @(*) begin
		case (scan_sel)
			2'b00: begin
				// 啟用個位。
				com      = 4'b1110;
				digit_val = ones;
			end
			2'b01: begin
				// 啟用十位。
				com      = 4'b1101;
				digit_val = tens;
			end
			2'b10: begin
				// 啟用百位。
				com      = 4'b1011;
				digit_val = hund;
			end
			default: begin
				// 啟用千位。
				com      = 4'b0111;
				digit_val = thou;
			end
		endcase
	end

	// 七段顯示器解碼表。
	// 這裡假設使用共陽極七段顯示器，因此段訊號也是低電位亮燈。
	// seg 的位元順序固定為 {a,b,c,d,e,f,g}。
	// 例如顯示數字 0 時，a~f 需點亮、g 熄滅，所以編碼為 0000001。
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

	// 將 seg 各位元拆開後分別送到實體輸出腳位。
	// 這樣可以讓前面的解碼邏輯只處理 seg 匯流排，最後再統一分派到 a~g。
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