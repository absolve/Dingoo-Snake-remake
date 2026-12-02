#!/usr/bin/env python3
"""
.map 关卡导出：转为 JSON（便于在 Godot 里读）并渲染一张预览 PNG。

实测格式（22 行 × 20 列）:
  +0x00  4 字节头：u8 版本(0x04) / u8 主题? / u8 速度? / u8 0
  之后 22 行，每行 20 字节：
    第 0 列  左边框 0x07（首行 0x10，末行 0x0D）
    第 19 列 右边框 0x0E（首行 0x11，末行 0x09）
    中间 18 列 单元格值：0 空 / 1..3 道具 / 5 墙块 / 10、11 墙端帽
    末行整行为 0x05 墙
"""
import json
import os
import struct
import sys

W, H = 20, 22
COLORS = {
    0: (24, 24, 32), 1: (220, 80, 80), 2: (240, 200, 60), 3: (90, 200, 120),
    5: (110, 110, 140), 10: (150, 110, 80), 11: (150, 110, 80),
    7: (40, 40, 60), 14: (40, 40, 60), 15: (40, 40, 60), 16: (40, 40, 60),
    17: (40, 40, 60), 9: (40, 40, 60), 13: (40, 40, 60),
}
SCALE = 16


def write_png(path, w, h, rows):
    import zlib

    raw = b''.join(b'\x00' + bytes(v for px in row for v in px) for row in rows)

    def chunk(tag, payload):
        return (struct.pack('>I', len(payload)) + tag + payload +
                struct.pack('>I', zlib.crc32(tag + payload) & 0xFFFFFFFF))

    with open(path, 'wb') as f:
        f.write(b'\x89PNG\r\n\x1a\n')
        f.write(chunk(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, 2, 0, 0, 0)))
        f.write(chunk(b'IDAT', zlib.compress(raw, 9)))
        f.write(chunk(b'IEND', b''))


def export(path, json_dir, png_dir):
    data = open(path, 'rb').read()
    header = list(data[:4])
    grid = [list(data[4 + r * W:4 + (r + 1) * W]) for r in range(H)]
    name = os.path.splitext(os.path.basename(path))[0]
    obj = {'source': os.path.basename(path), 'width': W, 'height': H,
           'header': header, 'grid': grid}
    with open(os.path.join(json_dir, name + '.json'), 'w', encoding='utf-8') as f:
        json.dump(obj, f, indent=1)

    rows = []
    for row in grid:
        line = []
        for c in row:
            line.extend([COLORS.get(c, (255, 0, 255))] * SCALE)
        rows.extend([line] * SCALE)
    write_png(os.path.join(png_dir, name + '.png'), W * SCALE, H * SCALE, rows)


def main():
    src_dir, out_root = sys.argv[1], sys.argv[2]
    json_dir = os.path.join(out_root, 'json')
    png_dir = os.path.join(out_root, 'png')
    os.makedirs(json_dir, exist_ok=True)
    os.makedirs(png_dir, exist_ok=True)
    n = 0
    for name in sorted(os.listdir(src_dir)):
        if name.lower().endswith('.map'):
            export(os.path.join(src_dir, name), json_dir, png_dir)
            n += 1
    print(f'exported {n} maps -> {json_dir} / {png_dir}')


if __name__ == '__main__':
    main()
