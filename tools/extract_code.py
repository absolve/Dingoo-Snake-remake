#!/usr/bin/env python3
"""只提取代码段（不碰素材），供反汇编分析用。

容器里 RAWD 段是载入到 0x80A00000 的 MIPS32 小端代码+数据镜像；
IMPT/EXPT 是同一套结构的符号表（导入 77 条、导出 2 条）。

产出（默认写到 extracted/code/）：
    code_80A00000.bin   代码段镜像，Ghidra 直接按基地址 0x80A00000 载入
    imports.tsv         0x80A000A0 起 77 个 8 字节导入桩：地址<TAB>名字
    exports.tsv         导出函数：getext / AppMain
    sections.txt        段表原文

用法：
    python tools/extract_code.py
    python tools/extract_code.py --app "oldgame/Dingoo Snake (English).app" --out extracted/code
"""

import argparse
import hashlib
import struct
from pathlib import Path

SECTION_TABLE = 0x20
SID_SIZE = 0x20
IMAGE_BASE = 0x80A00000


def read_sections(data: bytes) -> list:
    count = struct.unpack_from("<I", data, 0x0C)[0]
    out = []
    for i in range(min(count, 16)):
        off = SECTION_TABLE + i * SID_SIZE
        sid = data[off:off + 4].decode("latin1")
        a, file_off, length, extra = struct.unpack_from("<IIII", data, off + 4)
        if not sid.strip("\x00"):
            continue
        out.append({"id": sid, "count": a, "off": file_off,
                    "len": length, "extra": extra})
    return out


def read_symbols(data: bytes, off: int, length: int) -> list:
    """符号表：u32 count + 12 字节保留，然后每项 16 字节，名字表紧随其后。

    每项 = u32 名字偏移（相对名字表，8 字节对齐） / u32 0 / u32 0x00020000 / u32 地址
    """
    count = struct.unpack_from("<I", data, off)[0]
    entries_off = off + 0x10
    names_off = entries_off + 16 * count
    if entries_off + 16 * count > off + length:
        return []
    out = []
    for i in range(count):
        name_rel, _zero, flags, addr = struct.unpack_from("<IIII", data, entries_off + i * 16)
        raw = data[names_off + name_rel:names_off + name_rel + 0x40]
        name = raw.split(b"\x00")[0].decode("latin1", "replace")
        out.append({"addr": addr, "name": name, "flags": flags})
    return out


def find_first_pack(data: bytes) -> int:
    """第一个资源包的起点（64K 对齐），代码段镜像到这里为止（其后是 0xFF 填充）。"""
    for base in range(0x10000, len(data) - 2, 0x10000):
        count = struct.unpack_from("<H", data, base)[0]
        if 20 <= count <= 2000 and (2 + 0x24 * count) < len(data):
            return base
    return len(data)


def scan_calls(image: bytes, base: int) -> tuple:
    """扫 jal 目标与函数序言，给出潜在函数清单（粗筛，供 Ghidra 建函数参考）。"""
    calls = {}
    prologues = set()
    for off in range(0, len(image) - 4, 4):
        word = struct.unpack_from("<I", image, off)[0]
        opcode = word >> 26
        if opcode == 3:  # jal
            pc = base + off
            target = (pc + 4) & 0xF0000000
            target |= (word & 0x03FFFFFF) << 2
            calls[target] = calls.get(target, 0) + 1
        elif word & 0xFFFF0000 == 0x27BD0000:  # addiu sp, sp, -N
            if word & 0x8000:
                prologues.add(base + off)
    return calls, prologues


def scan_strings(image: bytes, base: int, min_len: int = 6) -> list:
    """扫出可打印字符串，方便定位 RTTI 类名、字体/资源文件名。"""
    out = []
    i = 0
    while i < len(image):
        if 32 <= image[i] < 127:
            j = i
            while j < len(image) and 32 <= image[j] < 127:
                j += 1
            if j - i >= min_len:
                out.append((base + i, image[i:j].decode("latin1")))
            i = j
        else:
            i += 1
    return out


def main() -> int:
    root = Path(__file__).resolve().parent.parent
    parser = argparse.ArgumentParser()
    parser.add_argument("--app", default=str(root / "oldgame" / "Dingoo Snake (English).app"))
    parser.add_argument("--out", default=str(root / "extracted" / "code"))
    args = parser.parse_args()

    app = Path(args.app)
    if not app.is_file():
        print(f"找不到原版程序包：{app}")
        return 1
    out_dir = Path(args.out)
    data = app.read_bytes()

    print(f"file: {app}")
    print(f"size: {len(data)} bytes (0x{len(data):X})")
    print(f"sha256: {hashlib.sha256(data).hexdigest()}")

    sections = read_sections(data)
    print("\n[section table]")
    for sec in sections:
        print(f"  {sec['id']:4s} count=0x{sec['count']:X} off=0x{sec['off']:X} len=0x{sec['len']:X}")

    rawd = next((s for s in sections if s["id"] == "RAWD"), None)
    if rawd is None:
        print("没有 RAWD 段，容器格式可能不同")
        return 1

    image = data[rawd["off"]:rawd["off"] + rawd["len"]]
    pack_base = find_first_pack(data)
    padding = data[rawd["off"] + rawd["len"]:pack_base]
    print(f"\n[code segment] {len(image)} bytes, 载入地址 0x{IMAGE_BASE:X}")
    print(f"  文件偏移 0x{rawd['off']:X}..0x{rawd['off'] + rawd['len']:X}")
    print(f"  sha256: {hashlib.sha256(image).hexdigest()}")
    print(f"  其后填充 0x{rawd['off'] + rawd['len']:X}..0x{pack_base:X} "
          f"({len(padding)} 字节, 0xFF)")

    imports = []
    exports = []
    for sec in sections:
        if sec["id"] == "IMPT":
            imports = read_symbols(data, sec["off"], sec["len"])
        elif sec["id"] == "EXPT":
            exports = read_symbols(data, sec["off"], sec["len"])

    out_dir.mkdir(parents=True, exist_ok=True)
    (out_dir / "code_80A00000.bin").write_bytes(image)
    (out_dir / "imports.tsv").write_text(
        "".join(f"0x{a['addr']:08X}\t{a['name']}\n" for a in imports), encoding="utf-8")
    (out_dir / "exports.tsv").write_text(
        "".join(f"0x{a['addr']:08X}\t{a['name']}\n" for a in exports), encoding="utf-8")
    (out_dir / "sections.txt").write_text(
        "".join(f"{s['id']}\tcount=0x{s['count']:X}\toff=0x{s['off']:X}\tlen=0x{s['len']:X}\n"
                for s in sections), encoding="utf-8")

    calls, prologues = scan_calls(image, IMAGE_BASE)
    (out_dir / "jal_targets.tsv").write_text(
        "".join(f"0x{addr:08X}\t{count}\n"
                for addr, count in sorted(calls.items(), key=lambda kv: -kv[1])),
        encoding="utf-8")

    strings = scan_strings(image, IMAGE_BASE)
    (out_dir / "strings.tsv").write_text(
        "".join(f"0x{addr:08X}\t{text}\n" for addr, text in strings), encoding="utf-8")
    rtti = [s for s in strings if "::" in s[1]]

    print(f"\n[imports] {len(imports)} 条，桩区 0x{IMAGE_BASE + (imports[0]['addr'] - IMAGE_BASE) if imports else 0:X}")
    for sym in imports[:8]:
        print(f"  0x{sym['addr']:08X}  {sym['name']}")
    print("  ...")
    print(f"[exports] {len(exports)} 条")
    for sym in exports:
        print(f"  0x{sym['addr']:08X}  {sym['name']}")
    print(f"[scan] jal 目标 {len(calls)} 个，函数序言 (addiu sp,sp,-N) {len(prologues)} 处")
    print(f"[strings] 可打印字符串 {len(strings)} 条，其中带 :: 的类名 {len(rtti)} 条")
    for addr, text in rtti[:6]:
        print(f"  0x{addr:08X}  {text}")

    print(f"\n-> {out_dir}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
