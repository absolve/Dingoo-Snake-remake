extends Node

## 国际化单例——语言表走 Godot 自带的 CSV 翻译，和 boxHead-remake 同一套做法
##
## 语言表在 res://lang/lang.csv，表头是 keys,en,zh；Godot 导入时自动生成
## lang.en.translation / lang.zh.translation，并在 project.godot 的
## [internationalization] → locale/translations 里登记，运行期由 TranslationServer 管。
##
## 加语言的做法：在 lang.csv 后面加一列（表头写对应 locale，比如 jp），
## 然后在 project.godot 里把 res://lang/lang.jp.translation 加进 locale/translations，
## 最后把 LANGS / LANG_NAMES 里登记一下即可，不用改任何取词代码。
##
## 脚本里怎么用：
##   I18n.t("menu.start")                 # 当前语言的文案
##   I18n.t("hud.score", [score])         # 表里写 "分数 %d"，这里做格式化
##   I18n.set_lang("en")                  # 切语言：TranslationServer.set_locale + 存档 + 发信号
##   I18n.language_changed.connect(fn)    # 手动 set 文案的页面接这个信号刷新
##
## 静态 Label 若开了 auto_translate，Godot 会在切 locale 时自动重翻；
## 本项目页面基本是代码里 set 文案（菜单项是运行时拼的），所以统一接信号自己刷。

signal language_changed(lang: String)

const LANGS := ["zh", "en"]
const LANG_NAMES := {"zh": "中文", "en": "English"}
const DEFAULT_LANG := "zh"
const CONFIG_PATH := "user://settings.cfg"
const CONFIG_SECTION := "i18n"
const CONFIG_KEY := "language"

var current_lang: String = DEFAULT_LANG


func _ready() -> void:
	current_lang = _read_saved_lang()
	TranslationServer.set_locale(current_lang)


func set_lang(lang: String) -> void:
	var target := _normalize(lang)
	if target == "":
		push_warning("i18n: 不支持的语言 %s" % lang)
		return
	if target == current_lang:
		TranslationServer.set_locale(target)
		return
	current_lang = target
	TranslationServer.set_locale(target)
	_save_lang(target)
	language_changed.emit(target)


func toggle_lang() -> String:
	var idx := LANGS.find(current_lang)
	set_lang(LANGS[(idx + 1) % LANGS.size()])
	return current_lang


## 当前语言的自称，用来显示在切换按钮上
func lang_label() -> String:
	return String(LANG_NAMES.get(current_lang, current_lang))


## 取文案：交给 TranslationServer，查不到就回退成 key 本身（方便一眼看出漏翻）
func t(key: String, args: Array = []) -> String:
	var text := TranslationServer.translate(key)
	if text.is_empty() or text == key:
		return key
	if args.is_empty():
		return text
	return text % args


## 带占位符又拿不准参数个数时的安全版本：占位符数量对不上就原样返回
func t_safe(key: String, args: Array = []) -> String:
	var text := t(key)
	if text == key:
		return text
	var placeholders := text.count("%")
	if placeholders != args.size():
		return text
	return text % args


## 兼容旧写法：zh_CN → zh、en_US → en；不认识返回空串
func _normalize(lang: String) -> String:
	if LANGS.has(lang):
		return lang
	if lang.begins_with("zh"):
		return "zh"
	if lang.begins_with("en"):
		return "en"
	return ""


func _read_saved_lang() -> String:
	var cfg := ConfigFile.new()
	if cfg.load(CONFIG_PATH) != OK:
		return DEFAULT_LANG
	var lang := _normalize(String(cfg.get_value(CONFIG_SECTION, CONFIG_KEY, DEFAULT_LANG)))
	return lang if lang != "" else DEFAULT_LANG


func _save_lang(lang: String) -> void:
	var cfg := ConfigFile.new()
	cfg.load(CONFIG_PATH)  # 文件不存在就保留空配置，下次写入会新建
	cfg.set_value(CONFIG_SECTION, CONFIG_KEY, lang)
	cfg.save(CONFIG_PATH)
