#!/usr/bin/env python3
"""Writes the probe fixtures: preview.png and the animated preview.gif / preview-slow.gif (3 frames).

The GIFs share one pattern: 16px bands on both axes, green channel per frame, so
consecutive frames differ a lot. preview.gif delays 100 ms per frame, preview-slow.gif 1000 ms.
"""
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


def lzw_encode(indices, min_code_size):
    clear = 1 << min_code_size
    eoi = clear + 1
    out = bytearray()
    bit_buffer = 0
    bit_count = 0
    code_size = min_code_size + 1

    def emit(code):
        nonlocal bit_buffer, bit_count
        bit_buffer |= code << bit_count
        bit_count += code_size
        while bit_count >= 8:
            out.append(bit_buffer & 0xFF)
            bit_buffer >>= 8
            bit_count -= 8

    def reset_table():
        return {bytes([i]): i for i in range(clear)}

    table = reset_table()
    next_code = eoi + 1
    emit(clear)
    buf = bytes([indices[0]])
    for index in indices[1:]:
        combined = buf + bytes([index])
        if combined in table:
            buf = combined
            continue
        emit(table[buf])
        table[combined] = next_code
        next_code += 1
        if next_code > (1 << code_size) and code_size < 12:
            code_size += 1
        buf = bytes([index])
        if next_code == 4096:
            emit(clear)
            table = reset_table()
            next_code = eoi + 1
            code_size = min_code_size + 1
    emit(table[buf])
    emit(eoi)
    if bit_count:
        out.append(bit_buffer & 0xFF)
    return bytes(out)


def write_gif(name, frames, delay_cs):
    width = height = 64
    palette = []
    for frame in frames:
        for color in frame:
            if color not in palette:
                palette.append(color)
    palette_size = 2
    while palette_size < len(palette):
        palette_size *= 2
    min_code_size = max(2, palette_size.bit_length() - 1)
    packed = 0x80 | ((min_code_size - 1) << 4) | (palette_size.bit_length() - 2)
    out = bytearray(b"GIF89a") + struct.pack("<HHBBB", width, height, packed, 0, 0)
    for color in palette:
        out += bytes(color)
    out += b"\x00\x00\x00" * (palette_size - len(palette))
    out += b"\x21\xff\x0bNETSCAPE2.0\x03\x01\x00\x00\x00"
    index_of = {color: i for i, color in enumerate(palette)}
    for frame in frames:
        indices = [index_of[color] for color in frame]
        out += b"\x21\xf9\x04\x00" + struct.pack("<H", delay_cs) + b"\x00\x00"
        out += b"\x2c" + struct.pack("<HHHHB", 0, 0, width, height, 0)
        data = lzw_encode(indices, min_code_size)
        out += bytes([min_code_size])
        for start in range(0, len(data), 255):
            block = data[start:start + 255]
            out += bytes([len(block)]) + block
        out += b"\x00"
    out += b"\x3b"
    with open(os.path.join(HERE, name), "wb") as handle:
        handle.write(out)
    print(name, len(out))


def gif_frames():
    frames = []
    for frame in range(3):
        pixels = []
        for y in range(64):
            for x in range(64):
                pixels.append(((x // 16) * 85, frame * 85 + 10, (y // 16) * 85))
        frames.append(pixels)
    return frames


def main():
    write_png("preview.png", 64, 64, lambda x, y: (200, x * 4, y * 4))
    frames = gif_frames()
    write_gif("preview.gif", frames, 10)
    write_gif("preview-slow.gif", frames, 100)


if __name__ == "__main__":
    main()
