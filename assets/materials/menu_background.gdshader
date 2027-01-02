shader_type canvas_item;
// 主菜单动态背景（方案 A）：深色流动渐变 + 透视网格 + 斜向扫描光带 + 漂浮微粒。
// 全部由数学函数生成，不加载贴图，Compatibility 渲染器可用；低画质时 animate=0 静止。

uniform float speed = 0.28;
uniform float animate = 1.0;
uniform float intensity = 1.0;
uniform vec4 deep_color : source_color = vec4(0.012, 0.020, 0.038, 1.0);
uniform vec4 mid_color : source_color = vec4(0.032, 0.072, 0.130, 1.0);
uniform vec4 accent_color : source_color = vec4(0.16, 0.42, 0.56, 1.0);
uniform vec4 grid_color : source_color = vec4(0.26, 0.56, 0.72, 1.0);
uniform vec4 particle_color : source_color = vec4(0.55, 0.82, 1.0, 1.0);
uniform float scan_strength = 0.14;
uniform float grid_strength = 0.22;
uniform float particle_strength = 0.5;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	float aspect = 1.7778;
	vec2 p = (UV - 0.5) * vec2(aspect, 1.0);
	float t = TIME * speed * animate + 3.0;

	// 缓慢流动的深色渐变。
	float flow = 0.5 + 0.5 * sin(p.x * 2.1 + t * 0.55 + sin(p.y * 2.8 - t * 0.7) * 1.2);
	float depth = smoothstep(-0.55, 0.6, p.y);
	vec3 col = mix(deep_color.rgb, mid_color.rgb, clamp(flow * 0.55 + depth * 0.45, 0.0, 1.0));
	float glow = 0.5 + 0.5 * sin(p.x * 1.6 - p.y * 1.9 + t * 0.45 + sin(t * 0.3) * 0.6);
	col = mix(col, accent_color.rgb, smoothstep(0.55, 1.0, glow) * 0.16 * intensity);

	// 下半屏透视网格（地平线附近淡出，避免闪烁）。
	float horizon = 0.55;
	if (UV.y > horizon) {
		float dy = (UV.y - horizon) / (1.0 - horizon);
		float z = 1.0 / (dy * 1.15 + 0.08);
		vec2 gp = vec2((UV.x - 0.5) * z * 1.45, z * 0.85 + t * 0.85);
		vec2 g = abs(fract(gp) - 0.5);
		float line = 1.0 - smoothstep(0.0, 0.035, min(g.x, g.y));
		float fade = smoothstep(0.0, 0.22, dy) * (1.0 - smoothstep(0.7, 1.0, dy) * 0.35);
		col += grid_color.rgb * line * fade * grid_strength * intensity;
	}

	// 斜向扫描光带。
	float scan = abs(fract(UV.x * 0.95 + UV.y * 0.55 - t * 0.12) - 0.5);
	float scan_band = 1.0 - smoothstep(0.0, 0.085, scan);
	col += accent_color.rgb * scan_band * scan_strength * (0.35 + 0.65 * intensity);

	// 漂浮微粒（每格最多一颗，随机大小与闪烁相位）。
	vec2 pg = vec2(UV.x * aspect, UV.y) * 22.0;
	vec2 id = floor(pg);
	vec2 f = fract(pg) - 0.5;
	float rnd = hash21(id);
	vec2 offset = vec2(hash21(id + 13.7), hash21(id + 71.3)) - 0.5;
	float size = mix(0.045, 0.095, hash21(id + 3.1));
	float star = 1.0 - smoothstep(0.0, size, length(f - offset * 0.65));
	float twinkle = 0.55 + 0.45 * sin(t * 2.0 + rnd * 37.0);
	col += particle_color.rgb * star * step(0.82, rnd) * twinkle * particle_strength * intensity;

	// 暗角与中心压暗，保证标题/按钮文字清晰。
	float vignette = 1.0 - smoothstep(0.25, 0.95, length(p * vec2(1.02, 1.22)));
	col *= mix(0.55, 1.0, vignette);
	vec2 centered = p * vec2(0.85, 1.05);
	float center_dim = 1.0 - smoothstep(0.12, 0.72, length(centered));
	col = mix(col, deep_color.rgb, center_dim * 0.16 * intensity);

	// 少量抖动，减轻深色渐变的色带。
	col += (hash21(floor(FRAGCOORD.xy)) - 0.5) * 0.012;
	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}
