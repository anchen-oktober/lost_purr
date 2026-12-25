shader_type spatial;
render_mode unshaded, cull_disabled;

uniform bool wandering = false;
// 0 is whole. A broken rank comes apart in ragged pieces.
instance uniform float torn : hint_range(0., 1.) = 0.;
varying float height;
varying vec3 point;
void vertex() {
	height = VERTEX.y;
	if (wandering) {
		float lag = 1.-smoothstep(.12,1.85,VERTEX.y);
		VERTEX.x += lag*(.061*sin(3.7*VERTEX.y+TIME*1.7)+.04*sin(16.*VERTEX.y-TIME));
		VERTEX.z += lag*.11*cos(TIME+5.2*VERTEX.y);
	}
	point = VERTEX;
	VERTEX += torn*torn*vec3(.5*sin(9.*VERTEX.y),.35*sin(7.*VERTEX.x+5.*VERTEX.y),.5*cos(11.*VERTEX.y));
}
void fragment() {
	float edge = pow(1.-max(0.,dot(normalize(NORMAL),VIEW)),4.);
	if (torn > 0.) {
		vec3 shred = floor(point*vec3(8.,4.5,8.));
		if (fract(sin(dot(shred,vec3(12.99,78.23,37.72)))*43758.5) < torn) discard;
	}
	vec3 dark = vec3(.0015,.003,.009);
	if (wandering) {
		float soot = fract(52.982*fract(dot(FRAGCOORD.xy,vec2(.06711,.005837))));
		if (height < .62 && height < .13*sin(point.x*35.+TIME)+.42*soot) discard;
		dark += vec3(.022,.063,.083)*edge;
	}
	ALBEDO = dark + vec3(.005,.006,.009)*edge + pow(COLOR.rgb,vec3(2.2))*UV.x;
}
