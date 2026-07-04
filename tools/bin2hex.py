#!/usr/bin/env python3
"""
bin2hex.py  – Convert a raw binary firmware file to a Verilog $readmemh-
              compatible hex file for use with soc_rom.v / Gowin FPGA.

Usage:
    python3 bin2hex.py  firmware.bin  firmware.hex

Output format:
    Each line contains one 32-bit word in hex (8 hex digits, no prefix),
    little-endian byte order (byte 0 = LSB), which is what $readmemh
    expects when reading into a 32-bit wide memory array.

    Example:
        00000093   <- 32'h0000_0093  (addi x1, x0, 0)
        00100113   <- etc.
"""

import sys
import struct


def bin_to_hex(inpath: str, outpath: str) -> None:
    with open(inpath, "rb") as f:
        data = f.read()

    # Pad to 4-byte boundary
    rem = len(data) % 4
    if rem:
        data += b"\x00" * (4 - rem)

    words = struct.unpack(f"<{len(data) // 4}I", data)

    with open(outpath, "w") as f:
        for w in words:
            f.write(f"{w:08x}\n")

    print(f"[bin2hex] {inpath} -> {outpath}  ({len(words)} words, {len(data)} bytes)")


if __name__ == "__main__":
    if len(sys.argv) != 3:
        print(f"Usage: {sys.argv[0]} input.bin output.hex", file=sys.stderr)
        sys.exit(1)
    bin_to_hex(sys.argv[1], sys.argv[2])
