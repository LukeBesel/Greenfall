shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
// The sheet that flies (ochre_fun_events_kite.gd): thin plastic with tape round it and two suns painted
// on by hand. part 1 is its tail, a string of rags (UV.y runs down it).

uniform float air = 1.0;     // 1 flying, 0 lying on the sand
uniform float breath = 0.0;  // lying: a slow swell under it
uniform int part = 0;
uniform vec3 sheet : source_color = vec3(0.62, 0.79, 0.74);
uniform vec3 sun_a : source_color = vec3(0.93, 0.62, 0.13);
uniform vec3 sun_b : source_color = vec3(0.76, 0.24, 0.13);
uniform vec3 tape : source_color = vec3(0.85, 0.82, 0.74);

varying float v_fold;

void vertex() {
	if (part == 0) {
		vec2 p = VERTEX.xz;
		float edge = max(abs(UV.x - 0.5), abs(UV.y - 0.5)) * 2.0;
		float wave = sin(p.x * 2.6 + TIME * 5.0) * 0.07 + sin(p.y * 3.4 - TIME * 6.3) * 0.06;
		float belly = (1.0 - edge * edge) * 0.34;
		float lie = 0.05 + (1.0 - edge) * (0.05 + 0.2 * breath) + sin(p.x * 7.0 + p.y * 3.0) * 0.025 + sin(p.y * 9.0 - p.x * 4.0) * 0.02;
		VERTEX.y += mix(lie, belly + wave * (0.4 + edge), air);
		v_fold = mix(sin(p.x * 7.0 + p.y * 3.0) * 0.5, wave * 6.0, air);
	} else {
		float d = UV.y;
		VERTEX.x += mix(sin(d * 9.0) * 0.4, sin(d * 7.0 - TIME * 4.6) * (0.12 + d * 0.5), air);
		VERTEX.y += mix(0.05, sin(d * 5.0 - TIME * 3.1) * d * 0.4, air);
	}
}

float disc(vec2 p, vec2 c, float r) {
	float a = atan(p.y - c.y, p.x - c.x);
	float wobble = sin(a * 3.0) * 0.012 + sin(a * 7.0 + 1.0) * 0.008;  // a brush, not a compass
	return 1.0 - smoothstep(-0.006, 0.006, length(p - c) - r - wobble);
}

void fragment() {
	vec3 col = sheet;
	if (part == 0) {
		vec2 p = (UV - 0.5) * vec2(1.25, 1.0);
		col *= 0.93 + 0.12 * v_fold * 0.5;
		col = mix(col, sun_a, disc(p, vec2(-0.12, -0.06), 0.2));
		col = mix(col, sun_b, disc(p, vec2(0.22, 0.13), 0.115));
		vec2 e = min(UV, 1.0 - UV) * vec2(1.25, 1.0);
		float band = 1.0 - smoothstep(0.034, 0.037, min(e.x, e.y));
		float brace = 1.0 - smoothstep(0.014, 0.017, abs((UV.x - UV.y) * 0.72));
		float brace2 = 1.0 - smoothstep(0.014, 0.017, abs((UV.x + UV.y - 1.0) * 0.72));
		float hidden = max(disc(p, vec2(-0.12, -0.06), 0.2), disc(p, vec2(0.22, 0.13), 0.115));
		col = mix(col, tape, max(band, max(brace, brace2) * (1.0 - hidden) * 0.8));
	} else {
		float n = floor(UV.y * 7.0);
		col = mod(n, 3.0) < 0.5 ? sun_b : (mod(n, 3.0) < 1.5 ? tape : sun_a);
		float f = fract(UV.y * 7.0);
		float rag = step(0.55, f) * step(abs(UV.x - 0.5), 0.5 - (f - 0.55) * 0.5);
		if (max(rag, 1.0 - step(0.05, abs(UV.x - 0.5))) < 0.5) {
			discard;
		}
	}
	ALBEDO = col;
	ROUGHNESS = 0.75;
	BACKLIGHT = col * 0.55;
}
