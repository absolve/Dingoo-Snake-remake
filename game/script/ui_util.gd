class_name UiUtil
extends RefCounted

## 几个页面共用的小工具：标题图按语言换图并 2 倍整数放大

const TITLE_ART := {
	"zh": "res://assets/sprite/titel.png",
	"en": "res://assets/sprite/en/titel.png",
}
const TITLE_ART_FALLBACK := "res://assets/sprite/titel.png"


static func title_art_path() -> String:
	var path := String(TITLE_ART.get(I18n.current_lang, TITLE_ART_FALLBACK))
	return path if ResourceLoader.exists(path) else TITLE_ART_FALLBACK


## 把标题图贴到 rect 上：整数 2 倍、水平居中、顶部 y = top
static func apply_title(rect: TextureRect, view_width: float, top: float, scale_factor: int = 2) -> void:
	var tex: Texture2D = load(title_art_path())
	if tex == null:
		return
	rect.texture = tex
	rect.size = Vector2(tex.get_width() * scale_factor, tex.get_height() * scale_factor)
	rect.position = Vector2(floor((view_width - rect.size.x) * 0.5), top)
