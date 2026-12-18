import struct
import sys
import zlib


def paeth(a, b, c):
    p = a + b - c
    pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
    if pa <= pb and pa <= pc:
        return a
    if pb <= pc:
        return b
    return c


def read_png(path):
    data = open(path, "rb").read()
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        raise SystemExit(f"{path} is not a png")
    pos = 8
    width = height = bit = color = interlace = None
    idat = b""
    while pos + 8 <= len(data):
        length = struct.unpack(">I", data[pos : pos + 4])[0]
        kind = data[pos + 4 : pos + 8]
        chunk = data[pos + 8 : pos + 8 + length]
        pos += 12 + length
        if kind == b"IHDR":
            width, height, bit, color, _comp, _filt, interlace = struct.unpack(">IIBBBBB", chunk)
        elif kind == b"IDAT":
            idat += chunk
        elif kind == b"IEND":
            break
    if width is None:
        raise SystemExit(f"{path} has no IHDR")
    return width, height, bit, color, interlace, zlib.decompress(idat)


def pixels(path):
    width, height, bit, color, interlace, raw = read_png(path)
    if interlace:
        raise SystemExit(f"{path} is interlaced")
    if bit != 8 or color not in (2, 6):
        raise SystemExit(f"{path} is not 8-bit rgb or rgba")
    bpp = 3 if color == 2 else 4
    stride = width * bpp
    rows = []
    index = 0
    prev = bytearray(stride)
    for _y in range(height):
        filt = raw[index]
        index += 1
        row = bytearray(raw[index : index + stride])
        index += stride
        for x in range(stride):
            left = row[x - bpp] if x >= bpp else 0
            up = prev[x]
            up_left = prev[x - bpp] if x >= bpp else 0
            if filt == 0:
                pred = 0
            elif filt == 1:
                pred = left
            elif filt == 2:
                pred = up
            elif filt == 3:
                pred = (left + up) // 2
            elif filt == 4:
                pred = paeth(left, up, up_left)
            else:
                raise SystemExit(f"bad filter {filt}")
            row[x] = (row[x] + pred) & 255
        rows.append(bytes(row))
        prev = row
    return width, height, bpp, rows


def unique_samples(path):
    width, height, bpp, rows = pixels(path)
    colors = set()
    step_x = max(1, width // 40)
    step_y = max(1, height // 40)
    for y in range(0, height, step_y):
        row = rows[y]
        for x in range(0, width, step_x):
            i = x * bpp
            colors.add(tuple(row[i : i + 3]))
    return width, height, colors


def main():
    if len(sys.argv) < 3:
        raise SystemExit("usage: png_check.py WIDTH HEIGHT file.png [other.png]")
    expect_w = int(sys.argv[1])
    expect_h = int(sys.argv[2])
    first = None
    for path in sys.argv[3:]:
        width, height, colors = unique_samples(path)
        if width != expect_w or height != expect_h:
            raise SystemExit(f"{path} is {width}x{height}, expected {expect_w}x{expect_h}")
        if len(colors) < 2:
            raise SystemExit(f"{path} looks like a flat color")
        blob = open(path, "rb").read()
        if first is None:
            first = blob
        elif blob == first:
            raise SystemExit(f"{path} matches the previous png byte for byte")
        print(f"{path} {width}x{height} colors={len(colors)}")


if __name__ == "__main__":
    main()
