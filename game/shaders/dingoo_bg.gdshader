shader_type canvas_item;

// 原版主菜单背景：紫蓝底 + 斜向平铺的 DINGOO 水印，整片缓慢滚动
//
// 做法：把屏幕像素坐标按角度旋转，再切成规则的格子，每格里居中放一张水印字标，
// 用 TIME 推进偏移量就成了「一直往斜下方淌」的水印墙。水印图用 dingoo02.png
// （DINGOO 字标，白底已抠成透明），只取它的 alpha 当遮罩，颜色由 mark_color 决定。

uniform sampler2D watermark_tex : repeat_disable, filter_nearest;
uniform vec4 base_color : source_color = vec4(0.322, 0.333, 0.518, 1.0);
uniform vec4 mark_color : source_color = vec4(0.353, 0.380, 0.518, 1.0);
uniform float mark_alpha : hint_range(0.0, 1.0) = 0.9;

uniform vec2 viewport_px = vec2(640.0, 480.0);
uniform vec2 tile_px = vec2(240.0, 122.0);
uniform vec2 mark_px = vec2(96.0, 46.0);
uniform float angle_deg = -28.0;
uniform float speed_px = 7.0;
uniform vec2 drift = vec2(1.0, 0.55);

void fragment() {
	vec2 px = UV * viewport_px;

	// 绕原点旋转，水印条纹才会斜着躺
	float a = radians(angle_deg);
	float ca = cos(a);
	float sa = sin(a);
	vec2 q = vec2(ca * px.x - sa * px.y, sa * px.x + ca * px.y);
	q += normalize(drift) * (TIME * speed_px);

	// 切格子：q 对 tile 取整得到格子号，取小数部分是格子内坐标
	vec2 cell = floor(q / tile_px);
	// 原版是砖缝式错位：奇数行整行右移半格，看起来才不是死板的方阵
	float shift = mod(cell.y, 2.0) * 0.5;
	vec2 f = fract(q / tile_px + vec2(shift, 0.0));
	vec2 local = (f - 0.5) * tile_px / mark_px + 0.5;

	vec4 tex = texture(watermark_tex, local);
	float inside = step(0.0, local.x) * step(local.x, 1.0) * step(0.0, local.y) * step(local.y, 1.0);
	vec3 col = mix(base_color.rgb, mark_color.rgb, tex.a * inside * mark_alpha);
	COLOR = vec4(col, 1.0);
}
