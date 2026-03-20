// Brendan Lynskey 2025
`default_nettype none

module crc_parallel_table #(
    parameter CRC_WIDTH  = 32,
    parameter [CRC_WIDTH-1:0] POLYNOMIAL = 32'h04C11DB7,
    parameter [CRC_WIDTH-1:0] INIT       = {CRC_WIDTH{1'b1}},
    parameter [CRC_WIDTH-1:0] FINAL_XOR  = {CRC_WIDTH{1'b0}},
    parameter REFLECT    = 0,
    parameter DATA_WIDTH = 8
)(
    input  logic                  clk,
    input  logic                  rst,
    input  logic [DATA_WIDTH-1:0] data_in,
    input  logic                  data_valid,
    output logic [CRC_WIDTH-1:0]  crc_out
);

    // Reflect a CRC_WIDTH-bit value
    function automatic [CRC_WIDTH-1:0] reflect_crc;
        input [CRC_WIDTH-1:0] val;
        integer i;
        begin
            for (i = 0; i < CRC_WIDTH; i = i + 1)
                reflect_crc[i] = val[CRC_WIDTH-1-i];
        end
    endfunction

    // Generate crc_tbl entry for normal mode: process byte MSB-first
    function automatic [CRC_WIDTH-1:0] crc_byte_normal;
        input [DATA_WIDTH-1:0] byte_val;
        reg [CRC_WIDTH-1:0] crc_tmp;
        reg                  feedback;
        integer i;
        begin
            crc_tmp = {CRC_WIDTH{1'b0}};
            crc_tmp[CRC_WIDTH-1 -: DATA_WIDTH] = byte_val;
            for (i = 0; i < DATA_WIDTH; i = i + 1) begin
                feedback = crc_tmp[CRC_WIDTH-1];
                crc_tmp  = {crc_tmp[CRC_WIDTH-2:0], 1'b0};
                if (feedback)
                    crc_tmp = crc_tmp ^ POLYNOMIAL;
            end
            crc_byte_normal = crc_tmp;
        end
    endfunction

    // Generate crc_tbl entry for reflected mode: process byte LSB-first
    function automatic [CRC_WIDTH-1:0] crc_byte_reflected;
        input [DATA_WIDTH-1:0] byte_val;
        reg [CRC_WIDTH-1:0] crc_tmp;
        reg [CRC_WIDTH-1:0] rpoly;
        reg                  feedback;
        integer i;
        begin
            rpoly = reflect_crc(POLYNOMIAL);
            crc_tmp = {{(CRC_WIDTH-DATA_WIDTH){1'b0}}, byte_val};
            for (i = 0; i < DATA_WIDTH; i = i + 1) begin
                feedback = crc_tmp[0];
                crc_tmp  = {1'b0, crc_tmp[CRC_WIDTH-1:1]};
                if (feedback)
                    crc_tmp = crc_tmp ^ rpoly;
            end
            crc_byte_reflected = crc_tmp;
        end
    endfunction

    reg [CRC_WIDTH-1:0] crc_tbl [0:255];
    logic [CRC_WIDTH-1:0] crc_reg;

    // Build the crc_tbl at initialisation
    integer ti;
    initial begin
        for (ti = 0; ti < 256; ti = ti + 1) begin
            if (REFLECT)
                crc_tbl[ti] = crc_byte_reflected(ti[DATA_WIDTH-1:0]);
            else
                crc_tbl[ti] = crc_byte_normal(ti[DATA_WIDTH-1:0]);
        end
    end

    assign crc_out = crc_reg ^ FINAL_XOR;

    // Compute the crc_tbl index and next CRC value
    logic [CRC_WIDTH-1:0] crc_next;
    logic [DATA_WIDTH-1:0] tbl_index;

    generate
        if (REFLECT) begin : gen_reflected
            assign tbl_index = crc_reg[DATA_WIDTH-1:0] ^ data_in;
            assign crc_next  = {{DATA_WIDTH{1'b0}}, crc_reg[CRC_WIDTH-1:DATA_WIDTH]}
                               ^ crc_tbl[tbl_index];
        end else begin : gen_normal
            assign tbl_index = crc_reg[CRC_WIDTH-1 -: DATA_WIDTH] ^ data_in;
            assign crc_next  = {crc_reg[CRC_WIDTH-DATA_WIDTH-1:0], {DATA_WIDTH{1'b0}}}
                               ^ crc_tbl[tbl_index];
        end
    endgenerate

    always_ff @(posedge clk) begin
        if (rst)
            crc_reg <= INIT;
        else if (data_valid)
            crc_reg <= crc_next;
    end

endmodule

`default_nettype wire
