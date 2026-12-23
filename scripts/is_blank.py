"""Exits 0 if a BMP screenshot is one flat colour below the status bar: the app hasn't drawn anything yet."""
import struct
import sys

data = open(sys.argv[1], "rb").read()
start, = struct.unpack_from("<I", data, 10)
width, height = struct.unpack_from("<ii", data, 18)
size = struct.unpack_from("<H", data, 28)[0] // 8
stride = (width * size + 3) // 4 * 4
rows = abs(height)
# The middle 70%: no status bar, no home indicator. Every fourth row is enough.
first = data[start + stride * (rows // 2):][:size]
flat = first * width
blank = all(
    data[start + stride * y:][:width * size] == flat
    for y in range(int(rows * 0.15), int(rows * 0.85), 4)
)
sys.exit(0 if blank else 1)
