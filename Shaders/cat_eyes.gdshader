shader_type canvas_item;
render_mode unshaded;

// Finishes the view from the cat's head: the fog tint, soft edges and eyelids.
uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
// Vision fog of the level: colour and amount. Auras and lamps shine through it.
uniform vec4 veil = vec4(.16, .36, .34, 0.);
uniform float veil_strength : hint_range(0., 1.) = .5;
uniform float blur = .006;
uniform float vignette : hint_range(0., 1.) = .6;
// 0 leaves the ordinary picture under this layer, 1 shows the cat's eyes.
uniform float seeing = 0.;
uniform float lids : hint_range(0., 1.) = 0.;

void fragment() {
	vec2 p = vec2(UV.x*2.-1., 1.-UV.y*2.);
	vec4 result = vec4(0.);
	if (seeing > .5) {
		// No fovea: a sharp band lies along the horizon and fades outwards.
		float away = smoothstep(.55, 1.35, length(p*vec2(.9, 1.)));
		vec3 color = textureLod(screen, SCREEN_UV, 0.).rgb*2.;
		vec2 reach = vec2(1., SCREEN_PIXEL_SIZE.y/SCREEN_PIXEL_SIZE.x)*blur*away;
		for (int i = 0; i < 8; i++) {
			float turn = float(i)*2.39996;
			color += textureLod(screen, SCREEN_UV+vec2(cos(turn), sin(turn))*reach*sqrt((float(i)+.7)/8.), 0.).rgb;
		}
		color /= 10.;
		float high = max(color.r, max(color.g, color.b));
		float low = min(color.r, min(color.g, color.b));
		float vivid = smoothstep(.55, .85, (high-low)/max(high, .001))*smoothstep(.3, .6, high);
		float lit = smoothstep(.55, .9, high);
		color = mix(color, veil.rgb, veil.a*veil_strength*(1.-max(vivid, lit)));
		color *= 1.-vignette*smoothstep(.8, 1.4, length(p));
		result = vec4(color, 1.);
	}
	// Both lids meet along a slightly curved line.
	float opening = (1.-lids)*(1.55-.45*p.x*p.x);
	float shut = lids <= 0. ? 0. : smoothstep(opening-.16, opening+.02, abs(p.y+.08*lids*(1.-p.x*p.x)));
	result = mix(result, vec4(.006, .009, .01, 1.), shut);
	COLOR = result;
}
