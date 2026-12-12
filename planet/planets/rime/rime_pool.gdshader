shader_type spatial;
// [planet-rime] Hot-spring pools (planet/planets/rime/env.gd: flattened discs). Per instance
// `thaw`: 0 = frozen over (white-blue ice with a milky rim), 1 = open warm water, turquoise in
// the middle, mineral sinter (cream to rust) at the rim, slow ripples.
render_mode diffuse_burley, specular_schlick_ggx;

instance uniform float thaw = 0.0;
uniform vec3 deep : source_color = vec3(0.05, 0.42, 0.5);
uniform vec3 shallow : source_color = vec3(0.35, 0.8, 0.78);
uniform vec3 sinter : source_color = vec3(0.6, 0.58, 0.54);
uniform vec3 sinter_rust : source_color = vec3(0.46, 0.36, 0.3);
uniform vec3 ice : source_color = vec3(0.72, 0.86, 0.96);
// Where the frost starts whitening the frozen sheet (0..1 of the radius; a lake keeps its blue further out).
uniform float frost_from = 0.3;
// The frozen sheet's gloss (low = mirror-bright under a pale sky; a lake wants it duller to read blue).
uniform float frozen_rough = 0.12;
uniform float frozen_spec = 0.6;

varying vec3 lpos;
varying vec3 wpos;

float h21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	lpos = VERTEX;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// The disc is a unit cylinder: radius 0.5 in local xz.
	float r = length(lpos.xz) * 2.0;
	float edge = r + (vnoise(wpos.xz * 0.6) - 0.5) * 0.25;
	float water = 1.0 - smoothstep(0.76, 0.84, edge);
	vec3 rim = mix(sinter, sinter_rust, smoothstep(0.8, 0.95, edge) * (0.5 + 0.5 * vnoise(wpos.xz * 2.0)));
	// The outer lip melts into the snow so the pool has no hard painted ring.
	rim = mix(rim, vec3(0.86, 0.9, 0.95), smoothstep(0.9, 1.0, edge));
	vec3 wcol = mix(shallow, deep, smoothstep(0.65, 0.0, edge));
	float t = clamp(thaw, 0.0, 1.0);
	vec3 col = mix(rim, wcol, water * t);
	vec3 frozen = mix(ice, vec3(0.93, 0.96, 1.0), smoothstep(frost_from, 0.95, edge) * 0.85 + vnoise(wpos.xz * 1.5) * 0.2);
	col = mix(frozen, col, t);
	float rp = sin(length(wpos.xz - NODE_POSITION_WORLD.xz) * 4.0 - TIME * 1.2) * 0.5 + 0.5;
	vec3 nm = vec3(0.5 + (vnoise(wpos.xz * 1.7 + TIME * 0.3) - 0.5) * 0.25 * water * t, 0.5 + (rp - 0.5) * 0.12 * water * t, 1.0);
	ALBEDO = col;
	NORMAL_MAP = nm;
	ROUGHNESS = mix(mix(0.5, frozen_rough, 1.0 - smoothstep(0.5, 0.9, edge)), mix(0.75, 0.04, water), t);
	SPECULAR = mix(frozen_spec, 0.6, t);
	EMISSION = wcol * 0.06 * water * t;
}
