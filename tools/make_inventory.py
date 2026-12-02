#!/usr/bin/env python3
"""
生成资源清单 CSV（docs/asset-inventory.csv）

用法:
    python make_inventory.py <extracted-dir> <output-csv>
"""
import csv
import hashlib
import os
import struct
import sys


def describe(path, name):
    ext = os.path.splitext(name)[1].lstrip('.').lower()
    size = os.path.getsize(path)
    fmt, w, h = '', '', ''
    if ext == 's3dtex':
        t, _f, ww, hh, _k = struct.unpack('<HHIII', open(path, 'rb').read(16))
        fmt = {1: '8bpp+palette', 2: 'rgb565'}.get(t, f'type{t}')
        w, h = ww, hh
    elif ext == 'pcm':
        fmt = 'pcm16 mono'
    elif ext == 'map':
        fmt, w, h = 'grid', 20, 22
    elif ext == 'bin':
        fmt = 'opaque'
    elif ext == 'wav':
        fmt = 'wave'
    return ext, fmt, w, h, size


def main():
    root, out_csv = sys.argv[1], sys.argv[2]
    rows, seen = [], {}
    for pack in sorted(d for d in os.listdir(root)
                       if d.startswith('pack') and os.path.isdir(os.path.join(root, d))):
        d = os.path.join(root, pack)
        for name in sorted(os.listdir(d)):
            p = os.path.join(d, name)
            if not os.path.isfile(p):
                continue
            ext, fmt, w, h, size = describe(p, name)
            digest = hashlib.md5(open(p, 'rb').read()).hexdigest()[:8]
            rows.append([pack, name, ext, fmt, w, h, size, digest, seen.get(digest, '')])
            seen.setdefault(digest, f'{pack}/{name}')
    os.makedirs(os.path.dirname(out_csv), exist_ok=True)
    with open(out_csv, 'w', newline='', encoding='utf-8-sig') as f:
        wr = csv.writer(f)
        wr.writerow(['pack', 'name', 'ext', 'format', 'width', 'height',
                     'bytes', 'md5_8', 'same_as'])
        wr.writerows(rows)
    print(f'{len(rows)} entries -> {out_csv}')
    from collections import Counter
    print(Counter(r[2] for r in rows))
    print(f'unique blobs: {len(seen)}')


if __name__ == '__main__':
    main()
