shader_type spatial;
render_mode cull_back;

// 训练场地面：世界坐标网格，便于观察移动与碰撞。
uniform vec3 base_color : source_color = vec3(0.105, 0.135, 0.18);
uniform vec3 grid_color : source_color = vec3(0.23, 0.29, 0.37);
uniform float cell_size = 1.5;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz / cell_size;
	vec2 grid = abs(fract(p - 0.5) - 0.5) / fwidth(p);
	float line = 1.0 - min(min(grid.x, grid.y), 1.0);
	ALBEDO = mix(base_color, grid_color, line * 0.55);
	ROUGHNESS = 0.92;
	METALLIC = 0.0;
}
