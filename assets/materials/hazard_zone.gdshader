shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;
// 0.5 随机危险区地面标记：柔和危险色铺底 + 虚线警示圆环 + 轻微流动/呼吸感。
// 仅使用一张平面网格走屏幕无关的 UV 计算，无贴图采样、无光照，Compatibility 下开销极低。

uniform vec4 fill_color : source_color = vec4(1.0, 0.32, 0.08, 0.34);
uniform vec4 ring_color : source_color = vec4(1.0, 0.42, 0.14, 0.96);
uniform float ring_radius = 0.86;
uniform float ring_width = 0.034;
uniform float dash_count = 38.0;
uniform float fill_strength = 0.62;
uniform float pulse_speed = 2.2;

void fragment() {
	vec2 p = (UV - vec2(0.5)) * 2.0;
	float r = length(p);
	float ang = atan(p.y, p.x);
	float t = TIME * pulse_speed;
	float pulse = 0.88 + 0.12 * sin(t);

	float edge_fade = smoothstep(ring_radius + 0.10, ring_radius - 0.04, r);
	float inner_glow = smoothstep(0.0, ring_radius, r);
	float swirl = 0.86 + 0.14 * sin(ang * 5.0 + r * 9.0 - t * 0.7) * sin(ang * 3.0 - r * 7.0 + t * 0.45);
	float fill_alpha = edge_fade * fill_strength * (0.34 + 0.66 * inner_glow) * swirl * pulse;

	float dash_phase = abs(fract(ang / TAU * dash_count) - 0.5) * 2.0;
	float dash = smoothstep(0.30, 0.52, dash_phase);
	float ring_line = smoothstep(ring_width, 0.0, abs(r - ring_radius)) * dash;
	float halo = exp(-abs(r - ring_radius) * 18.0) * 0.24 * dash;

	vec3 col = mix(fill_color.rgb, ring_color.rgb, clamp(ring_line + halo, 0.0, 1.0));
	float alpha = clamp(fill_alpha * fill_color.a + (ring_line * 0.95 + halo) * ring_color.a, 0.0, 1.0);
	ALBEDO = col * (1.0 + 0.30 * pulse);
	ALPHA = alpha;
}
