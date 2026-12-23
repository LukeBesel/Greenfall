shader_type spatial;
// [rime fun] The clear plates on the snowcat trail (ice_song.gd): dark, deep ice with a frosted rim, fine
// seams and strings of old bubbles. Where Lumi's foot touches it a soft ring of light runs out through the
// ice and is gone. One material for all plates; the rings are given in the world, so a ring stays in the ice.
render_mode diffuse_burley, specular_schlick_ggx, depth_draw_opaque;

uniform vec3 clear_ice : source_color = vec3(0.17, 0.33, 0.42);
uniform vec3 deep_ice : source_color = vec3(0.03, 0.09, 0.15);
uniform vec3 frost : source_color = vec3(0.72, 0.82, 0.9);
uniform vec3 ring_col : source_color = vec3(0.5, 0.86, 1.0);
uniform vec4 rings[6];        // x, y, z in the world; w: seconds since the step (negative: none)
uniform float ring_s = 1.7;   // a ring's life

varying vec3 wpos;
varying vec2 metres;
varying float rim;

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
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	metres = VERTEX.xz * length(MODEL_MATRIX[0].xyz) + fract(MODEL_MATRIX[3].xz * 0.137) * 40.0;
	rim = UV.x;  // 0 the middle .. 1 the edge
}

void fragment() {
	float cloud = vnoise(metres * 1.3);
	float grit = vnoise(metres * 9.0);
	float seam_n = vnoise(metres * 1.05 + 9.0) - 0.5 + (grit - 0.5) * 0.02;
	float w = max(fwidth(seam_n), 0.001);
	float seam = (1.0 - smoothstep(0.0, w + 0.006, abs(seam_n))) * min(1.0, 0.012 / w);
	// Bubbles, frozen on their way up.
	vec2 bp = metres * 6.0;
	vec2 bc = floor(bp);
	float has = step(0.8, h21(bc)) * smoothstep(0.35, 0.7, cloud);
	float bd = length(fract(bp) - 0.3 - 0.4 * vec2(h21(bc + 3.1), h21(bc + 7.7)));
	float br = 0.07 + 0.13 * h21(bc + 1.3);
	float bubble = has * (1.0 - smoothstep(br * 0.6, br + fwidth(bp.x), bd));
	vec3 col = mix(deep_ice, clear_ice, 0.25 + 0.6 * cloud);
	col = mix(col, frost, seam * 0.5 + bubble * 0.55);
	// The outline: broken in long flat bites, frosted, and the snow lies over it here and there.
	float bite = vnoise(metres * 0.85 + 21.0) * 0.7 + vnoise(metres * 2.6 + 4.0) * 0.3;
	float out_r = rim + (bite - 0.5) * 0.55 + (grit - 0.5) * 0.05;
	float edge = smoothstep(0.62, 0.94, out_r);
	float dust = smoothstep(0.6, 0.95, cloud + (grit - 0.5) * 0.5) * 0.3;
	col = mix(col, frost, max(edge * edge * 0.6, dust));
	float light = 0.0;
	for (int i = 0; i < 6; i++) {
		float t = rings[i].w;
		if (t >= 0.0 && t < ring_s) {
			float d = distance(wpos, rings[i].xyz);
			float k = t / ring_s;
			float r = 0.18 + 1.5 * (1.0 - (1.0 - k) * (1.0 - k));
			float wide = 0.07 + 0.2 * k;
			float band = exp(-pow((d - r) / wide, 2.0));
			float under = exp(-d * d * 5.0) * (1.0 - smoothstep(0.0, 0.45, k)) * 0.5;
			light += (band + under) * smoothstep(0.0, 0.05, k) * (1.0 - k) * (1.0 - k);
		}
	}
	light = min(light, 1.0) * (0.75 + 0.5 * cloud);
	ALBEDO = col;
	// Not a mirror: with a low sun ahead a smooth plate would turn into a white lamp.
	ROUGHNESS = mix(0.42 + 0.14 * grit, 0.85, max(edge, dust));
	SPECULAR = 0.16;
	ALPHA = 1.0 - smoothstep(0.86, 1.03, out_r);
	EMISSION = ring_col * light * 0.62 + clear_ice * 0.03 * (1.0 - edge);
}
