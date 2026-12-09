#!/usr/bin/env python3
"""Writes the probe fixture PNGs: poster.png, preview.png, strip.png (3 frames)."""
import os
import struct
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))


def chunk(kind, data):
    body = kind + data
    return struct.pack(">I", len(data)) + body + struct.pack(">I", zlib.crc32(body) & 0xFFFFFFFF)


def write_png(name, width, height, pixel):
    raw = b"".join(
        b"\x00" + b"".join(struct.pack("BBB", *pixel(x, y)) for x in range(width)) for y in range(height)
    )
    data = (
        b"\x89PNG\r\n\x1a\n"
        + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0))
        + chunk(b"IDAT", zlib.compress(raw))
        + chunk(b"IEND", b"")
    )
    with open(os.path.join(HERE, name), "wb") as handle:
        handle.write(data)
    print(name, len(data))


def main():
    write_png("poster.png", 64, 64, lambda x, y: (x * 4, y * 4, 10))
    write_png("preview.png", 64, 64, lambda x, y: (200, x * 4, y * 4))
    write_png("strip.png", 192, 64, lambda x, y: (x % 64 * 4, (x // 64) * 90 + 20, y * 4))


if __name__ == "__main__":
    main()
