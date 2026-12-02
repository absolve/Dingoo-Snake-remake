#!/usr/bin/env python3
"""把提取出来的资源整理进 Godot 工程。

规则：
- 图片：pack1（中文版）作为基准整套放入 assets/sprite/；
  pack2 与 pack1 内容不同的同名文件、以及 pack2 独有的文件，放入 assets/sprite/en/。
  两套完全相同的图只保留一份，不重复占空间。
- 音频：所有音频收进 assets/sound/（同名且内容相同只放一份），
  两套内容不同的放 assets/sound/en/。
- 关卡：extracted/maps/json 的关卡数据收进 assets/level/。

用法：
    python tools/stage_assets.py extracted game/assets --dry-run
    python tools/stage_assets.py extracted game/assets
"""

import argparse
import hashlib
import shutil
from pathlib import Path


def md5(path: Path) -> str:
    digest = hashlib.md5()
    with open(path, "rb") as handle:
        for chunk in iter(lambda: handle.read(1 << 16), b""):
            digest.update(chunk)
    return digest.hexdigest()


def collect(folder: Path, suffix: str) -> dict:
    if not folder.is_dir():
        return {}
    return {p.name: p for p in sorted(folder.glob(f"*{suffix}"))}


def stage_images(pack1: Path, pack2: Path, out: Path, dry: bool) -> dict:
    base = collect(pack1, ".png")
    alt = collect(pack2, ".png")

    only_base = sorted(set(base) - set(alt))
    only_alt = sorted(set(alt) - set(base))
    differing = sorted(n for n in set(base) & set(alt) if md5(base[n]) != md5(alt[n]))

    if not dry:
        out.mkdir(parents=True, exist_ok=True)
        for name, path in base.items():
            shutil.copy2(path, out / name)
        if differing or only_alt:
            variant_dir = out / "en"
            variant_dir.mkdir(parents=True, exist_ok=True)
            for name in differing:
                shutil.copy2(alt[name], variant_dir / name)
            for name in only_alt:
                shutil.copy2(alt[name], variant_dir / name)

    return {
        "base": len(base),
        "alt": len(alt),
        "only_base": only_base,
        "only_alt": only_alt,
        "differing": differing,
    }


def stage_audio(pack1: Path, pack2: Path, out: Path, dry: bool) -> dict:
    base = collect(pack1, ".wav")
    alt = collect(pack2, ".wav")

    only_base = sorted(set(base) - set(alt))
    only_alt = sorted(set(alt) - set(base))
    differing = sorted(n for n in set(base) & set(alt) if md5(base[n]) != md5(alt[n]))
    identical = sorted(n for n in set(base) & set(alt) if md5(base[n]) == md5(alt[n]))

    if not dry:
        out.mkdir(parents=True, exist_ok=True)
        for name in sorted(set(base) | set(alt)):
            src = base.get(name) or alt[name]
            shutil.copy2(src, out / name)
        for name in differing:
            variant_dir = out / "en"
            variant_dir.mkdir(parents=True, exist_ok=True)
            shutil.copy2(alt[name], variant_dir / name)

    return {
        "total": len(set(base) | set(alt)),
        "identical": identical,
        "differing": differing,
        "only_base": only_base,
        "only_alt": only_alt,
    }


def stage_levels(src: Path, out: Path, dry: bool) -> int:
    """把导出的关卡 JSON 也放进工程，游戏才能读到真实地图。"""
    if not src.is_dir():
        return 0
    files = sorted(src.glob("*.json"))
    if not dry and files:
        out.mkdir(parents=True, exist_ok=True)
        for path in files:
            shutil.copy2(path, out / path.name)
    return len(files)


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("extracted", type=Path, help="extracted 目录")
    parser.add_argument("target", type=Path, help="game/assets 目录")
    parser.add_argument("--dry-run", action="store_true", help="只统计，不复制文件")
    args = parser.parse_args()

    images = stage_images(
        args.extracted / "png" / "pack1",
        args.extracted / "png" / "pack2",
        args.target / "sprite",
        args.dry_run,
    )
    audio = stage_audio(
        args.extracted / "wav" / "pack1",
        args.extracted / "wav" / "pack2",
        args.target / "sound",
        args.dry_run,
    )
    levels = stage_levels(
        args.extracted / "maps" / "json",
        args.target / "level",
        args.dry_run,
    )

    prefix = "[dry-run] " if args.dry_run else ""
    print(f"{prefix}贴图：pack1 {images['base']} 张基准，pack2 {images['alt']} 张")
    print(f"{prefix}  内容不同的同名图 {len(images['differing'])} 张 -> sprite/en/")
    print(f"{prefix}  只有 pack1 有的 {len(images['only_base'])} 张 -> sprite/")
    print(f"{prefix}  只有 pack2 有的 {len(images['only_alt'])} 张 -> sprite/en/")
    if images["differing"]:
        print(f"{prefix}  差异列表: {', '.join(images['differing'])}")
    if images["only_base"]:
        print(f"{prefix}  pack1 独有: {', '.join(images['only_base'])}")
    if images["only_alt"]:
        print(f"{prefix}  pack2 独有: {', '.join(images['only_alt'])}")

    print(f"{prefix}音频：共 {audio['total']} 个")
    print(f"{prefix}  两套完全相同 {len(audio['identical'])} 个，只放一份")
    print(f"{prefix}  内容不同 {len(audio['differing'])} 个 -> sound/en/")
    if audio["identical"]:
        print(f"{prefix}  相同列表: {', '.join(audio['identical'])}")
    if audio["differing"]:
        print(f"{prefix}  差异列表: {', '.join(audio['differing'])}")

    print(f"{prefix}关卡：{levels} 张 JSON -> level/")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
