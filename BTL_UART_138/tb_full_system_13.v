`timescale 1ns/1ps

module tb_full_system_13;

    //==================================================================
    // BẢN TIN THỰC TẾ
    //==================================================================
    parameter ACTUAL_BITS = 51; 
    reg [ACTUAL_BITS-1:0] actual_data = 51'b1101011001110100010101101010011110011010101010011;

    //==================================================================
    // CLOCK / BAUD
    //==================================================================
    parameter CLK_FREQ = 50_000_000;
    parameter BAUD = 115200;
    parameter BIT_CYCLES = CLK_FREQ / BAUD; 
    parameter CLK_PERIOD_NS = 1_000_000_000 / CLK_FREQ; 
    parameter BIT_TIME_NS = BIT_CYCLES * CLK_PERIOD_NS; 

    //==================================================================
    // Padding dữ liệu
    //==================================================================
    parameter PADDED_BYTES = (ACTUAL_BITS + 7) / 8; // ceil(bits/8)
    reg [8*PADDED_BYTES-1:0] padded_data;
    reg [7:0] tx_bytes [0:255];          // dữ liệu từng byte
    reg [12:0] encoded_bytes [0:255];   // lưu Hamming (13,8) codeword
    integer i, groups;

    //==================================================================
    // CLOCK / RESET
    //==================================================================
    reg clk = 0;
    reg rst = 1;
    always #(CLK_PERIOD_NS/2) clk = ~clk;

    //==================================================================
    // UART signals
    //==================================================================
    reg tx_start = 0;
    reg [7:0] tx_data = 0;
    wire tx_serial;
    wire tx_busy;

    reg serial_corrupt = 0;
    wire serial_line;
    assign serial_line = tx_serial ^ serial_corrupt;

    wire [7:0] rx_data;
    wire [3:0] dec_out;
    wire single_err, double_err;

    //==================================================================
    // Instantiate UART + Hamming(13,8) modules
    //==================================================================
    uart_tx_hamming13 #(.CLKS_PER_BIT(BIT_CYCLES)) uart_tx_inst (
        .clk(clk), .rst_n(~rst), .data_in(tx_data), .tx_start(tx_start),
        .tx_serial(tx_serial)
    );

    uart_rx_hamming13 #(.CLKS_PER_BIT(BIT_CYCLES)) uart_rx_inst (
        .clk(clk), .rst_n(~rst), .rx_serial(serial_line),
        .data_out(rx_data), .single_error(single_err), .double_error(double_err)
    );

    hamming_encoder enc_inst(.data_in(tx_data[7:0]), .code_out(encoded_bytes[0]));
    hamming_decoder dec_inst(.code_in(rx_data), .data_out(dec_out),
                             .single_error(single_err), .double_error(double_err));

    //==================================================================
    // INITIAL BLOCK
    //==================================================================
    initial begin
        $dumpfile("tb_full_system_13.vcd");
        $dumpvars(0, tb_full_system_13);

        // Padding dữ liệu
        padded_data = 0;
        padded_data[ACTUAL_BITS-1:0] = actual_data;
        groups = PADDED_BYTES;

        // Tạo mảng tx_bytes
        for (i = 0; i < groups; i = i + 1) begin
            tx_bytes[i] = padded_data[i*8 +: 8];
        end

        // Encode tất cả byte trước
        for (i = 0; i < groups; i = i + 1) begin
            tx_data = tx_bytes[i];
            #20; // delay để encoder cập nhật
            encoded_bytes[i] = enc_inst.code_out;
        end

        // Reset
        rst = 1; tx_start = 0; serial_corrupt = 0;
        #200; rst = 0; #200;

        // Phase 1: No error
        $display("\n=== PHASE 1: NO ERROR ===");
        send_all_bytes(0);

        // Phase 2: Single-bit error
        $display("\n=== PHASE 2: SINGLE-BIT ERROR ===");
        send_all_bytes(1);

        // Phase 3: Double-bit error
        $display("\n=== PHASE 3: DOUBLE-BIT ERROR ===");
        send_all_bytes(2);

        #100000;
        $display("\n=== SIM END ===");
        $finish;
    end

    //==================================================================
    // TASK: send_all_bytes
    //==================================================================
    task send_all_bytes;
        input integer error_mode;
        integer k;
        integer err_bit1, err_bit2;
    begin
        for (k = 0; k < groups; k = k + 1) begin
            tx_data = tx_bytes[k];
            @(negedge clk);
            while (tx_busy) @(negedge clk);
            tx_start = 1;
            @(negedge clk);
            tx_start = 0;

            // Inject lỗi nếu cần
            serial_corrupt = 0;
            if (error_mode == 1) begin
                err_bit1 = $urandom_range(0,12);
                serial_corrupt = 1'b1;
                #(BIT_TIME_NS * err_bit1 / 13);
                serial_corrupt = 0;
            end else if (error_mode == 2) begin
                err_bit1 = $urandom_range(0,12);
                do begin
                    err_bit2 = $urandom_range(0,12);
                end while (err_bit2 == err_bit1);

                serial_corrupt = 1'b1;
                #(BIT_TIME_NS * err_bit1 / 13);
                serial_corrupt = 0;
                #(BIT_TIME_NS * err_bit2 / 13);
                serial_corrupt = 1'b1;
                #(BIT_TIME_NS / 10);
                serial_corrupt = 0;
            end

            #1; // delay cho decoder
            $display("Sent byte #%0d: 0x%02h Encoded=0x%03h RX=0x%02h decoded_nibble=0x%01h single_err=%b double_err=%b",
                     k, tx_bytes[k], encoded_bytes[k], rx_data, dec_out, single_err, double_err);

            #(BIT_TIME_NS*2);
        end
    end
    endtask

endmodule
