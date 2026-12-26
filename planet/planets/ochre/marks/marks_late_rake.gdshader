shader_type spatial;
// A picture raked into slag (raked_slag.gd): furrows that run with every shape, pale sand showing where the
// rake went deep. UV 0..1 over `size` metres, the sandwich's top towards UV.y = 0.
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec2 size = vec2(42.0, 25.0);
uniform float done : hint_range(0.0, 1.0) = 1.0;
uniform vec3 slag = vec3(0.12, 0.1, 0.1);
uniform vec3 pale = vec3(0.5, 0.35, 0.22);
uniform vec3 crust = vec3(0.4, 0.23, 0.11);
uniform vec3 leaf = vec3(0.16, 0.26, 0.09);
uniform vec3 cheese = vec3(0.62, 0.4, 0.1);

float hash21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1, 0)), f.x), mix(hash21(i + vec2(0, 1)), hash21(i + vec2(1, 1)), f.x), f.y);
}
float slab(vec2 p, vec2 c, vec2 h, float r) { vec2 q = abs(p - c) - h + r; return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r; }

void fragment() {
	vec2 p = (UV - 0.5) * size;
	p += (vec2(noise(p * 0.35), noise(p * 0.35 + 9.0)) - 0.5) * 0.5;  // no robot rakes a ruler's line
	float top = slab(p, vec2(0.0, -4.0), vec2(14.0, 3.1), 2.9);
	float leafy = slab(p + vec2(0.0, 0.42 * sin(p.x * 1.25)), vec2(0.0, -0.35), vec2(14.7, 0.75), 0.6);
	float slice = slab(p, vec2(0.0, 1.35), vec2(13.6, 0.85), 0.3);
	float low = slab(p, vec2(0.0, 4.3), vec2(14.0, 2.0), 1.4);
	// Four bites: four different mouths.
	float bite = length(p - vec2(14.6, -5.2)) - 3.1;
	bite = min(bite, length(p - vec2(13.2, -0.9)) - 2.5);
	bite = min(bite, length(p - vec2(14.4, 3.1)) - 2.9);
	bite = min(bite, length(p - vec2(-13.6, -5.4)) - 3.4);
	float all = max(min(min(top, leafy), min(slice, low)), -bite);
	float d = all;       // what the furrows run round
	vec3 tone = slag;
	// Slag glints: flat along the ground its colours drown in it, and only from above is it a picture.
	float high = smoothstep(0.14, 0.42, dot(normalize(NORMAL), normalize(VIEW)));
	float into = 0.0;
	if (all < 0.0) {
		into = 0.55 * high;
		if (top < 0.0) { d = max(top, -bite); tone = crust; }
		else if (leafy < 0.0) { d = leafy; tone = leaf; }
		else if (slice < 0.0) { d = slice; tone = cheese; }
		else { d = max(low, -bite); tone = crust; }
	}
	float furrow = 0.5 + 0.5 * cos(d * 6.2831 / 0.62);
	float far = clamp(fwidth(d) / 0.35, 0.0, 1.0);  // from high up the furrows melt into their mean
	furrow = mix(furrow, 0.5, far);
	float line = 1.0 - smoothstep(0.22, 0.4, abs(all));
	line = max(line, (all < 0.0 ? 1.0 : 0.0) * (1.0 - smoothstep(0.1, 0.26, min(min(abs(top), abs(leafy)), min(abs(slice), abs(low))))));
	float grit = noise(p * 5.0) * 0.5 + noise(p * 13.0) * 0.5;
	vec3 col = mix(slag, tone, into) * mix(0.62, 1.25, furrow) * mix(0.8, 1.2, grit);
	col = mix(col, pale * mix(0.85, 1.1, grit), line * mix(0.3, 1.0, high));
	ALBEDO = col;
	ROUGHNESS = 0.96;
	SPECULAR = 0.15;
	float slope = -sin(d * 6.2831 / 0.62) * (1.0 - far) * 0.55;
	vec2 g = vec2(dFdx(d), dFdy(d));
	NORMAL = normalize(NORMAL + vec3(g / max(length(g), 0.0001) * slope, 0.0) * 0.5);
	// Ragged and round at the corners; nothing is left of it where the sheet ends.
	float rim = -slab((UV - 0.5) * size, vec2(0.0), size * 0.5, 5.0);
	float edge = smoothstep(0.2, 2.4, rim - noise(p * 0.8) * 1.5);
	ALPHA = edge * (1.0 - smoothstep(-0.03, 0.03, UV.x - done * 1.06));
}
