# CRC — Cyclic Redundancy Checks

Synthesisable SystemVerilog implementations of CRC (Cyclic Redundancy Check) generators, supporting multiple standard polynomials and both serial and parallel computation architectures. Includes self-checking testbenches verified against known test vectors.

**Author**: Brendan Lynskey 2025

**Simulator**: Icarus Verilog (`iverilog -g2012`)

---

## Overview

This repository provides three CRC computation architectures, all parameterised to support arbitrary polynomial widths and values:

- **Bit-serial LFSR** — processes one bit per clock cycle using a linear feedback shift register
- **Byte-parallel lookup table** — processes 8 bits per clock using a precomputed 256-entry ROM
- **Byte-parallel XOR tree** — processes 8 bits per clock using combinational logic derived by unrolling the serial algorithm

A shared package (`crc_pkg`) defines standard polynomials, initial values, and known check values for CRC-8, CRC-16-CCITT, and CRC-32 (Ethernet).

## Background Theory

### What is a CRC and why it is used

A Cyclic Redundancy Check is an error-detecting code based on polynomial division. The sender computes a short fixed-length checksum (the CRC remainder) from the data payload and appends it to the message. The receiver performs the same division; if the remainder is non-zero, the data has been corrupted in transit.

CRCs are ubiquitous in digital systems because they offer strong detection of burst errors with minimal overhead. Common applications include:

- **Communications** — Ethernet frames, HDLC, CAN bus
- **Storage** — ZIP, gzip, PNG, SATA
- **Interconnects** — USB, PCIe, SATA, NVMe
- **Networking protocols** — TCP/IP (header checksums), iSCSI (CRC-32C)

### History

W. Wesley Peterson introduced CRCs in his 1961 paper *"Cyclic Codes for Error Detection"* published in the Proceedings of the IRE. The mathematical framework built on earlier work in algebraic coding theory and cyclic codes. CRC-32 was subsequently adopted for Ethernet (IEEE 802.3) in the early 1980s and has since become one of the most widely deployed error-detection mechanisms in computing. More recent standards such as iSCSI adopted the CRC-32C (Castagnoli) polynomial for its superior error-detection properties at certain data lengths.

### Mathematical basis

CRC computation is polynomial division over GF(2), the Galois field with two elements {0, 1}. In GF(2), addition and subtraction are both the XOR operation, and there is no carry propagation — this is what makes CRC hardware so efficient.

A data message is treated as the coefficients of a polynomial M(x). The CRC is computed as:

```
CRC = (M(x) * x^n) mod G(x)
```

where G(x) is the generator polynomial of degree n. The multiplication by x^n shifts the message left by n bits (appending n zeros), and the modulo operation produces the n-bit remainder.

For a deeper treatment of Galois field arithmetic and its hardware implementations, see the companion repository: [Galois Fields](https://github.com/BrendanJamesLynskey/Galois_Fields).

### The generator polynomial

The choice of generator polynomial determines the error-detection capability of the CRC. A good polynomial maximises the minimum Hamming distance for the expected data lengths, meaning it can detect:

- All single-bit errors
- All double-bit errors (if the polynomial has at least three terms)
- All odd numbers of bit errors (if the polynomial is divisible by (x + 1))
- All burst errors shorter than the CRC width

Standard polynomials implemented in this repository:

| Name | Polynomial | Hex (normal form) | Width |
|------|-----------|-------------------|-------|
| CRC-8 | x^8 + x^2 + x + 1 | `0x07` | 8 bits |
| CRC-16-CCITT | x^16 + x^12 + x^5 + 1 | `0x1021` | 16 bits |
| CRC-32 (Ethernet) | x^32 + x^26 + x^23 + ... + x + 1 | `0x04C11DB7` | 32 bits |
| CRC-32C (Castagnoli) | x^32 + x^28 + x^27 + ... + 1 | `0x1EDC6F41` | 32 bits |

The hex representation uses "normal form" (MSB-first), where the leading x^n term is implicit and not included in the value.

### How CRC detection works

At the transmitter:

1. Append n zero bits to the message (multiply by x^n)
2. Divide by the generator polynomial G(x) using XOR-based long division
3. The remainder is the CRC — append it to the original message

At the receiver:

1. Divide the received message (data + CRC) by G(x)
2. If the remainder is zero, no errors are detected
3. A non-zero remainder indicates corruption

### Common implementation pitfall: bit-order and byte-order reversal

A frequent source of errors in CRC implementations is confusion over the bit-order and byte-order of the CRC value. As Ross Williams observed in *A Painless Guide to CRC Error Detection Algorithms*, "about half the CRC implementations one runs into are reflected and the other half not." The CRC RevEng catalogue explicitly defines `RefIn` and `RefOut` parameters for every catalogued algorithm precisely because these are so commonly confused.

Typical mistakes include:

- Using the "forward" polynomial value (e.g., `0x04C11DB7`) with a right-shifting (reflected) algorithm, or the reversed polynomial (`0xEDB88320`) with a left-shifting algorithm
- Byte-swapping a multi-byte CRC value before transmission
- Reflecting the input data but not the output, or vice versa

**Why these mistakes often go undetected:** If both the transmitter and receiver consistently apply the same incorrect convention, the system appears to work correctly — valid messages produce matching CRCs, and corrupted messages produce mismatches. The error is invisible to end-to-end testing between two endpoints running the same code.

**Consequences for error detection:** Perhaps surprisingly, the impact on error detection depends on the nature of the mistake:

- **Byte-swapping or bit-reversing the CRC value** after correct computation is a bijective (one-to-one) transformation. Every distinct CRC maps to a unique swapped value, so the ability to distinguish corrupted from uncorrupted messages is fully preserved. All error classes — burst errors, random bit errors, odd-weight errors — are detected with the same probability.

- **Using the reciprocal polynomial** (i.e., reflecting the polynomial and processing data in the opposite bit order) preserves the Hamming distance properties of the code. A polynomial and its reciprocal generate codes where the undetectable error patterns are bit-reversals of each other — the number and weight distribution of undetectable errors is identical. Burst error detection is also preserved, since bit-reversal does not change burst length.

- **Inconsistently mixing reflection settings** — for example, reflecting the data bits but not the polynomial, or vice versa — can degrade detection. The polynomial's algebraic properties (Hamming distance, factor structure) were chosen assuming a consistent bit ordering between data and polynomial. Violating this can spread burst errors across non-contiguous bit positions, potentially exceeding the polynomial's detection capability.

**The real cost is interoperability.** A CRC implementation that uses the "wrong" reflection or byte order will fail to validate messages from any conforming implementation of the same standard. This makes the system fragile: it works in isolation but breaks when interfacing with third-party hardware, protocol stacks, or diagnostic tools. The Modbus RTU protocol provides a well-known example — it transmits the CRC low byte first (little-endian), opposite to all other Modbus data fields (big-endian), a source of persistent developer confusion.

**A subtle secondary issue:** The common receiver-side optimisation of dividing the entire received message (data + CRC) by G(x) and checking for a zero remainder relies on the CRC bits arriving in the correct order relative to the polynomial. If the CRC value has been byte-swapped, this "check for zero" method yields a non-zero (but constant) remainder for valid messages. The receiver must then compare against that constant rather than against zero, or compare CRC values directly.

### Bit-serial vs parallel computation

The simplest CRC implementation uses a Linear Feedback Shift Register (LFSR) that processes one bit per clock cycle. The LFSR taps correspond to the non-zero coefficients of the generator polynomial. For related LFSR implementations, see [LFSR](https://github.com/BrendanJamesLynskey/LFSR).

For high-throughput applications, the serial algorithm can be unrolled to process multiple bits per clock:

- **Lookup table (ROM)**: Precompute the CRC contribution of every possible input byte. Each clock cycle, index the table with the XOR of the input byte and the CRC register MSByte, then combine with the shifted CRC register. This trades memory (256 entries x CRC width) for throughput.

- **XOR tree (combinational)**: Algebraically unroll the LFSR equations N times to derive a set of XOR equations that compute the next CRC state from the current state and N input bits in a single clock cycle. No memory is required, but the combinational depth grows with the data width.

Both parallel approaches produce identical results to the serial implementation — they are mathematically equivalent transformations.

## Implementations

| File | Description | Throughput | Resources |
|------|-------------|------------|-----------|
| `crc_serial.sv` | Bit-serial LFSR-based CRC | 1 bit/cycle | Minimal — WIDTH flip-flops + XOR gates |
| `crc_parallel_table.sv` | Byte-parallel with lookup table ROM | 8 bits/cycle | 256-entry ROM + shift/XOR logic |
| `crc_parallel_xor.sv` | Byte-parallel with combinational XOR tree | 8 bits/cycle | XOR gate network, no memory |
| `crc_reference.sv` | Golden reference model (bit-serial) | 1 bit/cycle | Minimal — for testbench verification |
| `crc_pkg.sv` | Package with standard polynomials and check values | — | — |

All RTL modules are parameterised by polynomial width, polynomial value, initial CRC value, final XOR mask, and reflection mode. The `REFLECT` parameter enables the reflected (LSB-first) algorithm used by CRC-32/Ethernet, while `FINAL_XOR` applies a post-computation XOR mask to the output. The parallel modules also accept a configurable data width.

## Testbenches

| File | Tests |
|------|-------|
| `tb_crc_serial.sv` | CRC-32, CRC-16, and CRC-8 of "123456789" against known check values; reset functionality |
| `tb_crc_parallel_table.sv` | CRC-32 of "123456789"; cross-check against serial reference; reset; single-byte patterns |
| `tb_crc_parallel_xor.sv` | CRC-32 of "123456789"; cross-check against both serial and table implementations; reset; recompute after reset |

All testbenches use the standard test vector: the ASCII string "123456789" (bytes `0x31` through `0x39`), which has the well-known CRC-32 value `0xCBF43926`.

## How to Run

All simulations use Icarus Verilog with SystemVerilog support (`-g2012`).

### Using the Makefile

```bash
cd sim

# Run all testbenches
make all

# Run individual testbenches
make serial
make parallel_table
make parallel_xor

# Clean build artifacts
make clean
```

### Using the run script

```bash
cd sim
./run.sh
```

### Manual compilation

```bash
# Serial CRC
iverilog -g2012 -Wall -o tb_serial.vvp rtl/crc_pkg.sv rtl/crc_serial.sv tb/tb_crc_serial.sv
vvp tb_serial.vvp

# Parallel table CRC
iverilog -g2012 -Wall -o tb_parallel_table.vvp rtl/crc_pkg.sv rtl/crc_serial.sv rtl/crc_parallel_table.sv tb/tb_crc_parallel_table.sv
vvp tb_parallel_table.vvp

# Parallel XOR CRC
iverilog -g2012 -Wall -o tb_parallel_xor.vvp rtl/crc_pkg.sv rtl/crc_serial.sv rtl/crc_parallel_table.sv rtl/crc_parallel_xor.sv tb/tb_crc_parallel_xor.sv
vvp tb_parallel_xor.vvp
```

## Synthesis Results

Target: Xilinx Artix-7 (xc7a35tcpg236-1) | Tool: Vivado 2025.2 | CRC-32 (polynomial `0x04C11DB7`), 8-bit data path

| Module | LUTs | FFs | BRAM | DSP | Fmax (MHz) |
| --- | --- | --- | --- | --- | --- |
| crc_serial | 7 | 64 | 0 | 0 | 383.1 |
| crc_parallel_table | 34 | 53 | 0 | 0 | 276.6 |
| crc_parallel_xor | 34 | 51 | 0 | 0 | 255.3 |

*Post-route timing from Vivado batch synthesis. Clock constraint: 125 MHz (8.0 ns). Fmax = 1000 / (period − WNS).*

---

## References

- W. W. Peterson, "Cyclic Codes for Error Detection," *Proceedings of the IRE*, vol. 49, no. 1, pp. 228-235, January 1961.
- IEEE Std 802.3 — Ethernet CRC-32 specification.
- P. Koopman and T. Chakravarty, "Cyclic Redundancy Code (CRC) Polynomial Selection for Embedded Networks," *Proceedings of the International Conference on Dependable Systems and Networks (DSN)*, 2004.
- [A Painless Guide to CRC Error Detection Algorithms](http://www.ross.net/crc/download/crc_v3.txt) — Ross Williams, 1993.
- [CRC RevEng Catalogue](https://reveng.sourceforge.io/crc-catalogue/) — comprehensive catalogue of CRC algorithm parameterisations, including RefIn/RefOut settings.
- [Understanding CRC](https://www.sunshine2k.de/articles/coding/crc/understanding_crc.html) — detailed treatment of reflected vs. unreflected implementations and reciprocal polynomial equivalence.
- [Galois Fields](https://github.com/BrendanJamesLynskey/Galois_Fields) — companion repository on GF(2) arithmetic and hardware.
- [LFSR](https://github.com/BrendanJamesLynskey/LFSR) — companion repository on Linear Feedback Shift Registers.
