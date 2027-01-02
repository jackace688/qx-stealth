shader_type canvas_item;
// 主菜单插图的遮罩：左侧稍暗保证标题可读，右侧保留更多插图色彩。
uniform vec4 tint : source_color = vec4(0.012, 0.024, 0.040, 1.0);
uniform float left_alpha : hint_range(0.0, 1.0) = 0.52;
uniform float right_alpha : hint_range(0.0, 1.0) = 0.12;

void fragment() {
	float weight = smoothstep(0.0, 0.78, UV.x);
	float alpha = mix(left_alpha, right_alpha, weight);
	COLOR = vec4(tint.rgb, alpha);
}
