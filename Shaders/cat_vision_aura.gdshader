shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled, fog_disabled;

// A soft cloud of light: dense in the middle, gone at the silhouette.
uniform vec3 color : source_color = vec3(.25, .5, 1.);
uniform float strength = 1.;
varying vec3 local;

float hash(vec3 p) {
	p = fract(p*.3183099+.1);
	p *= 17.;
	return fract(p.x*p.y*p.z*(p.x+p.y+p.z));
}
float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = smoothstep(vec3(0.), vec3(1.), fract(p));
	return mix(mix(mix(hash(i), hash(i+vec3(1,0,0)), f.x), mix(hash(i+vec3(0,1,0)), hash(i+vec3(1,1,0)), f.x), f.y),
		mix(mix(hash(i+vec3(0,0,1)), hash(i+vec3(1,0,1)), f.x), mix(hash(i+vec3(0,1,1)), hash(i+vec3(1,1,1)), f.x), f.y), f.z);
}

void vertex() {
	local = VERTEX;
}

void fragment() {
	float facing = clamp(dot(normalize(NORMAL), VIEW), 0., 1.);
	// Wisps rise through the cloud.
	float wisps = noise(vec3(local.x*7., local.y*4.-TIME*.55, local.z*7.));
	wisps = .55*wisps+.45*noise(vec3(local.x*15., local.y*8.-TIME*.9, local.z*15.));
	float cloud = pow(facing, 2.2)*(.35+1.1*wisps);
	ALBEDO = color*cloud*strength*.62;
}
