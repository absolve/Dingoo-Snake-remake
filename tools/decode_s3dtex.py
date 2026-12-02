#!/usr/bin/env python3
"""
.s3dtex 贴图解码器（无第三方依赖，纯 Python 输出 PNG）

实测格式:
  header 16 bytes, little-endian
    u16 type     1 = 8bpp 索引色, 2 = 16bpp 直色
    u16 flags    0x0003 / 0x4003（bit14 常见于直色图，含义待验证）
    u32 width
    u32 height
    u32 key      color key，0xFFFFFFFF 表示未设置

  type 1: 之后紧跟 256 项调色板（每项 u16，RGB565），再是 width*height 个 u8 索引
  type 2: 之后是 width*height 个 u16，RGB565

  文件总长 = 16 + (w*h + 512) 或 16 + w*h*2
"""
import os
import struct
import sys
import zlib


def rgb565(c):
    r = (c >> 11) & 0x1F
    g = (c >> 5) & 0x3F
    b = c & 0x1F
    return (r * 255 // 31, g * 255 // 63, b * 255 // 31)


def write_png(path, w, h, rows):
    """rows: 每行是一串 RGB 三元组"""
    raw = b''.join(b'\x00' + bytes(v for px in row for v in px) for row in rows)

    def chunk(tag, payload):
        return (struct.pack('>I', len(payload)) + tag + payload +
                struct.pack('>I', zlib.crc32(tag + payload) & 0xFFFFFFFF))

    sig = b'\x89PNG\r\n\x1a\n'
    ihdr = struct.pack('>IIBBBBB', w, h, 8, 2, 0, 0, 0)
    with open(path, 'wb') as f:
        f.write(sig + chunk(b'IHDR', ihdr) + chunk(b'IDAT', zlib.compress(raw, 9)) +
                chunk(b'IEND', b''))


def decode(blob):
    t, flags, w, h, key = struct.unpack_from('<HHIII', blob, 0)
    if t == 1:
        pal = [rgb565(struct.unpack_from('<H', blob, 16 + 2 * i)[0]) for i in range(256)]
        data = blob[16 + 512:16 + 512 + w * h]
        rows = [[pal[data[y * w + x]] for x in range(w)] for y in range(h)]
    elif t == 2:
        data = blob[16:16 + w * h * 2]
        rows = []
        for y in range(h):
            row = []
            for x in range(w):
                c = struct.unpack_from('<H', data, (y * w + x) * 2)[0]
                row.append(rgb565(c))
            rows.append(row)
    else:
        raise ValueError(f'unknown type {t}')
    return w, h, rows


def main():
    src_dir, out_dir = sys.argv[1], sys.argv[2]
    os.makedirs(out_dir, exist_ok=True)
    n = bad = 0
    for name in sorted(os.listdir(src_dir)):
        if not name.lower().endswith('.s3dtex'):
            continue
        blob = open(os.path.join(src_dir, name), 'rb').read()
        try:
            w, h, rows = decode(blob)
        except Exception as e:
            print(f'  skip {name}: {e}')
            bad += 1
            continue
        write_png(os.path.join(out_dir, os.path.splitext(name)[0] + '.png'), w, h, rows)
        n += 1
    print(f'decoded {n} textures -> {out_dir} (failed {bad})')


if __name__ == '__main__':
    main()
