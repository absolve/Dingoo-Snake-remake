# Dingoo-Snake-remake

以前 Dingoo A320 掌机上的贪食蛇游戏，使用 Godot 重新实现。

## 工程

Godot 重制工程在 `game/`，目录组织参考 `boxHead-remake`，用 Godot 4.7（GL Compatibility）打开：

```powershell
godot --path F:\Dingoo-Snake-remake\game
```

结构、操作、已实现范围和后续步骤见 [game/README.md](game/README.md)。

## 文档

- [程序包结构分析](docs/binary-analysis.md)：容器格式、贴图/音频/关卡格式、可提取的产物
- [资源清单](docs/asset-inventory.csv)：746 行，含尺寸、md5、重复项
- [个人研究流程](docs/research-workflow.md)：研究边界与行为观察方法

## 工具

解包与格式转换脚本都在 `tools/`，只依赖 Python 标准库：

```powershell
python tools/unpack_app.py "F:\Dingoo Snake (English).app" extracted
python tools/decode_s3dtex.py extracted/pack1_050000 extracted/png/pack1
python tools/pcm_to_wav.py extracted/pack1_050000 extracted/wav/pack1 --rate 16000
python tools/map_export.py extracted/pack1_050000 extracted/maps
python tools/make_inventory.py extracted docs/asset-inventory.csv
python tools/stage_assets.py extracted game/assets
```

`stage_assets.py` 把提取物整理进 Godot 工程：中文版贴图整套作基准，
英文版只放内容不同的 34 张（`assets/sprite/en/`），音频两套完全相同只放一份。
加 `--dry-run` 可先看统计不复制。

`extracted/` 存放从原版程序包中提取的资源，仅用于本地研究，不纳入版本管理。
