# make_test_bmps.py - make tiny BMP files for testing menu choice 3 (S2.1)
# Run from the repo root:   py tools\make_test_bmps.py
# The files go into the "testdata" folder.
#
# Good files (24-bit, bottom-up, uncompressed), height 3:
#   w1.bmp  w5.bmp  w7.bmp  w8.bmp   and big.bmp (64 x 48)
# Bad files:
#   not_bm.bmp      starts with "BX"                -> error 2
#   bits8.bmp       8 bits per pixel                -> error 3
#   compressed.bmp  compression = 1                 -> error 3
#   topdown.bmp     negative height                 -> error 3
#   truncated.bmp   last pixel byte cut off         -> error 2

import os
import struct

OUT_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "testdata")


def make_bmp(width, height, bits=24, compression=0, magic=b"BM", cut=0):
    """Return the bytes of a BMP file. height < 0 means top-down."""
    stride = (width * 3 + 3) & 0xFFFFFFFC      # same formula as GetStride
    rows = abs(height)
    image_size = stride * rows
    off_bits = 14 + 40                           # file header + info header

    # pixel bytes: a simple pattern, padding bytes stay 0
    pixels = bytearray(image_size)
    for row in range(rows):
        for col in range(width * 3):
            pixels[row * stride + col] = (row * 31 + col * 7) & 0xFF

    file_size = off_bits + image_size
    file_header = struct.pack("<2sIHHI", magic, file_size, 0, 0, off_bits)
    info_header = struct.pack("<IiiHHIIiiII",
                              40,           # info header size
                              width, height,
                              1,            # planes
                              bits,         # bits per pixel
                              compression,
                              image_size,
                              2835, 2835,   # 72 dpi
                              0, 0)
    data = file_header + info_header + bytes(pixels)
    if cut > 0:
        data = data[:-cut]
    return data


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    files = {
        "w1.bmp": make_bmp(1, 3),
        "w5.bmp": make_bmp(5, 3),
        "w7.bmp": make_bmp(7, 3),
        "w8.bmp": make_bmp(8, 3),
        "big.bmp": make_bmp(64, 48),
        "not_bm.bmp": make_bmp(5, 3, magic=b"BX"),
        "bits8.bmp": make_bmp(5, 3, bits=8),
        "compressed.bmp": make_bmp(5, 3, compression=1),
        "topdown.bmp": make_bmp(5, -3),
        "truncated.bmp": make_bmp(5, 3, cut=1),
    }
    for name, data in files.items():
        with open(os.path.join(OUT_DIR, name), "wb") as f:
            f.write(data)
        print(f"{name:16s} {len(data):5d} bytes")


if __name__ == "__main__":
    main()
