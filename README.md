# Dingoo-Snake-remake

以前 Dingoo A320 掌机上的贪食蛇游戏（Dingoo Snake），用 Godot 重新实现。
仓库同时保留原版程序包与格式分析的记录，方便后来的人继续研究。

## 原版存档 oldgame/

| 项 | 值 |
| --- | --- |
| 文件 | `oldgame/Dingoo Snake (English).app` |
| 大小 | 3,451,440 字节（0x34AA30） |
| SHA256 | `379005602FFE84256CC6F7B5E0C0E44461D0D46D0BA532B459CAAB095DAE427D` |

文件名虽然写着 English，**中文版和英文版资源都在这一个包里**（`0x50000` 起中文、`0x200000` 起英文），
代码段也在里面。为什么存档、版权怎么算，见 [oldgame/README.md](oldgame/README.md)。

## 工程 game/

Godot 重制工程在 `game/`，目录组织参考 `boxHead-remake`，用 Godot 4.7（GL Compatibility）打开：

```powershell
godot --path game
```

结构、操作、已实现范围和后续步骤见 [game/README.md](game/README.md)。

## 文档

- [程序包结构分析](docs/binary-analysis.md)：容器格式、贴图/音频/关卡格式、可提取的产物
- [反汇编上手](docs/disassembly-guide.md)：只提代码段、Ghidra 载入参数、导入桩与 RTTI 定位
- [代码分析笔记](docs/code-notes.md)：启动链路、状态机、8 像素格子、计分与音效表
- [资源清单](docs/asset-inventory.csv)：746 行，含尺寸、md5、重复项
- [个人研究流程](docs/research-workflow.md)：研究边界与行为观察方法
- [原版存档说明](oldgame/README.md)：校验值、包里有什么、版权与用途

## 工具

解包与格式转换脚本都在 `tools/`，只依赖 Python 标准库（3.8+），不需要装任何包。

一键重建（解包 → 贴图 → 音频 → 关卡 → 清单 → 整理进工程），默认读 `oldgame/` 里的包：

```powershell
& tools\rebuild.ps1
```

也可以单步跑：

```powershell
python tools/extract_code.py            # 只提代码段 + 导入/导出符号，不动素材
python tools/unpack_app.py "oldgame/Dingoo Snake (English).app" extracted
python tools/decode_s3dtex.py extracted/pack1_050000 extracted/png/pack1
python tools/pcm_to_wav.py extracted/pack1_050000 extracted/wav/pack1 --rate 16000
python tools/map_export.py extracted/pack1_050000 extracted/maps
python tools/make_inventory.py extracted docs/asset-inventory.csv
python tools/stage_assets.py extracted game/assets
```

`stage_assets.py` 把提取物整理进 Godot 工程：中文版贴图整套作基准，
英文版只放内容不同的 34 张（`assets/sprite/en/`），音频两套完全相同只放一份，
关卡 JSON 一并放进 `assets/level/`。加 `--dry-run` 可先看统计不复制。

`extracted/` 是解包中间产物，可从 `oldgame/` 完全重建，因此不进版本库。

## 版本管理边界

**提交**：源码、`tools/` 脚本、文档、`game/` 工程（含贴图与音频素材约 1 MB）、`oldgame/` 原版包。

**不提交**：`extracted/`（3.9 MB 的中间产物，跑一次 `rebuild.ps1` 就回来）。

换机器：clone 下来 `& tools\rebuild.ps1` 补上 `extracted/`；
只想开编辑器看工程的话连这步都不用，素材已经在库里。
