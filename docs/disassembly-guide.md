# 反汇编上手（代码段提取与 Ghidra 配置）

配套脚本：`tools/extract_code.py`。只提代码，不碰贴图和音频。

## 提取产物

```powershell
python tools/extract_code.py
```

默认读到 `oldgame/Dingoo Snake (English).app`，输出到 `extracted/code/`：

| 文件 | 内容 |
| --- | --- |
| `code_80A00000.bin` | 代码段镜像，298,432 字节（0x48DC0），载入地址 `0x80A00000` |
| `imports.tsv` | 77 个导入桩：`地址<TAB>名字` |
| `exports.tsv` | 2 个导出入口：`getext`、`AppMain` |
| `jal_targets.tsv` | 扫描出的 467 个 `jal` 目标及被调用次数 |
| `strings.tsv` | 465 条可打印字符串及地址（类名、资源名、日志） |
| `sections.txt` | 容器段表原文 |

代码段镜像 SHA256：`ecac9ac287afbec789f53588d566582cc5fa0d637c2a3dc3c141aa7f5dcd6669`。
镜像之后 `0x497D0..0x50000` 是 26,672 字节 `0xFF` 填充（不是代码）。

## Ghidra 怎么载入

1. `File → Import File`，选 `code_80A00000.bin`，格式选 **Raw Binary**
2. Language 选 **MIPS / little endian / 32-bit**（`MIPS:LE:32:default`）
3. Base address 填 `0x80A00000`
4. 导入后**先别开全量自动分析**（会跑很久且把数据区误判成代码）。先 `Goto 0x80A0040C`，
   按 `D` 反汇编、`F` 建函数，再 `Analysis → Auto Analyze` 让调用关系自己传播

`getext`（`0x80A003F4`）是个小 getter，`AppMain`（`0x80A0040C`）才是真正入口，
开头就是标准 MIPS 序言 `addiu sp, sp, -0x20`。

## 导入桩：别把它们当函数

77 个导入在镜像开头 `0x80A000A0` 起，每条 **8 字节**，内容是统一的占位
`8C000001 00000000`（反汇编出来是 `lw $0, 1($0)` 这种无意义指令）——
运行时由加载器把真实函数地址填进去，静态文件里没有。

所以：

- **不要**对这 77 个 8 字节位置建函数
- 用 `imports.tsv` 给它们打标签（下面给脚本），看调用点时就知道是在调 `fsys_fread` 还是 `lcd_flip`
- 调用方是直接 `jal 0x80A001A8` 这种形式，所以桩地址能反推出 API 名

Ghidra 里批量打标签（Script Manager 新建 Python/Jython 脚本）：

```python
from ghidra.program.model.symbol import SourceType

f = askFile("imports.tsv", "选择 imports.tsv")
for line in open(f.getAbsolutePath()):
    line = line.strip()
    if not line:
        continue
    addr, name = line.split("\t")
    createLabel(toAddr(int(addr, 16)), name, True, SourceType.IMPORTED)
```

## 77 个导入透露的平台分层

- **文件系统**：`fsys_fopen/fread/fwrite/fclose/fseek/ftell/remove/rename/ferror/feof`、
  `fsys_findfirst/findnext/findclose`、`fsys_RefreshCache`、`fsys_fopenW`、`fsys_flush_cache`
- **显示**：`lcd_get_cframe`、`_lcd_get_frame`、`_lcd_set_frame`、`ap_lcd_set_frame`、
  `lcd_flip`、`LcdGetDisMode`
- **音频**：`waveout_open/close/write/set_volume`、`waveout_can_write`、`pcm_ioctl`、
  `pcm_can_write`、`HP_Mute_sw`、`get_game_vol`
- **系统/任务**：`OSTaskCreate`、`OSTaskDel`、`OSSemCreate/Pend/Post/Del`、
  `OSTimeDly`、`OSTimeGet`、`GetTickCount`、`TaskMediaFunStop`
- **输入**：`_kbd_get_key`、`_kbd_get_status`、`_sys_judge_event`
- **语言与动态资源**：`get_current_language`、`__to_unicode_le`、`__to_locale_ansi`、
  `get_dl_handle`、`dl_res_open/get_size/get_data/close`
- **其他**：`vxGoHome`、`USB_Connect`、`udc_attached`、`serial_getc/putc`、
  `malloc/free/realloc`、`printf/sprintf/fprintf`

结论：这是 uC/OS-II 内核 + 自研 `s2d` 媒体层，游戏逻辑跑在自己的任务里。

## 找类方法的捷径：RTTI

镜像里保留了 GCC 的修饰名（Itanium C++ ABI），`N5Snake4ItemE` 就是
`Snake::Item`——`N` 开始、`5Snake` 表示 5 个字符的命名空间、`4Item` 表示 4 个字符的类名、`E` 结束。
`strings.tsv` 里可直接搜到 15 条：

| 地址 | 修饰名 | 实际类 |
| --- | --- | --- |
| `0x80A3ECD4` | `N5Snake4ItemE` | `Snake::Item`（基类） |
| `0x80A3ED3C` | `N5Snake10GameEngineE` | `Snake::GameEngine` |
| `0x80A3FAA4` | `N5Snake4FoodE` | `Snake::Food` |
| `0x80A3F72C` | `N5Snake9BonusFoodE` | `Snake::BonusFood` |
| `0x80A3FB28` | `N5Snake10GoldenStarE` | `Snake::GoldenStar` |
| `0x80A3F460` | `N5Snake10SilverStarE` | `Snake::SilverStar` |
| `0x80A3F7B0` | `N5Snake8ColorEggE` | `Snake::ColorEgg` |
| `0x80A3F2A8` | `N5Snake9MagicCompE` | `Snake::MagicComp` |
| `0x80A3F570` | `N5Snake9SuperCompE` | `Snake::SuperComp` |
| `0x80A3F3DC` | `N5Snake7ReviverE` | `Snake::Reviver` |
| `0x80A3F5F8` | `N5Snake9ActivatorE` | `Snake::Activator` |
| `0x80A3F4E8` | `N5Snake11StomachPillE` | `Snake::StomachPill` |
| `0x80A3F8E4` | `N5Snake10DigestPillE` | `Snake::DigestPill` |
| `0x80A3F970` | `N5Snake12DreamPassageE` | `Snake::DreamPassage` |

`s2d::` 那几个类（`Engine`、`VID_impl`、`Texture`、`FilePak`）没有 RTTI 名字，
但从日志字符串能定位到方法：`VID_impl::Start %d`、`s2d Engine launch start.`、
`Texture::CreateFromPak %s: can't find!`、`FilePak::Locate,cann't find file`、
`Scene::Init..`、`Scene::Reset..`、`Scene::load..`。

定位 vtable 的方法：

1. 拿上表里的字符串地址
2. 在数据区找指向该字符串的指针，那是 `std::type_info` 的 `name` 字段
3. 再找指向该 `type_info` 对象的指针，它前面两槽（`-8`/`-4`）就是 vtable 的
   offset-to-top 与 typeinfo 指针 —— 从 vtable 起往下每个槽都是虚函数地址
4. 对这些槽 `Create Function`，Ghidra 会把它们归到该类下，比盲扫快得多

## 已知的规模参考

- `jal` 目标 467 个，`addiu sp, sp, -N` 序言 599 处 —— 真实函数数量在几百量级
- 被调最频繁的几个：`0x80A2E240`（372 次）、`0x80A2DCB0`（223）、`0x80A36EC0`（191），
  多半是内存/位图/数学工具函数，优先确认它们能显著改善可读性

## 已跑通的无头流程（本机验证）

本机环境：`E:\ghidra_12.2_PUBLIC` + `D:\jdk22`。GUI 之外还有更省事的无头模式，
不弹窗口、能脚本化、结果可复现：

```powershell
$env:JAVA_HOME = 'D:\jdk22'

# 1) 导入代码段并自动分析（12.2 实测 13 秒）
& E:\ghidra_12.2_PUBLIC\support\analyzeHeadless.bat E:\Ghidra_project dingoo_snake `
  -import E:\Dingoo-Snake-remake\extracted\code\code_80A00000.bin `
  -processor MIPS:LE:32:default `
  -loader BinaryLoader -loader-baseAddr 0x80A00000

# 2) 复用工程，打导入标签 + 导出函数清单 + 反编译入口
& E:\ghidra_12.2_PUBLIC\support\analyzeHeadless.bat E:\Ghidra_project dingoo_snake `
  -process code_80A00000.bin -noanalysis `
  -scriptPath E:\Dingoo-Snake-remake\tools\ghidra `
  -postScript DingooDumpScript.java
```

脚本 `tools/ghidra/DingooDumpScript.java` 会把 `imports.tsv` 的 77 条打成标签，
导出 `ghidra_functions.tsv`（689 个函数）和几个入口的伪 C。

## 首轮分析已确认的事实

按调用链：`AppMain` → 初始化检查（最多重试 10 次，失败则死循环）→ `FUN_80a0227c` 主初始化。

从 `FUN_80a0227c` 的伪 C 直接读出：

| 常量/行为 | 证据 | 含义 |
| --- | --- | --- |
| `DAT_80a443c0 = 0x140`、`DAT_80a443c4 = 0xF0` | 主初始化开头 | 屏幕 **320×240**，与贴图尺寸互相印证 |
| `get_current_language()` 返回 2 | 同一个函数 | 语言 2（英文）时用资源包 `0x200000`，否则 `0x50000`（中文） |
| `_DAT_80a5305c = 3` | 主初始化 | 很可能是初始生命数 3 |
| `FUN_80a36e00(0x3628)` | 主初始化 | 分配 0x3628 字节，应为 `Snake::GameEngine` 实例 |
| `while (DAT_80a443a0 != 0)` | 主循环 | 每帧轮询输入、调用引擎，退出时把标志清零 |

这同时解释了「一个 .app 里为什么两套资源」：不是两个版本，而是运行期按系统语言选包。

## 用 RTTI 反查 vtable（已跑通）

`.data` 里的 RTTI 对象是 GCC 的 Itanium ABI 布局，可以直接逆推：

```
type_info:  { vptr_typeinfo, name_ptr, base_ptr? }   // 基类只有前两槽
vtable:     { offset_to_top, typeinfo_ptr, slot0, slot1, ... }
```

所以找法是：字符串地址 → 找指向它的 dword（`type_info+4`）→ `type_info` 地址 →
再找指向 `type_info` 的 dword（`vtable+4`）→ 槽位从 `vtable+8` 起。
`tools/ghidra/DingooVtableScript.java` 就是这套流程，跑完得到 18 个类：

- `Snake::Item` 与 12 个道具子类：**7 个槽**
- `Snake::GameEngine`：**12 个槽**
- `s2d::VID_impl` / `Engine` / `FadeShader` / `BasicShader`：2–3 个槽

两个坑：`Memory.getInt()` 返回带符号 int，`0x80A3ED08` 会变负数，比较前要
`& 0xFFFFFFFFL`；槽位里除了代码地址也可能混进数据指针，用
`getInstructionAt()` 是否为空来判断 vtable 结束。

按 targets.txt 批量反编译用 `tools/ghidra/DingooDecomp.java`（每行 `名字<TAB>地址`）。

## 必须接受的事实

**还原不了 C++ 源码**。没有调试符号、Release 优化掉了模板与内联，Ghidra 给的是伪 C，
变量名、结构体布局全靠人工推断。能做到的是：把玩法规则、常量、状态机结构读出来，
再在 Godot 里独立实现。
