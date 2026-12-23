shader_type spatial;
// The weather balloons' skin (balloons_props.gd): a thin envelope the light comes through. fill 0 = a
// limp heap on the launch ring, about 0.5 = a bulb on a long loose neck, 1 = full. UV.x goes round the
// balloon, UV.y from the neck up to the crown.
render_mode cull_back, diffuse_lambert_wrap, specular_schlick_ggx, shadows_disabled;  // its own shadow would lie on it in teeth

uniform vec3 col : source_color = vec3(0.93, 0.88, 0.78);
uniform vec3 band : source_color = vec3(0.86, 0.42, 0.16);
uniform float fill = 1.0;
uniform float lamp = 0.0;  // a small light inside, near the neck
uniform float phase = 0.0;

varying float slack;

void vertex() {
	float t = UV.y;
	float a = UV.x * TAU;
	slack = 1.0 - clamp(fill, 0.0, 1.0);
	// Gas gathers in the crown: the lower part stays a loose stem until the balloon is nearly full.
	float full_from = slack * 1.15 - 0.1;
	float round_ = mix(0.16 + 0.1 * t, 1.0, smoothstep(full_from - 0.3, full_from + 0.3, t + 0.35 * fill));
	float up = smoothstep(0.02, 0.55, fill);
	float wide = mix(1.1, round_, up);
	float folds = sin(a * 7.0 + t * 3.0) * 0.6 + sin(a * 12.0 - t * 5.0) * 0.4;
	wide *= 1.0 + folds * 0.16 * slack;
	vec3 p = VERTEX;
	p.xz *= wide;
	p.y *= mix(0.1, 1.0, up);
	p.y += (1.0 - up) * 0.12 * (0.5 + 0.5 * sin(a * 3.0 + 1.0)) * sin(t * PI);
	// A slow breath runs over the skin.
	p += NORMAL * sin(TIME * 1.1 + phase + t * 4.0 + a) * (0.006 + 0.02 * slack);
	VERTEX = p;
	vec3 side = normalize(vec3(-sin(a), 0.0, cos(a)));
	NORMAL = normalize(NORMAL + side * cos(a * 7.0 + t * 3.0) * 0.45 * slack);
}

void fragment() {
	float gore = abs(fract(UV.x * 10.0) - 0.5) * 2.0;  // 1 on a seam
	float px = fwidth(UV.x) * 20.0;  // a thin line far off would break up into dots
	float seam = smoothstep(0.96 - px, 0.985, gore) * clamp(0.05 / max(px, 0.001), 0.0, 1.0) * smoothstep(0.02, 0.12, 1.0 - UV.y);
	float belt = smoothstep(0.30, 0.31, UV.y) * (1.0 - smoothstep(0.40, 0.41, UV.y));
	float cap = 1.0 - smoothstep(0.09, 0.1, UV.y);
	vec3 c = mix(col, band, max(belt, cap));
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	// Seen edge on the skin is twice as deep: more colour, less light.
	c = mix(c * c * 0.86, c, smoothstep(0.0, 0.65, face));
	c *= 1.0 - 0.3 * seam;
	ALBEDO = c * 0.66;
	ROUGHNESS = 0.55;
	SPECULAR = 0.35;
	BACKLIGHT = c * 0.5 * (1.0 - 0.4 * seam);
	float inside = exp(-pow((UV.y - 0.22) * 2.6, 2.0));
	EMISSION = lamp * c * vec3(1.0, 0.62, 0.3) * (0.16 + 0.95 * inside * (0.35 + 0.65 * face)) * (1.0 - 0.35 * seam);
}
