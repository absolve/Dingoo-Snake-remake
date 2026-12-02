shader_type canvas_item;

// 欢迎界面滚动背景（纯程序化，不依赖贴图）
//
// 三层叠加：
//   1) 主格纹   —— 按格子尺寸滚动，方向由 grid_speed 控制
//   2) 疏格纹   —— 三格一循环、反向滚，制造纵深视差
//   3) 斜光带   —— 缓慢扫过的一条亮带，模拟掌机屏的反光
// 最后加暗角，把注意力收到画面中心。
//
// 换成原版素材做法：把 pattern_tex 指到一张可平铺的背景图，
// 再把 pattern_mix 调到 1.0，格纹就会压在贴图上面（不需要改代码）。
// 注意项目开启 nearest 过滤（project.godot 的 default_texture_filter=0），
// 所以这套图案会保持像素边缘，不会糊。

uniform vec4 bg_color : source_color = vec4(0.035, 0.050, 0.060, 1.0);
uniform vec4 line_color : source_color = vec4(0.090, 0.280, 0.170, 1.0);
uniform vec4 tint_color : source_color = vec4(0.320, 0.740, 0.400, 1.0);
uniform vec2 virtual_size = vec2(640.0, 480.0);
uniform float cell_px = 16.0;
uniform vec2 grid_speed = vec2(1.0, 0.35);     // 每秒滚过多少格
uniform vec2 ghost_speed = vec2(-0.25, 0.45);
uniform float band_strength : hint_range(0.0, 1.0) = 0.16;
uniform float vignette : hint_range(0.0, 1.0) = 0.60;
uniform sampler2D pattern_tex : source_color, hint_default_black, repeat_enable, filter_nearest;
uniform float pattern_mix : hint_range(0.0, 1.0) = 0.0;
uniform vec2 pattern_scale = vec2(2.0, 2.0);

float grid_mask(vec2 g, float half_width) {
	vec2 f = abs(fract(g) - 0.5);
	vec2 m = step(vec2(0.5 - half_width), f);
	return max(m.x, m.y);
}

void fragment() {
	vec2 px = UV * virtual_size;
	float t = TIME;

	vec2 g1 = (px + t * grid_speed * cell_px) / cell_px;
	float l1 = grid_mask(g1, 0.05) * 0.55;

	vec2 g2 = (px + t * ghost_speed * cell_px) / (cell_px * 3.0);
	float l2 = grid_mask(g2, 0.022) * 0.30;

	float band = sin((px.x + px.y) * 0.012 - t * 1.1);
	band = smoothstep(0.55, 1.0, band) * band_strength;

	vec3 col = bg_color.rgb;
	col += line_color.rgb * l1;
	col += line_color.rgb * l2;
	col += tint_color.rgb * band;

	if (pattern_mix > 0.001) {
		vec2 tuv = UV * pattern_scale + vec2(t * 0.03, t * 0.01);
		col = mix(col, texture(pattern_tex, tuv).rgb, pattern_mix);
	}

	vec2 centered = (UV - 0.5) * vec2(virtual_size.x / virtual_size.y, 1.0);
	float dist = length(centered);
	float dark = smoothstep(0.52, 1.10, dist) * vignette;
	col = mix(col, bg_color.rgb * 0.30, dark);

	COLOR = vec4(col, 1.0);
}
