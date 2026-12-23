shader_type spatial;
// The floor of the casting yard (cast_props.gd): concrete in 4 m bays, swept but stained for good. Sand
// lies round the moulds, the slab is scorched by the cupola and along the ladle's track, oil under the
// crane's rails. Measured from the middle of the yard.
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://planet/planets/anvil/cast_lib.gdshaderinc"

uniform sampler2D conc_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D conc_nrm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D conc_arm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 furnace = vec2(-3.0, -4.0);
uniform vec2 mould = vec2(8.0, 0.0);
uniform float track_z = -4.2;
uniform float rail_z = 9.0;

varying vec3 lp;
varying vec3 ln;

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
}

void fragment() {
	vec2 g = abs(ln.y) > 0.5 ? lp.xz : vec2(lp.x + lp.z, lp.y);
	vec2 bay = g / vec2(4.0, 3.75) + 0.5;
	vec2 id = floor(bay);
	vec2 f = abs(fract(bay) - 0.5) * vec2(4.0, 3.75);
	float joint = min(2.0 - f.x, 1.875 - f.y);
	float own = h21(id + 7.0);
	vec2 uv = g * 0.33 + own * 3.7;
	vec3 c = texture(conc_alb, uv).rgb;
	vec3 arm = texture(conc_arm, uv).rgb;
	float big = fbm(g * 0.33 + 2.0);
	float mid = fbm(g * 1.7 + 8.0);
	float fine = vn(g.yx * 31.0 + mid * 5.0) * 0.5 + vn((g + g.yx * vec2(0.6, -0.6)) * 83.0) * 0.5;
	c *= vec3(0.6, 0.56, 0.51) * (0.82 + 0.26 * own) * (0.76 + 0.46 * big);
	float rough = arm.g;
	// Hair cracks across some bays.
	float crack = 1.0 - smoothstep(0.0, 0.0045, abs(fbm(g * 0.7 + own * 9.0) - 0.5 + (vn(g * 7.0) - 0.5) * 0.03));
	crack *= step(0.72, own) * smoothstep(0.35, 0.6, vn(g * 0.9 + 3.0));
	c *= 1.0 - 0.42 * crack;
	// Red dust drifts in from the edges and lies along the joints.
	float edge = smoothstep(5.0, 0.0, min(22.0 - abs(lp.x), 15.0 - abs(lp.z)) + (mid - 0.5) * 6.0);
	float red = max(edge * 0.75, smoothstep(0.56, 0.86, big + mid * 0.25) * 0.3);
	red = max(red, smoothstep(0.16, 0.02, joint) * 0.6);
	c = mix(c, vec3(0.235, 0.15, 0.108) * (0.75 + 0.5 * fine), red);
	// Scorch by the cupola and under the pour.
	float df = length(g - furnace);
	float dt = max(abs(g.y - track_z), max(-1.5 - g.x, g.x - 12.4));
	float scorch = smoothstep(4.6, 1.4, df + (mid - 0.5) * 3.0);
	scorch = max(scorch, smoothstep(1.5, 0.2, dt + (mid - 0.5) * 1.4) * 0.72);
	c = mix(c, vec3(0.052, 0.046, 0.043) * (0.7 + 0.8 * mid), scorch * 0.82);
	// Dark moulding sand round the moulds, in tongues where it was swept.
	float dm = length((g - mould) * vec2(0.86, 1.0));
	float sand = smoothstep(6.4, 3.2, dm + (mid - 0.5) * 4.6 + (fine - 0.5) * 0.5);
	c = mix(c, vec3(0.135, 0.098, 0.072) * (0.62 + 0.75 * fine), sand * 0.9);
	// Oil under the crane's rails and in old drips.
	float oil = smoothstep(0.75, 0.1, abs(abs(g.y) - rail_z) + (mid - 0.5) * 1.0) * 0.55;
	oil = max(oil, smoothstep(0.68, 0.86, fbm(g * 0.8 + 41.0) + (mid - 0.5) * 0.12) * 0.4);
	oil *= 1.0 - sand;
	c = mix(c, vec3(0.04, 0.036, 0.034), oil * 0.75);
	rough = mix(rough, 0.42, oil * 0.6);
	// The joints themselves, tarred.
	c = mix(c, vec3(0.045), (1.0 - smoothstep(0.012, 0.03, joint)) * 0.85 * (1.0 - sand));
	// Worn yellow edges of the walkway on the open side.
	float line = 1.0 - smoothstep(0.055, 0.065, min(abs(g.y - 6.9), abs(g.y - 5.7)));
	line *= step(-9.4, g.x) * step(g.x, 3.6) * smoothstep(0.4, 0.56, mid + fine * 0.12);
	c = mix(c, vec3(0.5, 0.33, 0.07) * (0.7 + 0.4 * fine), line * 0.75 * step(0.5, ln.y));
	ALBEDO = c;
	ROUGHNESS = clamp(mix(rough, 0.95, max(sand, red * 0.7)), 0.3, 1.0);
	SPECULAR = 0.35;
	vec3 tn = texture(conc_nrm, uv).xyz * 2.0 - 1.0;
	NORMAL = bumped(VERTEX, NORMAL, sand * (fine * 0.006 + mid * 0.03) + mid * 0.006 - 0.012 * (1.0 - smoothstep(0.0, 0.05, joint)) - crack * 0.003);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(tn.x, 0.0, -tn.y, 0.0)).xyz * 0.45 * (1.0 - sand) * abs(ln.y));
}
