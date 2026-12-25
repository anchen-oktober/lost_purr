shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D forest_floor : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D leaf_litter : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D stony_soil : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D gravel : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D asphalt : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D soil_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D asphalt_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D surface_mask : repeat_disable, filter_linear_mipmap;
uniform vec2 terrain_origin = vec2(-256.0);
uniform float terrain_width = 512.0;

varying vec2 ground_position;
varying float grade;

vec2 turn(vec2 p) {
	return mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p;
}

void vertex() {
	ground_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	grade = 1.0 - NORMAL.y;
}

void fragment() {
	vec2 p = ground_position;
	vec2 broad = turn(p) * 0.087 + vec2(0.18, 0.69);
	vec2 detail = p * 0.42 + vec2(sin(p.y * 0.41), cos(p.x * 0.37)) * 0.13;
	vec3 forest = mix(texture(forest_floor, broad).rgb, texture(forest_floor, detail).rgb, 0.61);
	vec3 leaf = mix(texture(leaf_litter, turn(detail) * 0.83).rgb, texture(leaf_litter, p * 0.16).rgb, 0.29);
	vec3 stone = mix(texture(stony_soil, detail * 0.93).rgb, texture(stony_soil, broad).rgb, 0.36);
	vec4 cover = texture(surface_mask, (p - terrain_origin) / terrain_width);

	float mottling = 0.5 + 0.22 * sin(dot(p, vec2(0.13, 0.18)))
		+ 0.18 * sin(p.x * 0.31 + cos(p.y * 0.38));
	float edge = (texture(forest_floor, detail * 1.17).r - 0.18) * 0.55;
	float paved = smoothstep(0.12, 0.88, cover.r + edge * cover.r * (1.0 - cover.r) * 4.0);
	float shingle = smoothstep(0.08, 0.87, cover.g + edge * cover.g * (1.0 - cover.g) * 3.0);
	float dry = clamp(COLOR.r * 0.8 + mottling * 0.32, 0.0, 1.0);
	float rocky = smoothstep(0.029 + mottling * 0.012, 0.13, grade)
		* (0.49 + 0.31 * COLOR.r);
	float wet = clamp(COLOR.b * (1.15 - mottling) + cover.b * 0.27, 0.0, 0.83);

	vec3 meadow = forest * vec3(0.56, 0.91, 0.54) + vec3(0.015, 0.039, 0.012);
	vec3 straw = forest * vec3(0.94, 0.86, 0.55) + vec3(0.049, 0.036, 0.013);
	vec3 loam = mix(forest * vec3(0.86, 0.69, 0.54), stone * vec3(0.68, 0.53, 0.39), 0.44);
	float furrows = smoothstep(0.94, 0.98, cover.b) * sin(TAU * (p.y * 0.92 + 0.05 * sin(p.x * 0.6)));
	loam *= 1.0 + furrows * 0.19;
	vec3 ground = mix(meadow, straw, dry) * (0.84 + mottling * 0.27);
	ground = mix(ground, loam, cover.b * 0.91);
	vec3 damp = loam * vec3(0.57, 0.55, 0.49);
	damp = mix(damp, meadow * vec3(0.69, 0.88, 0.61), COLOR.b * 0.8);
	ground = mix(ground, damp, wet);
	ground = mix(ground, stone * vec3(0.84, 0.77, 0.63), rocky);
	float litter = max(cover.a, COLOR.g * (0.35 + 0.5 * mottling));
	ground = mix(ground, leaf * vec3(0.89, 0.79, 0.62), litter * (1.0 - 0.56 * rocky));

	vec3 lane = mix(texture(gravel, detail * 1.23).rgb, stone, 0.26) * vec3(0.79, 0.73, 0.63);
	vec3 tarmac = mix(texture(asphalt, p * 0.27).rgb, texture(asphalt, broad).rgb, 0.31)
		* (0.71 + mottling * 0.28);
	tarmac = mix(tarmac, loam, (1.0 - paved) * 0.26);
	ALBEDO = mix(mix(ground, lane, shingle), tarmac, paved);
	NORMAL_MAP = mix(texture(soil_normal, p * 0.58).rgb, texture(asphalt_normal, p * 0.27).rgb, paved);
	NORMAL_MAP_DEPTH = mix(mix(0.27, 0.55, max(rocky, shingle)), 0.38, paved);
	ROUGHNESS = mix(mix(0.95, 0.75, wet), 0.91, paved);
	SPECULAR = mix(0.19, 0.29, max(wet, paved));
}
