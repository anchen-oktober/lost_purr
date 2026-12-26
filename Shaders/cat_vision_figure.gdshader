shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;

// Laid over the ordinary materials: a dark figure with a burning outline.
uniform vec3 color : source_color = vec3(.25, .5, 1.);
uniform float strength = 1.;
uniform float amount : hint_range(0., 1.) = 0.;

void fragment() {
	float rim = pow(1.-clamp(dot(normalize(NORMAL), VIEW), 0., 1.), 2.);
	ALBEDO = color*(.1+1.9*rim*strength);
	ALPHA = amount*mix(.72, 1., rim);
}
