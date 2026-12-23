shader_type spatial;
// [late works] The Reef Hall's sea-green panes, slightly curved, each with its own bit of sky. The glazing bars are
// drawn here. UV counts bars both ways, UV2 is metres between them (y 0: upright bars only, UV.x in metres).
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform float night = 0.0;
uniform vec3 tint : source_color = vec3(0.36, 0.72, 0.66);
uniform vec3 glow : source_color = vec3(0.16, 0.74, 0.72);
uniform vec3 hole_a = vec3(0.0);
uniform vec3 hole_b = vec3(0.0);
varying vec3 lp;
float h21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y); }

float line(float d, float hw, float px) {
	float w = max(hw, px * 0.6);
	return (1.0 - smoothstep(w - px * 0.6, w + px * 0.6, d)) * hw / w;
}

void vertex() { lp = VERTEX; }

void fragment() {
	if (lp.y > 6.4 && lp.y < 9.05 && (length(lp.xz - hole_a.xy) < hole_a.z || length(lp.xz - hole_b.xy) < hole_b.z)) { discard; }
	vec2 m = vec2(UV2.x, max(UV2.y, 0.001));
	vec2 px = fwidth(UV) * m;
	vec2 d = abs(fract(UV + 0.5) - 0.5) * m;
	float bar = max(line(d.x, 0.024, px.x), UV2.y > 0.0 ? line(d.y, 0.018, px.y) : 0.0);
	float seed = h21(floor(vec2(UV.x, UV2.y > 0.0 ? UV.y : 0.0)) + 5.0);
	float far = smoothstep(0.1, 0.5, max(px.x, px.y));
	vec3 lean = (vec3(seed, fract(seed * 7.31), fract(seed * 19.7)) - 0.5) * 0.07 * (1.0 - far);
	vec3 nn = normalize(NORMAL + lean);
	float outside = FRONT_FACING ? 1.0 : 0.0;
	float face = clamp(abs(dot(nn, VIEW)), 0.0, 1.0);
	float shine = pow(1.0 - face, 3.0);
	vec3 g = tint * mix(0.86, 1.12, seed);
	vec3 back = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, nn), 0.0)).xyz;
	vec3 sky = mix(vec3(0.5, 0.74, 0.74), vec3(0.16, 0.45, 0.6), clamp(back.y * 1.2, 0.0, 1.0)) * (1.0 - night) * mix(0.03, 0.34, outside);
	float a = mix(0.13, 0.36, outside) + shine * mix(0.25, 0.5, outside);
	// By night the light of the tanks hangs in the panes, brighter low down where the water stands.
	float low = 1.0 - smoothstep(1.0, 8.0, lp.y);
	float hang = night * outside * (0.3 + 0.22 * low + 0.06 * seed) * mix(0.45, 1.0, smoothstep(9.0, 50.0, length(VERTEX)));
	NORMAL = nn;
	vec3 bar_c = vec3(0.72, 0.74, 0.68);
	ALBEDO = mix(g * 0.5, bar_c, bar);
	METALLIC = mix(0.5, 0.0, bar);
	ROUGHNESS = mix(0.07, 0.5, bar);
	SPECULAR = 0.5;
	EMISSION = mix(glow * hang * 2.1 + sky * g * 1.5, bar_c * glow * night * 0.14, bar);
	ALPHA = clamp(mix(a + hang * 0.7, 0.95, bar), 0.0, 1.0);
}
