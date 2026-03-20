// Brendan Lynskey 2025
`default_nettype none

module crc_serial #(
    parameter WIDTH = 32,
    parameter logic [WIDTH-1:0] POLYNOMIAL = 32'h04C11DB7,
    parameter logic [WIDTH-1:0] INIT       = {WIDTH{1'b1}},
    parameter logic [WIDTH-1:0] FINAL_XOR  = {WIDTH{1'b0}},
    parameter bit                REFLECT    = 0
)(
    input  logic             clk,
    input  logic             rst,
    input  logic             data_in,
    input  logic             data_valid,
    output logic [WIDTH-1:0] crc_out
);

    logic [WIDTH-1:0] crc_reg;
    logic             feedback;

    // For reflected CRC: shift right, feedback from LSB XOR data, XOR reflected poly
    // For normal CRC:    shift left, feedback from MSB XOR data, XOR normal poly

    // Reflect a WIDTH-bit value
    function automatic logic [WIDTH-1:0] reflect_bits(input logic [WIDTH-1:0] val);
        logic [WIDTH-1:0] result;
        for (int i = 0; i < WIDTH; i++)
            result[i] = val[WIDTH-1-i];
        return result;
    endfunction

    generate
        if (REFLECT) begin : gen_reflected
            // Reflected polynomial (pre-computed at elaboration)
            localparam logic [WIDTH-1:0] RPOLY = reflect_bits(POLYNOMIAL);

            assign feedback = crc_reg[0] ^ data_in;
            assign crc_out  = crc_reg ^ FINAL_XOR;

            always_ff @(posedge clk) begin
                if (rst) begin
                    crc_reg <= INIT;
                end else if (data_valid) begin
                    crc_reg <= {1'b0, crc_reg[WIDTH-1:1]}
                               ^ (feedback ? RPOLY : {WIDTH{1'b0}});
                end
            end
        end else begin : gen_normal
            assign feedback = crc_reg[WIDTH-1] ^ data_in;
            assign crc_out  = crc_reg ^ FINAL_XOR;

            always_ff @(posedge clk) begin
                if (rst) begin
                    crc_reg <= INIT;
                end else if (data_valid) begin
                    crc_reg <= {crc_reg[WIDTH-2:0], 1'b0}
                               ^ (feedback ? POLYNOMIAL : {WIDTH{1'b0}});
                end
            end
        end
    endgenerate

endmodule

`default_nettype wire
