shader_type spatial;
render_mode cull_back;

// 训练场地面：世界坐标网格，便于观察移动与碰撞。
uniform vec3 base_color : source_color = vec3(0.18, 0.21, 0.26);
uniform vec3 grid_color : source_color = vec3(0.30, 0.34, 0.40);
uniform float cell_size = 1.5;
uniform sampler2D floor_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float texture_scale = 0.3333333;
uniform float texture_strength = 0.78;
uniform bool use_vertex_color = false;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz / cell_size;
	vec2 grid = abs(fract(p - 0.5) - 0.5) / fwidth(p);
	float line = 1.0 - min(min(grid.x, grid.y), 1.0);
	vec3 tex = texture(floor_texture, world_pos.xz * texture_scale).rgb * 1.7;
	vec3 tint = use_vertex_color ? COLOR.rgb : base_color;
	vec3 base = tint * mix(vec3(1.0), tex, texture_strength);
	ALBEDO = mix(base, grid_color, line * 0.32);
	ROUGHNESS = 0.80 + 0.08 * (1.0 - tex.r);
	METALLIC = 0.0;
}
