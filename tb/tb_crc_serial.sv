// Brendan Lynskey 2025
`default_nettype none

module tb_crc_serial;

    // ----------------------------------------------------------------
    // Scoreboard
    // ----------------------------------------------------------------
    integer pass_count = 0;
    integer fail_count = 0;
    integer total_tests = 0;

    task check(input string name, input logic [31:0] actual, expected);
        total_tests++;
        if (actual === expected) begin
            pass_count++;
            $display("[PASS] %s", name);
        end else begin
            fail_count++;
            $display("[FAIL] %s: got %h, expected %h", name, actual, expected);
        end
    endtask

    // ----------------------------------------------------------------
    // Clock generation
    // ----------------------------------------------------------------
    logic clk = 0;
    always #5 clk = ~clk;

    // ----------------------------------------------------------------
    // CRC-32 serial instance (reflected, as per Ethernet/ZIP standard)
    // ----------------------------------------------------------------
    logic        rst_32;
    logic        din_32;
    logic        dv_32;
    logic [31:0] crc32_out;

    crc_serial #(
        .WIDTH      (32),
        .POLYNOMIAL (crc_pkg::CRC32_POLY),
        .INIT       (crc_pkg::CRC32_INIT),
        .FINAL_XOR  (crc_pkg::CRC32_FINAL_XOR),
        .REFLECT    (crc_pkg::CRC32_REFLECT)
    ) u_crc32 (
        .clk        (clk),
        .rst        (rst_32),
        .data_in    (din_32),
        .data_valid (dv_32),
        .crc_out    (crc32_out)
    );

    // ----------------------------------------------------------------
    // CRC-8 serial instance (non-reflected)
    // ----------------------------------------------------------------
    logic       rst_8;
    logic       din_8;
    logic       dv_8;
    logic [7:0] crc8_out;

    crc_serial #(
        .WIDTH      (8),
        .POLYNOMIAL (crc_pkg::CRC8_POLY),
        .INIT       (crc_pkg::CRC8_INIT),
        .FINAL_XOR  (crc_pkg::CRC8_FINAL_XOR),
        .REFLECT    (crc_pkg::CRC8_REFLECT)
    ) u_crc8 (
        .clk        (clk),
        .rst        (rst_8),
        .data_in    (din_8),
        .data_valid (dv_8),
        .crc_out    (crc8_out)
    );

    // ----------------------------------------------------------------
    // CRC-16 serial instance (non-reflected)
    // ----------------------------------------------------------------
    logic        rst_16;
    logic        din_16;
    logic        dv_16;
    logic [15:0] crc16_out;

    crc_serial #(
        .WIDTH      (16),
        .POLYNOMIAL (crc_pkg::CRC16_CCITT_POLY),
        .INIT       (crc_pkg::CRC16_INIT),
        .FINAL_XOR  (crc_pkg::CRC16_CCITT_FINAL_XOR),
        .REFLECT    (crc_pkg::CRC16_CCITT_REFLECT)
    ) u_crc16 (
        .clk        (clk),
        .rst        (rst_16),
        .data_in    (din_16),
        .data_valid (dv_16),
        .crc_out    (crc16_out)
    );

    // ----------------------------------------------------------------
    // Test data: ASCII "123456789"
    // ----------------------------------------------------------------
    logic [7:0] test_data [0:8];
    initial begin
        test_data[0] = 8'h31; // '1'
        test_data[1] = 8'h32; // '2'
        test_data[2] = 8'h33; // '3'
        test_data[3] = 8'h34; // '4'
        test_data[4] = 8'h35; // '5'
        test_data[5] = 8'h36; // '6'
        test_data[6] = 8'h37; // '7'
        test_data[7] = 8'h38; // '8'
        test_data[8] = 8'h39; // '9'
    end

    // ----------------------------------------------------------------
    // Task: feed one byte bit-serial MSB first (for non-reflected CRC)
    // ----------------------------------------------------------------
    task automatic feed_byte_msb_8(input logic [7:0] byte_val);
        for (int i = 7; i >= 0; i--) begin
            @(posedge clk);
            din_8 <= byte_val[i];
            dv_8  <= 1'b1;
        end
        @(posedge clk);
        dv_8 <= 1'b0;
    endtask

    task automatic feed_byte_msb_16(input logic [7:0] byte_val);
        for (int i = 7; i >= 0; i--) begin
            @(posedge clk);
            din_16 <= byte_val[i];
            dv_16  <= 1'b1;
        end
        @(posedge clk);
        dv_16 <= 1'b0;
    endtask

    // ----------------------------------------------------------------
    // Task: feed one byte bit-serial LSB first (for reflected CRC-32)
    // ----------------------------------------------------------------
    task automatic feed_byte_lsb_32(input logic [7:0] byte_val);
        for (int i = 0; i < 8; i++) begin
            @(posedge clk);
            din_32 <= byte_val[i];
            dv_32  <= 1'b1;
        end
        @(posedge clk);
        dv_32 <= 1'b0;
    endtask

    // ----------------------------------------------------------------
    // Main test
    // ----------------------------------------------------------------
    initial begin
        $dumpfile("tb_crc_serial.vcd");
        $dumpvars(0, tb_crc_serial);

        $display("=== CRC Serial Testbench ===");

        // ---- Test 1: CRC-32 of "123456789" (reflected) ----
        rst_32 = 1; din_32 = 0; dv_32 = 0;
        @(posedge clk); @(posedge clk);
        rst_32 = 0;
        @(posedge clk);

        for (int b = 0; b < 9; b++)
            feed_byte_lsb_32(test_data[b]);

        @(posedge clk);
        check("CRC-32 of '123456789'", crc32_out, crc_pkg::CRC32_CHECK);

        // ---- Test 2: Reset clears CRC ----
        rst_32 = 1;
        @(posedge clk); @(posedge clk);
        rst_32 = 0;
        @(posedge clk);
        // After reset, crc_out = INIT ^ FINAL_XOR = FFFFFFFF ^ FFFFFFFF = 0
        check("CRC-32 reset value", crc32_out, crc_pkg::CRC32_INIT ^ crc_pkg::CRC32_FINAL_XOR);

        // ---- Test 3: CRC-8 of "123456789" ----
        rst_8 = 1; din_8 = 0; dv_8 = 0;
        @(posedge clk); @(posedge clk);
        rst_8 = 0;
        @(posedge clk);

        for (int b = 0; b < 9; b++)
            feed_byte_msb_8(test_data[b]);

        @(posedge clk);
        check("CRC-8 of '123456789'", {24'h0, crc8_out}, {24'h0, crc_pkg::CRC8_CHECK});

        // ---- Test 4: CRC-16 of "123456789" ----
        rst_16 = 1; din_16 = 0; dv_16 = 0;
        @(posedge clk); @(posedge clk);
        rst_16 = 0;
        @(posedge clk);

        for (int b = 0; b < 9; b++)
            feed_byte_msb_16(test_data[b]);

        @(posedge clk);
        check("CRC-16 CCITT of '123456789'", {16'h0, crc16_out}, {16'h0, crc_pkg::CRC16_CCITT_CHECK});

        // ---- Test 5: CRC-32 of single zero byte ----
        rst_32 = 1;
        @(posedge clk); @(posedge clk);
        rst_32 = 0;
        @(posedge clk);
        feed_byte_lsb_32(8'h00);
        @(posedge clk);
        // Verify it produces a deterministic, non-trivial result
        total_tests++;
        if (crc32_out !== 32'h0 && crc32_out !== 32'hFFFFFFFF) begin
            pass_count++;
            $display("[PASS] CRC-32 of 0x00 produces non-trivial result: %h", crc32_out);
        end else begin
            fail_count++;
            $display("[FAIL] CRC-32 of 0x00 unexpected result: %h", crc32_out);
        end

        // ---- Summary ----
        $display("");
        $display("Tests: %0d | Pass: %0d | Fail: %0d", total_tests, pass_count, fail_count);
        $finish;
    end

endmodule

`default_nettype wire
