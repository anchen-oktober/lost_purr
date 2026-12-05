shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
varying vec3 local_pos;
void vertex() { local_pos = VERTEX; }
void fragment() {
 vec2 p = local_pos.xz;
 float a = sin(p.x * 0.46 + p.y * 0.18 + TIME * 0.55);
 float b = sin(p.y * 0.72 - p.x * 0.16 - TIME * 0.39);
 float ripples = (a + b) * 0.5;
 float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
 NORMAL = normalize(NORMAL + vec3(a * 0.025, b * 0.025, 0.0));
 ALBEDO = mix(vec3(0.105, 0.20, 0.18), vec3(0.25, 0.34, 0.31), clamp(fresnel * 0.6 + ripples * 0.055 + 0.09, 0.0, 1.0));
 METALLIC = 0.18;
 ROUGHNESS = 0.17;
 SPECULAR = 0.9;
}
