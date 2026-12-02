# font

字体放这里。默认字体是 Godot 自带的无衬线字体，**不含中文字形**，所以现在 UI 用的是英文。

要显示中文：

1. 放入 `AlibabaPuHuiTi-3-85-Bold.ttf`（或其他可商用中文字体）
2. 项目设置 → GUI → Theme → Custom Font 选择该文件
   （等价于在 `project.godot` 里写 `[gui]` 段的 `theme/custom_font="res://font/xxx.ttf"`）
