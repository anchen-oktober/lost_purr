shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D forest_floor : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D leaf_litter : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D gravel : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D route_mask : filter_linear, repeat_disable;
varying vec3 local_pos;
void vertex() { local_pos = VERTEX; }
void fragment() {
 vec2 uv = local_pos.xz * 0.22;
 vec3 earth = texture(forest_floor, uv).rgb;
 vec3 leaves = texture(leaf_litter, uv * 0.8 + vec2(0.23)).rgb;
 vec3 gravel_color = texture(gravel, uv * 1.3).rgb;
 float grain = 0.5 + 0.5 * sin(local_pos.x * 1.8 + sin(local_pos.z * 2.1)) * sin(local_pos.z * 1.4);
 vec3 meadow = earth * vec3(0.78, 1.02, 0.56) + vec3(0.035, 0.07, 0.012) * grain;
 vec3 autumn = earth * vec3(1.02, 0.91, 0.72);
 vec3 surface = mix(autumn, meadow, COLOR.r);
 surface = mix(surface, leaves * vec3(1.0, 0.91, 0.79), COLOR.g * 0.85);
 surface = mix(surface, earth * vec3(0.48, 0.45, 0.34), COLOR.b * 0.75);
 float road = texture(route_mask, (local_pos.xz + vec2(160.0, 140.0)) / vec2(320.0, 280.0)).r;
 ALBEDO = mix(surface, gravel_color * vec3(0.83, 0.82, 0.76), road);
 ROUGHNESS = mix(0.95, 0.99, road);
 SPECULAR = mix(0.18, 0.32, COLOR.b);
}
