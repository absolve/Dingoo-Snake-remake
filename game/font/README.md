# font

## 当前方案：SystemFont（仓库里不塞字体文件）

`ui_theme.tres` 是一个只做一件事的全局主题——把默认字体换成系统里的中文字体：

```
Microsoft YaHei → PingFang SC → Noto Sans CJK SC → Source Han Sans SC → WenQuanYi Micro Hei → SimHei
```

按顺序挑第一个命中的，Windows / macOS / Linux 都能拿到可用的中文字形，省体积也不用纠结字体授权。
这个主题已经在 `project.godot` 的 `[gui] theme/custom` 里注册成全局默认。

## 想换成像素风字体

像素/扁平更贴掌机味，系统字体确实差一口气。要换：

1. 把可商用的像素中文字体（如 `fusion-pixel-font`、`ark-pixel`）放进本目录
2. 把 `ui_theme.tres` 改成引用 TTF：

   ```
   [ext_resource type="FontFile" path="res://font/你的字体.ttf" id="1_font"]
   [resource]
   default_font = ExtResource("1_font")
   ```

3. 像素字体记得关抗锯齿（`FontFile.antialiasing = 0`），否则边缘会糊

像素字体普遍缺字，中文菜单里生僻字可能变豆腐块；必要时把 SystemFont 塞进 `FontFile.fallbacks`
当兜底。另外字体再像，字号也得取整数倍（12/16/24），别用 14、17 这种，否则像素格对不齐。
