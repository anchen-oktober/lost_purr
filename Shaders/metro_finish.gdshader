shader_type spatial;

// UV.x controls luminous inlays, UV.y selects a finish.
uniform vec3 cat_position = vec3(0., -99., 0.);
// Per-object: a dead lamp stops glowing, the drained owner loses colour.
instance uniform float lit : hint_range(0., 1.) = 1.;
instance uniform float drained : hint_range(0., 1.) = 0.;
varying vec3 world;
varying vec3 axis;

float grain(vec2 p) {
	vec3 a = fract(p.xyx*vec3(.1031,.11369,.13787));
	a += dot(a, a.yzx + 19.19);
	return fract((a.x+a.y)*a.z);
}
float noise(vec2 p) {
	vec2 k = floor(p);
	vec2 u = smoothstep(vec2(0.),vec2(1.),fract(p));
	return mix(mix(grain(k),grain(k+vec2(1,0)),u.x),
		mix(grain(k+vec2(0,1)),grain(k+vec2(1,1)),u.x),u.y);
}
void vertex() {
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	axis = MODEL_NORMAL_MATRIX*NORMAL;
}
void fragment() {
	// Cut away foreground obstructions for the orbit camera.
	vec3 ray = CAMERA_POSITION_WORLD - cat_position;
	float t = dot(world-cat_position,ray)/max(.01,dot(ray,ray));
	if (cat_position.y > -50. && t>0. && t<1. && world.y>cat_position.y+.22) {
		float d = length(world-cat_position-ray*t);
		if (d < 1.55 && grain(floor(FRAGCOORD.xy))>smoothstep(.55,1.55,d)) discard;
	}
	vec2 p = abs(axis.y)>.62 ? world.xz : vec2(abs(axis.z)>.62 ? world.x : world.z,world.y);
	float detail = grain(floor(p*130.));
	float value = .94+.09*detail;
	float rough = .57;
	int kind = int(round(UV.y));
	if (kind==1 || kind==2) {
		vec2 tile = kind==1 ? p*1.32 : p*vec2(1.6,3.2);
		if (kind==2) tile.x+=.5*mod(floor(tile.y),2.);
		vec2 seam = abs(fract(tile)-.5);
		float edge = max(seam.x,seam.y);
		value *= (.79+.24*grain(floor(tile)))*(1.-.37*smoothstep(.466,.499,edge));
		float damp = noise(p*.63 + .1*noise(p*3.));
		value *= .78+.27*damp+.11*noise(p*5.);
		rough = mix(.26,.67,damp);
	} else if (kind==3) {
		value *= .76 + noise(p*vec2(1.6,30.))*.38;
	} else if (kind==4) {
		rough = .32;
		value *= .8+.26*noise(p*2.);
	} else if (kind>=5) {
		value *= .85+.23*detail;
		rough = .93;
	}
	vec3 paint = pow(COLOR.rgb,vec3(2.2));
	paint = mix(paint,vec3(dot(paint,vec3(.3,.59,.11))*.62),drained);
	ALBEDO = paint*value*mix(.22,1.,UV.x>1. ? lit : 1.);
	ROUGHNESS = rough;
	METALLIC = kind==4 ? .28 : .035;
	EMISSION = paint * UV.x * lit;
}
