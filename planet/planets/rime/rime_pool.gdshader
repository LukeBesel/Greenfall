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
uniform bool lake_ice = false;
uniform float frost_from = 0.3;
// The frozen sheet's gloss (low = mirror-bright under a pale sky; a lake wants it duller to read blue).
uniform float frozen_rough = 0.12;
uniform float frozen_spec = 0.6;

varying vec3 lpos;
varying vec2 metres;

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
	// The globe rotates under Lumi. Keep mineral veins and wave centres
	// fixed to each pool, with the same physical scale at every latitude.
	metres = VERTEX.xz * vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[2].xyz));
}

void fragment() {
	// The disc is a unit cylinder: radius 0.5 in local xz.
	float r = length(lpos.xz) * 2.0;
	float fault = vnoise(metres * 0.82);
	float grit = vnoise(metres * 4.7);
	float edge = r + ((fault - 0.5) * 0.32 + (grit - 0.5) * 0.09) * (1.0 - smoothstep(0.82, 1.0, r));
	float water = 1.0 - smoothstep(0.70, 0.78, edge);
	float t = clamp(thaw, 0.0, 1.0);
	vec3 frozen = mix(ice, vec3(0.93, 0.96, 1.0), smoothstep(frost_from, 0.95, edge) * 0.85 + grit * 0.15);
	vec3 col = frozen;
	vec2 slope = vec2(0.0);
	float frost = 0.0;
	if (lake_ice) {
		// Wind-polished blue ice with pale fissures and a dark, displaced lip.
		vec2 p = metres * 0.24 + vec2(fault, grit * 0.12) * 0.18;
		float grain_offset = vnoise(metres * 3.8);
		float vein = vnoise(p) - 0.49 + (grain_offset - 0.5) * 0.011;
		float width = max(fwidth(vein), 0.0008);
		float crack = (1.0 - smoothstep(0.0, width + 0.004, abs(vein))) * min(1.0, 0.006 / width);
		float lip = (1.0 - smoothstep(0.0, width + 0.012, abs(vein + 0.012))) * min(1.0, 0.014 / width);
		float grain = vnoise(metres * vec2(9.0, 22.0));
		float drift = vnoise(metres * vec2(0.37, 1.3) + fault * 0.4);
		frost = smoothstep(0.62, 1.05, drift + (grain - 0.5) * 0.4) * 0.24;
		vec3 sheet = mix(ice * vec3(0.25, 0.42, 0.54), ice * 0.76, fault);
		sheet *= 0.77 + grain * 0.16 + grit * 0.12;
		sheet = mix(sheet * (1.0 - lip * 0.65), vec3(0.78, 0.91, 0.96), crack * (0.25 + grit * 0.4));
		col = mix(sheet, vec3(0.73, 0.85, 0.92), max(frost, smoothstep(frost_from, 0.99, edge)));
		slope = vec2(grit - 0.5, grain - 0.5) * 0.038;
	}
	if (t > 0.0) {
		// Bands of dissolved minerals dry to a pale crust near the snow.
		float strata = smoothstep(0.2, 0.9, sin(edge * 91.0 + 3.0 * grit));
		vec3 rim = mix(sinter, sinter_rust, 0.28 + 0.42 * strata + 0.24 * grit);
		rim = mix(rim, vec3(0.77, 0.84, 0.89), smoothstep(0.84, 1.0, edge));
		vec3 wcol = mix(deep * 0.34, shallow * 0.74, smoothstep(0.14, 0.74, edge));
		wcol *= 0.78 + 0.22 * fault + 0.08 * grit;
		col = mix(frozen, mix(rim, wcol, water), t);
		vec2 vent = metres - vec2(0.55, -0.38);
		float wave = sin(length(vent) * 9.0 - TIME * 2.1 + 1.4 * fault);
		vec2 drift = vec2(vnoise(metres * 2.3 + TIME * vec2(0.31, 0.12)),
			vnoise(metres * 3.4 - TIME * vec2(0.14, 0.27))) - 0.5;
		slope = (drift * 0.16 + vent * wave * 0.042 / max(length(vent), 0.08)) * water * t;
	}
	ALBEDO = col;
	NORMAL_MAP = vec3(0.5 + slope, 1.0);
	ROUGHNESS = mix(mix(0.5, frozen_rough, 1.0 - smoothstep(0.5, 0.9, edge)), mix(0.8, 0.13, water), t);
	ROUGHNESS = mix(ROUGHNESS, 0.85, frost);
	SPECULAR = mix(frozen_spec, 0.55, t);
	EMISSION = col * 0.035 * water * t;
}
