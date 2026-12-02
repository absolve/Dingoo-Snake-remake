#!/usr/bin/env python3
"""
Dingoo A320 .app 容器解包工具（仅用于本地个人研究）

容器结构（本文件依据实测逆向整理，非官方文档）：
  +0x00  "CCDL"                    magic
  +0x04  u32                       version/flags
  +0x08  u16 / u16                 (flags)
  +0x0C  u32                       段数量
  +0x20  段表，每条 0x20 字节：
           char id[4]  ("IMPT" 导入 / "EXPT" 导出 / "RAWD" 代码与数据)
           u32 a       条目大小
           u32 b       段在文件中的偏移
           u32 c       段的字节长度（导入表为 0x924 这类紧凑值）
           ...
  代码段 RAWD 之后，按 0x10000 对齐出现资源包（本文件有两个：0x50000、0x200000）

资源包结构：
  prologue:  u16 count
  entry[count], 每条 0x24 字节：
           char name[0x20]      资源名（如 "0.s3dtex"）
           u32  offset          相对包起点的数据偏移（首条 = 2 + 0x24*count）
  数据区： 从包起点 + offset 开始，各条目大小由下一条 offset 推出，末条到包尾截止

用法:
    python unpack_app.py <path-to-app> <out-dir>
"""
import os
import struct
import sys

ENTRY_SIZE = 0x24
NAME_SIZE = 0x20
SECTION_TABLE = 0x20


def read_sections(data):
    count = struct.unpack_from('<I', data, 0x0C)[0]
    out = []
    for i in range(min(count, 16)):
        off = SECTION_TABLE + i * SECTION_TABLE
        sid = data[off:off + 4].decode('latin1')
        a, b, c = struct.unpack_from('<III', data, off + 4)
        out.append((sid, a, b, c))
    return out


def find_packs(data):
    """扫描 0x10000 对齐位置，寻找 count 与条目偏移自洽的资源目录。"""
    packs = []
    for base in range(0x10000, len(data) - 2, 0x10000):
        count = struct.unpack_from('<H', data, base)[0]
        if not (20 <= count <= 2000):
            continue
        first = 2 + ENTRY_SIZE * count
        if base + first >= len(data):
            continue
        names, offsets = [], []
        ok = True
        for i in range(count):
            e = base + 2 + i * ENTRY_SIZE
            raw = data[e:e + NAME_SIZE]
            name = raw.split(b'\x00')[0]
            if not name or not all(32 <= c < 127 for c in name):
                ok = False
                break
            if b'.' not in name:
                ok = False
                break
            off = struct.unpack_from('<I', data, e + NAME_SIZE)[0]
            names.append(name.decode('ascii'))
            offsets.append(off)
        if not ok:
            continue
        if offsets[0] != first:
            continue
        if any(offsets[i] >= offsets[i + 1] for i in range(count - 1)):
            continue
        packs.append({'base': base, 'count': count,
                      'names': names, 'offsets': offsets,
                      'data_start': base + first})
    return packs


def s3dtex_size(blob):
    """.s3dtex 自带尺寸信息，返回应有的字节数；不符则说明被填充吞掉了。"""
    if len(blob) < 16:
        return None
    t, _flags, w, h, _key = struct.unpack_from('<HHIII', blob, 0)
    if t == 1:
        return 16 + 512 + w * h
    if t == 2:
        return 16 + w * h * 2
    return None


def extract_pack(data, pack, out_dir, limit):
    os.makedirs(out_dir, exist_ok=True)
    names, offsets, base = pack['names'], pack['offsets'], pack['base']
    total = 0
    for i, name in enumerate(names):
        start = base + offsets[i]
        end = base + offsets[i + 1] if i + 1 < len(offsets) else limit
        blob = data[start:end]
        if name.lower().endswith('.s3dtex'):
            expect = s3dtex_size(blob)
            if expect and len(blob) > expect:
                blob = blob[:expect]
        path = os.path.join(out_dir, name.replace('/', '_'))
        with open(path, 'wb') as f:
            f.write(blob)
        total += len(blob)
    return total


def main():
    if len(sys.argv) < 3:
        print(__doc__)
        return 1
    src, out_root = sys.argv[1], sys.argv[2]
    data = open(src, 'rb').read()
    print(f'file: {src}  size={len(data)} (0x{len(data):X})')

    print('\n[section table]')
    for sid, a, b, c in read_sections(data):
        print(f'  {sid:4s} a=0x{a:X} fileoff=0x{b:X} len=0x{c:X}')

    packs = find_packs(data)
    print(f'\n[resource packs] found {len(packs)}')
    for idx, pk in enumerate(packs):
        # 包的数据边界＝下一个包的起点，末包则到文件尾
        limit = packs[idx + 1]['base'] if idx + 1 < len(packs) else len(data)
        d = os.path.join(out_root, f'pack{idx + 1}_{pk["base"]:06X}')
        total = extract_pack(data, pk, d, limit)
        print(f'  pack{idx + 1} base=0x{pk["base"]:X} entries={pk["count"]} '
              f'data_end=0x{limit:X} bytes={total} -> {d}')

    # 代码段：RAWD 头之后到第一个资源包目录之间为代码+数据镜像
    for sid, a, b, c in read_sections(data):
        if sid == 'RAWD':
            code_end = packs[0]['data_start'] if packs else len(data)
            blob = data[b:code_end]
            path = os.path.join(out_root, 'rawd_code.bin')
            os.makedirs(out_root, exist_ok=True)
            with open(path, 'wb') as f:
                f.write(blob)
            print(f'\n  RAWD -> {path} ({len(blob)} bytes, '
                  f'文件偏移 0x{b:X}..0x{code_end:X}, 载入地址 0x80A00000)')
    return 0
    return 0


if __name__ == '__main__':
    sys.exit(main())
