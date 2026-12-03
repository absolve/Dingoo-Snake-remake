#!/usr/bin/env python3
"""把原版贴图里的纯黑底（色键 0x0000）转成真正的 alpha 通道。

原版引擎靠颜色键抠图，所以导出的 PNG 是 24 位无 alpha：
游戏内贴图（蛇身、爪印、云、藤蔓、道具）用 **纯黑 #000000** 当透明色，
界面贴图（titel、dingoo 等）用 **纯白 #FFFFFF** 当透明色。

本脚本只处理黑底色键，而且只从四边 flood fill，避免误伤图里的黑色描边。
已经带 alpha 的图会跳过，可以重复运行。纯标准库实现，不依赖 Pillow。

用法：
    python tools/key_alpha.py              # 处理内置清单
    python tools/key_alpha.py --list a.png b.png
    python tools/key_alpha.py --dry-run
"""
from __future__ import annotations

import argparse
import struct
import sys
import zlib
from pathlib import Path

SPRITE_DIR = Path(__file__).resolve().parent.parent / "game" / "assets" / "sprite"

# 游戏内会用到的贴图（黑底色键）。改 game.gd / snake.gd 的贴图表就同步这里。
MANIFEST = [
    # 背景
    "beijin.png", "yun.png",
    # 地面装饰
    *[f"imprint_0{n}_{c}.png" for n in (1, 2, 3, 4) for c in "abcd"],
    # 蛇
    *[f"toubu normal_{d}.png" for d in "sxyz"],
    *[f"shenti1 normal_{d}.png" for d in "sxyz"],
    *[f"shenti1 turn_{d}.png" for d in "sxyz"],
    *[f"shewei normal_{d}.png" for d in "sxyz"],
    # 道具
    *[f"tuzi_0{i}.png" for i in (1, 2, 3)],
    *[f"tuboshu_0{i}.png" for i in range(1, 7)],
    *[f"yasuoji_0{i}.png" for i in (1, 2)],
    # 第二批道具（12 类体系）
    "kaiweipian_01.png", "kaiweipian_02.png",
    *[f"jinxing_0{i}.png" for i in (1, 2, 3)],
    *[f"yinxing_0{i}.png" for i in (1, 2, 3)],
    *[f"caidan_0{i}.png" for i in (1, 2)],
    *[f"cuihuaji_0{i}.png" for i in (1, 2)],
    *[f"hammer_0{i}.png" for i in (1, 2, 3)],
    *[f"pengzhang_{s}.png" for s in ("h", "s", "ys", "yx")],
    *[f"yao1_{s}.png" for s in "sxyz"],
    *[f"yao2_{s}.png" for s in "sxyz"],
]

THRESHOLD = 12  # 三通道都 <= 12 视为黑底
# 少数贴图的黑底带一点蓝（#000010），用 --thresh 20 处理
_threshold = THRESHOLD


def read_png(path: Path) -> tuple[int, int, list[list[tuple[int, int, int, int]]]]:
    """只支持 8bit RGB / RGBA，足够覆盖这些素材。"""
    data = path.read_bytes()
    assert data[:8] == b"\x89PNG\r\n\x1a\n", "不是 PNG"
    pos = 8
    idat = b""
    w = h = depth = color = 0
    while pos < len(data):
        (length,) = struct.unpack(">I", data[pos:pos + 4])
        ctype = data[pos + 4:pos + 8]
        body = data[pos + 8:pos + 8 + length]
        pos += 12 + length
        if ctype == b"IHDR":
            w, h, depth, color = struct.unpack(">IIBB", body[:10])
        elif ctype == b"IDAT":
            idat += body
        elif ctype == b"IEND":
            break
    assert depth == 8, f"只支持 8bit，当前 {depth}"
    assert color in (2, 6), f"只支持 RGB/RGBA，当前 color type {color}"
    channels = 3 if color == 2 else 4

    raw = zlib.decompress(idat)
    stride = w * channels
    out: list[list[tuple[int, int, int, int]]] = []
    prev = bytearray(stride)
    p = 0
    for _ in range(h):
        f = raw[p]
        p += 1
        line = bytearray(raw[p:p + stride])
        p += stride
        if f == 1:      # Sub
            for i in range(channels, stride):
                line[i] = (line[i] + line[i - channels]) & 0xFF
        elif f == 2:    # Up
            for i in range(stride):
                line[i] = (line[i] + prev[i]) & 0xFF
        elif f == 3:    # Average
            for i in range(stride):
                left = line[i - channels] if i >= channels else 0
                line[i] = (line[i] + ((left + prev[i]) >> 1)) & 0xFF
        elif f == 4:    # Paeth
            for i in range(stride):
                a = line[i - channels] if i >= channels else 0
                b = prev[i]
                c = prev[i - channels] if i >= channels else 0
                pa, pb, pc = abs(b - c), abs(a - c), abs(a + b - 2 * c)
                pr = a if (pa <= pb and pa <= pc) else (b if pb <= pc else c)
                line[i] = (line[i] + pr) & 0xFF
        elif f != 0:
            raise ValueError(f"未知 PNG 过滤器 {f}")
        prev = line
        row = []
        for x in range(w):
            i = x * channels
            if channels == 4:
                row.append((line[i], line[i + 1], line[i + 2], line[i + 3]))
            else:
                row.append((line[i], line[i + 1], line[i + 2], 255))
        out.append(row)
    return w, h, out


def write_png(path: Path, w: int, h: int, rows: list[list[tuple[int, int, int, int]]]) -> None:
    raw = bytearray()
    for row in rows:
        raw.append(0)
        for r, g, b, a in row:
            raw += bytes((r, g, b, a))

    def chunk(tag: bytes, body: bytes) -> bytes:
        return (struct.pack(">I", len(body)) + tag + body
                + struct.pack(">I", zlib.crc32(tag + body) & 0xFFFFFFFF))

    png = b"\x89PNG\r\n\x1a\n"
    png += chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0))
    png += chunk(b"IDAT", zlib.compress(bytes(raw), 9))
    png += chunk(b"IEND", b"")
    path.write_bytes(png)


def key_black(path: Path, dry_run: bool = False, all_black: bool = False) -> str:
    w, h, rows = read_png(path)
    if not all_black and any(px[3] == 0 for row in rows for px in row):
        return "skip(already alpha)"

    def is_key(x: int, y: int) -> bool:
        r, g, b, _ = rows[y][x]
        return r <= _threshold and g <= _threshold and b <= _threshold

    cleared = 0
    if all_black:
        # 藤蔓这类图里，黑底还会被枝条围成封闭空腔，flood fill 进不去，
        # 但原版看起来是被掏空的（露出天空），所以整图黑色一并抠掉。
        for y in range(h):
            for x in range(w):
                if is_key(x, y):
                    rows[y][x] = (0, 0, 0, 0)
                    cleared += 1
        if cleared == 0:
            return "skip(no black)"
        if not dry_run:
            write_png(path, w, h, rows)
        return f"ok({cleared}px, all)"

    seen = [[False] * w for _ in range(h)]
    stack = [(x, 0) for x in range(w)] + [(x, h - 1) for x in range(w)]
    stack += [(0, y) for y in range(h)] + [(w - 1, y) for y in range(h)]

    cleared = 0
    while stack:
        x, y = stack.pop()
        if x < 0 or y < 0 or x >= w or y >= h or seen[y][x]:
            continue
        seen[y][x] = True
        if not is_key(x, y):
            continue
        rows[y][x] = (0, 0, 0, 0)
        cleared += 1
        stack.extend(((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)))

    if cleared == 0:
        return "skip(no black border)"
    if not dry_run:
        write_png(path, w, h, rows)
    return f"ok({cleared}px)"


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--list", nargs="*", help="只处理这些文件名")
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--all", action="store_true",
                    help="整图所有纯黑像素都抠掉（含被枝条围住的封闭空腔）")
    ap.add_argument("--thresh", type=int, default=THRESHOLD,
                    help="黑底判定阈值，默认 12；底色带蓝的图用 20")
    args = ap.parse_args()

    global _threshold
    _threshold = args.thresh

    names = args.list or MANIFEST
    missing = [n for n in names if not (SPRITE_DIR / n).exists()]
    done = skipped = 0
    for name in names:
        path = SPRITE_DIR / name
        if not path.exists():
            continue
        result = key_black(path, args.dry_run, args.all)
        print(f"{name:26} {result}")
        if result.startswith("ok"):
            done += 1
        else:
            skipped += 1
    print(f"\n处理 {done} 张，跳过 {skipped} 张")
    if missing:
        print(f"缺少 {len(missing)} 个文件：{', '.join(missing)}", file=sys.stderr)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
