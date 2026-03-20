// Brendan Lynskey 2025
`default_nettype none

package crc_pkg;
    // Standard CRC polynomials (normal representation, MSB is implicit x^n term)
    // Polynomial notation: the value excludes the leading x^n term

    // CRC-8: x^8 + x^2 + x + 1
    localparam logic [7:0]  CRC8_POLY       = 8'h07;

    // CRC-16-CCITT: x^16 + x^12 + x^5 + 1
    localparam logic [15:0] CRC16_CCITT_POLY = 16'h1021;

    // CRC-32 (Ethernet/ZIP): x^32 + x^26 + x^23 + x^22 + x^16 + x^12 + x^11
    //   + x^10 + x^8 + x^7 + x^5 + x^4 + x^2 + x + 1
    localparam logic [31:0] CRC32_POLY      = 32'h04C11DB7;

    // CRC-32C (Castagnoli/iSCSI): x^32 + x^28 + x^27 + x^26 + x^25 + x^23
    //   + x^22 + x^20 + x^19 + x^18 + x^14 + x^13 + x^11 + x^10 + x^9
    //   + x^8 + x^6 + 1
    localparam logic [31:0] CRC32C_POLY     = 32'h1EDC6F41;

    // Initial values
    localparam logic [7:0]  CRC8_INIT       = 8'h00;
    localparam logic [15:0] CRC16_INIT      = 16'hFFFF;
    localparam logic [31:0] CRC32_INIT      = 32'hFFFFFFFF;

    // Final XOR values
    localparam logic [7:0]  CRC8_FINAL_XOR       = 8'h00;
    localparam logic [15:0] CRC16_CCITT_FINAL_XOR = 16'h0000;
    localparam logic [31:0] CRC32_FINAL_XOR      = 32'hFFFFFFFF;

    // Reflection settings
    // CRC-8: no reflection
    // CRC-16/CCITT-FALSE: no reflection
    // CRC-32 (Ethernet): reflect input and output
    localparam bit CRC8_REFLECT       = 0;
    localparam bit CRC16_CCITT_REFLECT = 0;
    localparam bit CRC32_REFLECT      = 1;

    // Known check values: CRC of ASCII "123456789" (0x31..0x39)
    localparam logic [7:0]  CRC8_CHECK        = 8'hF4;
    localparam logic [15:0] CRC16_CCITT_CHECK = 16'h29B1;  // CRC-16/CCITT-FALSE
    localparam logic [31:0] CRC32_CHECK       = 32'hCBF43926;
endpackage
