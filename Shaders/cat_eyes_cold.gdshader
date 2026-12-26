shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;

// Turns the solid world and the sky into cold shades. It is drawn before every
// transparent thing, so auras, sight cones and trigger zones keep their colours.
uniform sampler2D screen : hint_screen_texture, filter_nearest, repeat_disable;
// What a neutral grey becomes. Red under green under blue keeps it cold.
uniform vec3 shade = vec3(.32, .95, 1.7);
// How much of the difference between the original colours is left.
uniform float variety : hint_range(0., 1.) = .22;
uniform float amount : hint_range(0., 1.) = 1.;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1., 1.);
}

void fragment() {
	vec3 color = textureLod(screen, SCREEN_UV, 0.).rgb;
	float luma = dot(color, vec3(.25, .6, .15));
	ALBEDO = mix(color, mix(vec3(luma), color, variety)*shade, amount);
}
