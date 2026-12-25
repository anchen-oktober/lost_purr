shader_type spatial;

// A single surface per authored mesh. Details stay in metres as modules change size.
uniform sampler2D contact : filter_linear, repeat_disable;
uniform vec3 focus = vec3(0.0, -100.0, 0.0);
varying vec3 world;
varying vec3 axis;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	axis = MODEL_NORMAL_MATRIX * NORMAL;
}

float hash(vec2 p) {
	vec3 v = fract(vec3(p.xyx) * vec3(.1031, .1030, .0973));
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.),vec2(1.),fract(p));
	return mix(mix(hash(i), hash(i+vec2(1,0)), f.x), mix(hash(i+vec2(0,1)), hash(i+1.), f.x), f.y);
}

float courses(vec2 uv) {
	uv.x += 0.5 * mod(floor(uv.y), 2.0);
	vec2 edge = abs(fract(uv)-.5);
	float lip = max(edge.x,edge.y);
	return (.85 + hash(floor(uv))*.24) * (1. - .32*smoothstep(.435,.49,lip));
}

void fragment() {
	// Cut a sightline through roofs and tall facades, including when orbiting.
	vec3 sight = CAMERA_POSITION_WORLD - focus;
	float dist = length(sight);
	float along = dot(world-focus,sight)/max(dist,0.01);
	if (!IN_SHADOW_PASS && focus.y > -50. && along > 1.35 && world.y > focus.y+.7) {
		float radial = length(cross(world-focus,sight))/max(dist,0.01);
		float radius = min(3.6,dist*.32)*smoothstep(1.35,4.3,along);
		if (radial < radius && hash(floor(FRAGCOORD.xy)) > smoothstep(radius*.76,radius,radial)) discard;
	}
	vec2 p = abs(axis.y) > .6 ? world.xz : vec2(abs(axis.x)>.6 ? world.z : world.x, world.y);
	float grain = hash(floor(p*145.));
	float value = .94 + .09*grain;
	float wet = 0.;
	int finish = int(round(UV.y));
	if (finish == 1) {
		value *= courses(p * vec2(2.55,5.6)) * (.78+.32*noise(p*1.4));
	} else if (finish == 2 || finish == 3 || finish == 6) {
		float stains = noise(p*.43)*.65 + noise(p*2.5)*.25 + noise(p*6.)*.1;
		wet = smoothstep(.56,.65,stains);
		if (finish == 2) value *= courses(p*vec2(1.55,2.65));
		if (finish == 6) value *= .65 + noise(p*6.)*.6;
		value *= (.89+.3*stains-.3*wet) * texture(contact,world.xz/vec2(136.,112.)).r;
	} else if (finish == 4) {
		value *= .84 + noise(p*vec2(1.4,39.))*.26;
	} else if (finish == 5) {
		value *= .72+.44*noise(p*2.)+.15*step(.94,fract(p.x*2.));
	}
	vec3 paint = pow(COLOR.rgb, vec3(2.2));
	ALBEDO = paint*value;
	ROUGHNESS = mix(.84,.23,wet);
	SPECULAR = mix(.25,.73,wet);
	EMISSION = paint*UV.x;
}
