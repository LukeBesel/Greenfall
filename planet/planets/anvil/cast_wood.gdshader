shader_type spatial;
// Sawn timber of the crates, sleepers and handles (cast_props.gd). COLOR.b carries the way the grain runs
// (thirds: x, y, z) and the board's own tone: see CastProps.board().
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://planet/planets/anvil/cast_lib.gdshaderinc"

uniform vec3 pale : source_color = vec3(0.56, 0.43, 0.29);
uniform vec3 dark : source_color = vec3(0.29, 0.2, 0.13);
uniform vec3 grey : source_color = vec3(0.47, 0.44, 0.4);
uniform float weathered = 0.55;

varying vec3 lp;

void vertex() {
	lp = VERTEX;
}

void fragment() {
	float id = COLOR.b * 3.0;
	float own = fract(id);
	vec3 q = id < 1.0 ? lp.xyz : (id < 2.0 ? lp.yzx : lp.zxy);   // q.x runs along the grain
	q.yz += own * 17.0;
	float wave = n3(vec3(q.x * 0.8, q.yz * 5.0)) * 1.6;
	float ring = fract(length(q.yz * vec2(1.0, 0.55)) * 24.0 + wave * 2.2);
	float line = smoothstep(0.0, 0.55, ring) * (1.0 - smoothstep(0.75, 1.0, ring));
	float fibre = n3(vec3(q.x * 5.0, q.yz * 95.0));
	vec3 c = mix(dark, pale, 0.4 + 0.38 * line + 0.24 * (fibre - 0.5));
	c *= 0.74 + 0.5 * own;
	c = mix(c, grey * (0.75 + 0.45 * fibre), weathered * (0.45 + 0.55 * n3(lp * 2.3 + own * 5.0)));
	c = mix(c, vec3(0.6, 0.47, 0.33), COLOR.r * 0.28);              // bright where corners are knocked
	c *= mix(0.62, 1.0, COLOR.g);
	c *= 1.0 - 0.45 * smoothstep(0.6, 0.8, fbm3(lp * 2.1 + 4.0));   // damp and soot
	ALBEDO = c;
	ROUGHNESS = 0.86 - 0.1 * line;
	SPECULAR = 0.25;
	NORMAL = bumped(VERTEX, NORMAL, (fibre * 0.6 + line * 0.4) * 0.0025);
}
