# Dingoo Snake (.app) 程序包结构分析

分析对象：`oldgame/Dingoo Snake (English).app`（3,451,440 字节，0x34AA30，
SHA256 `379005602FFE84256CC6F7B5E0C0E44461D0D46D0BA532B459CAAB095DAE427D`）
目标：为 Godot 重制版提取可用的资源与设计信息。

## 结论先说

- **资源可完整取出**：707 张贴图、24 段音频、10 个关卡、4 个二进制数据文件，贴图全部能还原成可看图。
- **源码拿不回来**：容器里是编译好的 MIPS32 机器码，没有调试符号，也没有 C++ 源码。能得到的是反汇编和符号名。
- **但设计信息很完整**：C++ RTTI 暴露了全部道具类名，资源文件名（带拼音）对应了美术用途，帮助页文字直接给出了规则。这些足够支撑重制，不必逐条读汇编码。

## 一、容器结构（CCDL）

文件头魔数 `CCDL`，本质是一个「段表 + 平铺镜像」的静态可执行容器，不是压缩包。

| 偏移 | 段名 | 文件偏移 | 长度 | 含义 |
| --- | --- | --- | --- | --- |
| 0x20 | `IMPT` | 0xA0 | 0x924 | 导入表，77 条 × 16 字节 + 名称表 |
| 0x40 | `EXPT` | 0x9D0 | 0x40 | 导出表，2 项：`getext`、`AppMain` |
| 0x60 | `RAWD` | 0xA10 | 0x48DC0 | 代码 + 数据镜像，载入地址 `0x80A00000` |

段表每条 0x20 字节：`id[4] + u32 + u32 偏移 + u32 长度 + 保留`。

`AppMain` 在 `0x80A0040C`，`getext` 在 `0x80A003F4` —— 即 RAWD 载入后偏移 0x3F4/0x40C 处，与 RAWD 起始 0xA10 相差 0x3F4，自洽。

导入表来自 Dingoo A320 的固件 API（uC/OS-II + 自研媒体层），可据此确认平台能力边界：

- 文件：`fsys_fopen/fread/fwrite/fseek/findfirst...`
- 显示：`lcd_get_cframe/lcd_flip/_lcd_set_frame`
- 音频：`waveout_open/waveout_write/veout_set_volume`
- 任务与同步：`OSTaskCreate/OSSemPend/OSTimeDly`
- 系统：`current_language`、`_kbd_get_key`、`vxGoHome`

`current_language` 的存在解释了下面为什么有两套资源。

## 二、两个资源包（中文版 / 英文版）

代码镜像之后，按 64K 对齐放了两个资源包，结构相同：

```
包起点   u16 count
        entry[count]   每条 0x24 字节：name[0x20] + u32（相对包起点的偏移）
数据区   从第一条偏移开始，条目大小 = 下一条偏移 - 本条偏移
```

| 包 | 起点 | 条目数 | 内容 |
| --- | --- | --- | --- |
| pack1 | 0x50000 | 379 | 中文为主，含少量未翻译的英文页 |
| pack2 | 0x200000 | 367 | 英文版 |

两包共有 326 个同名文件字节完全一致，41 个不同（`help_dis01`–`07`、`about`、`exit` 等全部带文字的界面），pack1 另有 12 个独有条目，例如 `open .s3dtex`、`continue game .s3dtex`（原文件名带空格）。

## 三、贴图格式 `.s3dtex`

16 字节头，小端：

```
u16 type     1 = 8bpp 索引色   2 = 16bpp 直色
u16 flags    0x0003 (索引) / 0x4003 (直色)
u32 width
u32 height
u32 key      color key，0xFFFFFFFF 表示未设置
```

- **type 1**：头后紧跟 256 项调色板（每项 u16 RGB565），再是 `width*height` 个 u8 索引。总长 = 16 + 512 + w*h。
- **type 2**：头后直接是 `width*height` 个 u16 RGB565。总长 = 16 + w*h*2。
- 逐字节 RGB565 拆成 5/6/5 位，再缩放到 0–255。

707 张贴图按此规则推算出的长度与文件实际长度 **全部吻合**（唯一例外是 pack1 末条 `yun.s3dtex`，其真实长度只有 4986 字节，后面被容器填充的 0xFF 吞掉了，解包脚本已按头部信息截断）。这说明格式判断是正确的。

## 四、音频 `.pcm`

无文件头，16-bit 有符号、单声道、小端。`dead.pcm` 开头 `EB FF E8 FF F1 FF` 正好是 −21/−24/−15 的小幅波形，可直接确认位深。

采样率没有从代码里找到唯一确定的常量（只找到 `addiu 8000`、`addiu 16000` 各两处，可能是缓冲区长度而非采样率）。目前按 **16000 Hz** 导出 WAV；如果试听后音高不对，用 `--rate` 换成 8000 / 22050 / 44100 重导即可，波形数据本身无损。

音乐：`titelmusic.pcm`（158,826 B ≈ 4.96 s）、`gamemusic.pcm`（128,000 B ≈ 4.0 s）、`higsc.pcm`（115,358 B）。
音效：`feed_01`–`05`、`start`、`dead`、`dingoofail`、`dingoowin`。

## 五、关卡 `.map`

固定 444 字节 = 4 字节头 + 22 行 × 20 列。

- 行首 `0x07`、行尾 `0x0E`，首行角标 `0x10`/`0x11`，末行角标 `0x0D`/`0x09`，末行整行 `0x05`。
- 中间 18 列为可玩区：`0x00` 空、`0x01/0x02/0x03` 三类道具、`0x05` 墙体块、`0x0A`/`0x0B` 墙的左右端帽。
- 5 张关卡布局差异明显（`map01`–`map05`），但每张都有 2 段水平墙，恰好是障碍设计的一部分。
- 头部 4 字节中第 2 字节在各关卡不同（`0x0C/0x0B/0x09/0x13/0x0C`），很可能是该关的速度或道具密度参数，**待验证**。

## 六、文本与字体

- `stringres.bin`（505 B）：双字节编码的字符串表（`A9 E9 0C 84 …`），未完全解出，可能是本机编码的中文文本，用于「关于」等界面。
- `basefont.bin`（614 B）：8×8 位图字模，头部 `0x10`、`0x26` 含义未定，字形数据已是明文点阵。
- `HigScore.bin`：排行榜存档。

## 七、代码里能读出什么

指令为 MIPS32 小端（`27BDFFE8` = `addiu sp,sp,-0x24` 的典型序言），C++ 编译，无调试信息。

RTTI 字符串给出了完整类结构，这是最有价值的产出：

```
s2d::Engine   s2d::VID_impl   s2d::FadeShader   s2d::BasicShader
Snake::GameEngine
Snake::Item      ← 道具基类
  Snake::Food          Snake::BonusFood      Snake::GoldenStar
  Snake::SilverStar    Snake::ColorEgg       Snake::MagicComp
  Snake::SuperComp     Snake::Reviver        Snake::Activator
  Snake::StomachPill   Snake::DigestPill     Snake::DreamPassage
```

道具共 11 个子类，正好对应资源目录里成组的拼音贴图：`tuzi`（兔子）、`uboshu`（胡萝卜）、`asuoji`（加速剂）、`yao1/yao2`（药丸）、`eipian`（碎片）、`inxing`（隐形）、`hammer`（锤）。

## 八、规则信息（来自帮助页原文）

英文帮助页 `help_dis01`–`07` 已经把核心规则写清楚，可直接当行为规格：

1. 蛇自动向前爬行，玩家只控制转向；
2. 吃到食物会变长、加分；
3. 撞到屏幕边缘每次扣一条命；
4. 按字母顺序吃字母道具可以拿大额奖励（`help_dis07` 原文：eating off the letter alphabetically gives big bonus）；
5. 有独立的道具教学页、排行榜页、音效开关页。

## 九、产物清单

```
extracted/
  pack1_050000/     379 个原始资源（中文包）
  pack2_200000/     367 个原始资源（英文包）
  png/pack1|pack2/  707 张解码后的 PNG
  wav/pack1|pack2/  24 段 WAV（16000 Hz 推定）
  maps/json|png/    5 张关卡数据与可视化预览
  rawd_code.bin     338,750 B 代码镜像（基址 0x80A00000）
docs/asset-inventory.csv   746 行资源清单（含 md5、重复项标记）
tools/
  unpack_app.py     容器解包
  decode_s3dtex.py  贴图转 PNG
  pcm_to_wav.py     音频转 WAV
  map_export.py     关卡转 JSON + 预览
  make_inventory.py 生成清单
```

## 十、下一步建议

1. **先用现成资源搭可玩原型**：18×20 网格 + 自动前进 + 转向队列，比先啃汇编码快得多。
2. **待验证的三处**：`.map` 头字节含义、音频采样率、`basefont.bin` 字模排布。
3. **需要精确数值时才反汇编**：重点是 `Snake::GameEngine` 里的移动间隔、成长速度、得分表。装 `capstone` 按 `0x80A00000` 基址线性反汇编即可定位，RTTI 字符串就是定位线索。
4. **美术可直接参照**：贴图均为像素风、尺寸多为 8 的倍数，适合按原尺寸导入 Godot 并用 `nearest` 过滤。

## 十一、使用边界

原版代码与素材的版权不属于本项目。以上提取物仅用于本地个人研究与重制参考，**不要提交到仓库、不要随成品分发**；`extracted/` 已在 `.gitignore` 中排除。重制版发布时应替换为自制或已授权素材。
