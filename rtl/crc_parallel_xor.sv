// Brendan Lynskey 2025
`default_nettype none

module crc_parallel_xor #(
    parameter CRC_WIDTH  = 32,
    parameter logic [CRC_WIDTH-1:0] POLYNOMIAL = 32'h04C11DB7,
    parameter logic [CRC_WIDTH-1:0] INIT       = {CRC_WIDTH{1'b1}},
    parameter logic [CRC_WIDTH-1:0] FINAL_XOR  = {CRC_WIDTH{1'b0}},
    parameter bit                    REFLECT    = 0,
    parameter DATA_WIDTH = 8
)(
    input  logic                  clk,
    input  logic                  rst,
    input  logic [DATA_WIDTH-1:0] data_in,
    input  logic                  data_valid,
    output logic [CRC_WIDTH-1:0]  crc_out
);

    // Reflect a CRC_WIDTH-bit value
    function automatic logic [CRC_WIDTH-1:0] reflect_crc(input logic [CRC_WIDTH-1:0] val);
        logic [CRC_WIDTH-1:0] result;
        for (int i = 0; i < CRC_WIDTH; i++)
            result[i] = val[CRC_WIDTH-1-i];
        return result;
    endfunction

    // Combinationally unroll the serial CRC computation DATA_WIDTH times (normal mode)
    function automatic logic [CRC_WIDTH-1:0] crc_next_normal(
        input logic [CRC_WIDTH-1:0]  crc_cur,
        input logic [DATA_WIDTH-1:0] data
    );
        logic [CRC_WIDTH-1:0] crc_tmp;
        logic                 feedback;
        crc_tmp = crc_cur;
        for (int i = DATA_WIDTH - 1; i >= 0; i--) begin
            feedback = crc_tmp[CRC_WIDTH-1] ^ data[i];
            crc_tmp  = {crc_tmp[CRC_WIDTH-2:0], 1'b0};
            if (feedback)
                crc_tmp = crc_tmp ^ POLYNOMIAL;
        end
        return crc_tmp;
    endfunction

    // Combinationally unroll the serial CRC computation DATA_WIDTH times (reflected mode)
    function automatic logic [CRC_WIDTH-1:0] crc_next_reflected(
        input logic [CRC_WIDTH-1:0]  crc_cur,
        input logic [DATA_WIDTH-1:0] data
    );
        logic [CRC_WIDTH-1:0] crc_tmp;
        logic [CRC_WIDTH-1:0] rpoly;
        logic                 feedback;
        rpoly = reflect_crc(POLYNOMIAL);
        crc_tmp = crc_cur;
        for (int i = 0; i < DATA_WIDTH; i++) begin
            feedback = crc_tmp[0] ^ data[i];
            crc_tmp  = {1'b0, crc_tmp[CRC_WIDTH-1:1]};
            if (feedback)
                crc_tmp = crc_tmp ^ rpoly;
        end
        return crc_tmp;
    endfunction

    logic [CRC_WIDTH-1:0] crc_reg;

    assign crc_out = crc_reg ^ FINAL_XOR;

    always_ff @(posedge clk) begin
        if (rst) begin
            crc_reg <= INIT;
        end else if (data_valid) begin
            if (REFLECT)
                crc_reg <= crc_next_reflected(crc_reg, data_in);
            else
                crc_reg <= crc_next_normal(crc_reg, data_in);
        end
    end

endmodule

`default_nettype wire
