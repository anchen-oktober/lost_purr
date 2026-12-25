shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

void fragment() {
	// Cold reflection of the tiled hall, streaked by condensation.
	float x = UV.x + .18*UV.y + .045*VIEW.x;
	float edge = smoothstep(.39,.51,max(abs(UV.x-.5),abs(UV.y-.5)));
	float band = smoothstep(.015,0.,abs(x-.27)-.009) + .48*smoothstep(.01,0.,abs(x-.305));
	band += .3*smoothstep(.064,0.,abs(x-.89));
	float grit = fract(52.982*fract(dot(FRAGCOORD.xy,vec2(.06711,.005837))));
	float drops = smoothstep(.91,1.,sin(UV.x*674.)*sin(UV.y*13. + UV.x*45.));
	ALBEDO = mix(vec3(.045,.15,.18),vec3(.55,.82,.86),.37*band+.1*grit);
	ALPHA = .115 + .17*edge + .19*band + grit*.04 + .05*drops;
}
