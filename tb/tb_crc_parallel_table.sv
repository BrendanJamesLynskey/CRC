// Brendan Lynskey 2025
`default_nettype none

module tb_crc_parallel_table;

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
    // CRC-32 table-based instance (reflected)
    // ----------------------------------------------------------------
    logic        rst;
    logic [7:0]  data_in;
    logic        data_valid;
    logic [31:0] crc_out;

    crc_parallel_table #(
        .CRC_WIDTH  (32),
        .POLYNOMIAL (crc_pkg::CRC32_POLY),
        .INIT       (crc_pkg::CRC32_INIT),
        .FINAL_XOR  (crc_pkg::CRC32_FINAL_XOR),
        .REFLECT    (crc_pkg::CRC32_REFLECT),
        .DATA_WIDTH (8)
    ) u_crc32_table (
        .clk        (clk),
        .rst        (rst),
        .data_in    (data_in),
        .data_valid (data_valid),
        .crc_out    (crc_out)
    );

    // ----------------------------------------------------------------
    // Serial reference instance (for cross-check)
    // ----------------------------------------------------------------
    logic        ref_rst;
    logic        ref_din;
    logic        ref_dv;
    logic [31:0] ref_crc;

    crc_serial #(
        .WIDTH      (32),
        .POLYNOMIAL (crc_pkg::CRC32_POLY),
        .INIT       (crc_pkg::CRC32_INIT),
        .FINAL_XOR  (crc_pkg::CRC32_FINAL_XOR),
        .REFLECT    (crc_pkg::CRC32_REFLECT)
    ) u_crc32_ref (
        .clk        (clk),
        .rst        (ref_rst),
        .data_in    (ref_din),
        .data_valid (ref_dv),
        .crc_out    (ref_crc)
    );

    // ----------------------------------------------------------------
    // Test data: ASCII "123456789"
    // ----------------------------------------------------------------
    logic [7:0] test_data [0:8];
    initial begin
        test_data[0] = 8'h31;
        test_data[1] = 8'h32;
        test_data[2] = 8'h33;
        test_data[3] = 8'h34;
        test_data[4] = 8'h35;
        test_data[5] = 8'h36;
        test_data[6] = 8'h37;
        test_data[7] = 8'h38;
        test_data[8] = 8'h39;
    end

    // ----------------------------------------------------------------
    // Task: feed byte to serial reference LSB first (reflected CRC-32)
    // ----------------------------------------------------------------
    task automatic feed_ref_byte(input logic [7:0] byte_val);
        for (int i = 0; i < 8; i++) begin
            @(posedge clk);
            ref_din <= byte_val[i];
            ref_dv  <= 1'b1;
        end
        @(posedge clk);
        ref_dv <= 1'b0;
    endtask

    // ----------------------------------------------------------------
    // Main test
    // ----------------------------------------------------------------
    initial begin
        $dumpfile("tb_crc_parallel_table.vcd");
        $dumpvars(0, tb_crc_parallel_table);

        $display("=== CRC Parallel Table Testbench ===");

        // ---- Test 1: CRC-32 of "123456789" ----
        rst = 1; data_in = 0; data_valid = 0;
        ref_rst = 1; ref_din = 0; ref_dv = 0;
        @(posedge clk); @(posedge clk);
        rst = 0; ref_rst = 0;
        @(posedge clk);

        for (int b = 0; b < 9; b++) begin
            @(posedge clk);
            data_in    <= test_data[b];
            data_valid <= 1'b1;
        end
        @(posedge clk);
        data_valid <= 1'b0;
        @(posedge clk);

        check("CRC-32 table of '123456789'", crc_out, crc_pkg::CRC32_CHECK);

        // Also compute serial reference
        for (int b = 0; b < 9; b++)
            feed_ref_byte(test_data[b]);
        @(posedge clk);

        // ---- Test 2: Cross-check against serial ----
        check("Table vs serial cross-check", crc_out, ref_crc);

        // ---- Test 3: Reset clears CRC ----
        rst = 1;
        @(posedge clk); @(posedge clk);
        rst = 0;
        @(posedge clk);
        check("CRC-32 table reset value", crc_out, crc_pkg::CRC32_INIT ^ crc_pkg::CRC32_FINAL_XOR);

        // ---- Test 4: Single byte 0x00 ----
        @(posedge clk);
        data_in    <= 8'h00;
        data_valid <= 1'b1;
        @(posedge clk);
        data_valid <= 1'b0;
        @(posedge clk);
        total_tests++;
        if (crc_out !== 32'h0 && crc_out !== 32'hFFFFFFFF) begin
            pass_count++;
            $display("[PASS] CRC-32 table of 0x00 produces non-trivial result: %h", crc_out);
        end else begin
            fail_count++;
            $display("[FAIL] CRC-32 table of 0x00 unexpected result: %h", crc_out);
        end

        // ---- Test 5: Single byte 0xFF ----
        rst = 1;
        @(posedge clk); @(posedge clk);
        rst = 0;
        @(posedge clk);
        @(posedge clk);
        data_in    <= 8'hFF;
        data_valid <= 1'b1;
        @(posedge clk);
        data_valid <= 1'b0;
        @(posedge clk);
        total_tests++;
        if (crc_out !== 32'h0 && crc_out !== 32'hFFFFFFFF) begin
            pass_count++;
            $display("[PASS] CRC-32 table of 0xFF produces non-trivial result: %h", crc_out);
        end else begin
            fail_count++;
            $display("[FAIL] CRC-32 table of 0xFF unexpected result: %h", crc_out);
        end

        // ---- Summary ----
        $display("");
        $display("Tests: %0d | Pass: %0d | Fail: %0d", total_tests, pass_count, fail_count);
        $finish;
    end

endmodule

`default_nettype wire
