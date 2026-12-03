class_name ItemDefs
extends RefCounted

## 道具表。依据：
##   1. help_dis01–07.png（原版帮助页原文，中文 1–5 页 + 英文 ITEM 页）
##      · 开胃片：吞食任何东西分数都有额外增加
##      · 反转星：头尾对调反向移动（本批未做，见 docs/code-notes.md 待办）
##      · 压缩机：穿过可减少蛇身长度
##      · 地震锤：吞食后"底数"更频繁出现（英文页：brings a horde of moles）
##      · 催化针：一段时间内吃小动物蛇身更容易变长
##      · 彩蛋：吞食后随机奖惩
##      · Dingoo：按 DINGOO 顺序吃字母给大额奖励
##   2. docs/code-notes.md 第五/七节（道具槽 40 字节、计时字段、+3 基础分、连吃 count*6+2、
##      SilverStar +50、StomachPill/DigestPill +5、Activator 压帧阈值等）
##   3. assets/sprite/ 里真有画面的贴图（yasuoji/chaojiyasuoji 是纯色键空图，不可用）
##
## 贴图对应关系均为"按画面内容 + 帮助页描述"推定，未逐帧对照原版运行时（除非另注）。

enum Kind {
	FOOD = 1,          ## 白兔（小动物，基础食物，原版开局就有）
	MOLE = 2,          ## 地鼠（地震锤唤来的一群，加分更高）
	APPETIZER = 3,     ## 开胃片（kaiweipian）：一段时间内所有得分额外增加
	GOLD_STAR = 4,     ## 金星（jinxing）：大额加分 + 长 2
	SILVER_STAR = 5,   ## 银星（yinxing）：中额加分 + 长 1
	COLOR_EGG = 6,     ## 彩蛋（caidan）：随机奖惩，并会推进 DINGOO 字母链
	CATALYST = 7,      ## 催化针（cuihuaji）：一段时间内吃动物更容易变长
	HAMMER = 8,        ## 地震锤（hammer）：立刻唤出一群地鼠
	ACTIVATOR = 9,     ## 加速剂（负面）：一段时间内蛇速拉到最快档（每格 2 帧；贴图缺，用膨胀光斑代）
	STOMACH_PILL = 10, ## 胃药（yao1）：立刻解除加速剂
	DIGEST_PILL = 11,  ## 消化药（yao2）：清空连吃计数
	LETTER = 12,       ## DINGOO 字母（用字体绘制，不走贴图）
	REVERSE_STAR = 13, ## 反转星：头尾立刻对调、蛇反向移动（help_dis03 原文）
	COMPRESSOR = 14,   ## 压缩机：立刻缩短蛇身（help_dis03「穿过可适当减少身长」）
	SUPER_COMPRESSOR = 15, ## 超级压缩机：缩得更多，并在一段时间内吃动物不长
	REVIVER = 16,      ## 复活之心：攒一次复活机会，撞死时自动续命
	DREAM_PASSAGE = 17, ## 梦境通道：立刻把蛇头传送到棋盘另一处空地
}

## 状态类道具的持续时间（秒）。原版是帧计数倒计时，这里换算成秒。
const BUFF_APPETIZER := 20.0
const BUFF_CATALYST := 20.0
const BUFF_ACTIVATOR := 12.0
## 开胃片的得分加成（原版只写"额外增加"，倍率为推定）
const APPETIZER_MULT := 1.5
## 催化针：吃动物时额外多长 1 格
const CATALYST_EXTRA_GROW := 1
## 加速剂（原版 `Activator`）不是"长身"，是把每格帧数 `+0x1C70` 压到 2（最快档），
## 结束/吃胃药后回到关卡给的值；换算见 game.gd 的 ACTIVATOR_FRAMES / _apply_speed()
## 超级压缩机的"瘦身"持续时间：这段时间吃动物不长身
const BUFF_SLIM := 8.0
## 压缩机 / 超级压缩机吃下后立刻缩掉的身长
const COMPRESS_SHRINK := 3
const SUPER_COMPRESS_SHRINK := 6

static var _table: Dictionary = {}


static func table() -> Dictionary:
	if not _table.is_empty():
		return _table
	_table = {
		Kind.FOOD: {
			"name": "item.food",
			"frames": _frames(["tuzi_02", "tuzi_03"]),
			"score": 3, "grow": 1, "life": 0.0, "weight": 52, "sfx": "feed_01",
		},
		Kind.MOLE: {
			"name": "item.mole",
			"frames": _frames(["tuboshu_03", "tuboshu_04", "tuboshu_05", "tuboshu_06"]),
			"score": 10, "grow": 1, "life": 8.0, "weight": 0, "sfx": "feed_02",
		},
		Kind.APPETIZER: {
			"name": "item.appetizer",
			"frames": _frames(["kaiweipian_01", "kaiweipian_02"]),
			"score": 0, "grow": 0, "life": 12.0, "weight": 6, "sfx": "feed_01",
		},
		Kind.GOLD_STAR: {
			"name": "item.gold_star",
			"frames": _frames(["jinxing_01", "jinxing_02", "jinxing_03"]),
			"score": 100, "grow": 2, "life": 10.0, "weight": 3, "sfx": "feed_03",
		},
		Kind.SILVER_STAR: {
			"name": "item.silver_star",
			"frames": _frames(["yinxing_01", "yinxing_02", "yinxing_03"]),
			"score": 50, "grow": 1, "life": 8.0, "weight": 5, "sfx": "feed_03",
		},
		Kind.COLOR_EGG: {
			"name": "item.color_egg",
			"frames": _frames(["caidan_01", "caidan_02"]),
			"score": 0, "grow": 0, "life": 14.0, "weight": 6, "sfx": "feed_04",
		},
		Kind.CATALYST: {
			"name": "item.catalyst",
			"frames": _frames(["cuihuaji_01", "cuihuaji_02"]),
			"score": 0, "grow": 0, "life": 12.0, "weight": 6, "sfx": "feed_05",
		},
		Kind.HAMMER: {
			"name": "item.hammer",
			"frames": _frames(["hammer_01", "hammer_02", "hammer_03"]),
			"score": 0, "grow": 0, "life": 10.0, "weight": 4, "sfx": "start",
		},
		Kind.ACTIVATOR: {
			"name": "item.activator",
			"frames": _frames(["pengzhang_h", "pengzhang_s", "pengzhang_ys", "pengzhang_yx"]),
			"score": 0, "grow": 0, "life": 10.0, "weight": 4, "sfx": "feed_02",
		},
		Kind.STOMACH_PILL: {
			"name": "item.stomach_pill",
			"frames": _frames(["yao1_s", "yao1_x", "yao1_y", "yao1_z"]),
			"score": 5, "grow": 0, "life": 12.0, "weight": 4, "sfx": "feed_01",
		},
		Kind.DIGEST_PILL: {
			"name": "item.digest_pill",
			"frames": _frames(["yao2_s", "yao2_x", "yao2_y", "yao2_z"]),
			"score": 5, "grow": 0, "life": 12.0, "weight": 4, "sfx": "feed_02",
		},
		Kind.LETTER: {
			"name": "item.letter",
			"frames": [],
			"score": 40, "grow": 0, "life": 20.0, "weight": 0, "sfx": "feed_03",
		},
		Kind.REVERSE_STAR: {
			# 原版没有留下这张图（导出包里找不到紫/蓝星贴图），这里由 jinxing 的轮廓
			# 逐像素换成紫色调生成 reverse_star_01..03，形制与原版金星一致
			"name": "item.reverse_star",
			"frames": _frames(["reverse_star_01", "reverse_star_02", "reverse_star_03"]),
			"score": 30, "grow": 0, "life": 10.0, "weight": 4, "sfx": "feed_04",
		},
		Kind.COMPRESSOR: {
			# 原版 yasuoji_01/02 在导出包里是空图（alpha 全 0），自制 12×12 压力钳图标
			"name": "item.compressor",
			"frames": _frames(["compressor_01", "compressor_02"]),
			"score": 20, "grow": 0, "life": 10.0, "weight": 5, "sfx": "feed_02",
		},
		Kind.SUPER_COMPRESSOR: {
			# 原版 chaojiyasuoji_01 是纯黑实心图（黑底黑图，无法抠），自制金色款
			"name": "item.super_compressor",
			"frames": _frames(["super_compressor_01", "super_compressor_02"]),
			"score": 40, "grow": 0, "life": 10.0, "weight": 3, "sfx": "feed_02",
		},
		Kind.REVIVER: {
			# 原版导出包里没有复活类贴图（`Reviver` 只在 RTTI 里留了类名），自制红心 2 帧
			"name": "item.reviver",
			"frames": _frames(["reviver_01", "reviver_02"]),
			"score": 30, "grow": 0, "life": 12.0, "weight": 2, "sfx": "feed_05",
		},
		Kind.DREAM_PASSAGE: {
			# 同上：`DreamPassage` 无贴图，自制紫色漩涡 4 帧（a_*/b_* 已确认是地形贴边，不是通道门）
			"name": "item.dream_passage",
			"frames": _frames(["dream_passage_01", "dream_passage_02", "dream_passage_03", "dream_passage_04"]),
			"score": 20, "grow": 0, "life": 10.0, "weight": 2, "sfx": "feed_03",
		},
	}
	return _table


static func def(kind: int) -> Dictionary:
	return table().get(kind, {})


static func name_key(kind: int) -> String:
	return String(def(kind).get("name", ""))


## 可以按权重自然刷出来的道具（地鼠与字母只由事件触发）
static func spawn_weight_total() -> int:
	var total := 0
	for kind in table():
		total += int(def(kind).get("weight", 0))
	return total


static func _frames(names: Array) -> Array:
	var out: Array = []
	for n in names:
		out.append(load("res://assets/sprite/%s.png" % String(n)))
	return out
