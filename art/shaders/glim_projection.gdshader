shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;

// Signed lateral distance and half-width in UV. COLOR.r runs from the
// lamp to the destination, COLOR.g is 0 for a trail in Juno's cyan. UV2 carries the shape and gesture phase.
void fragment() {
	float shape = UV2.x;
	float phase = UV2.y;
	float x = min(abs(UV.x) / max(UV.y, 0.001), 1.0);
	float y = COLOR.r;
	float aa = clamp(fwidth(x) * 0.5, 0.01, 0.28);
	vec3 ice = vec3(0.055, 0.91, 1.0);
	vec3 gold = vec3(1.0, 0.53, 0.09);
	vec3 light;
	float fade;
	if (shape < 0.5) {
		// Narrow cyan thread with a bright filament and a travelling glint.
		float core = 1.0 - smoothstep(0.11 - aa, 0.17 + aa, x);
		float glint = max(0.0, 1.0 - x * x - abs(y - phase) * 36.0);
		float trail = max(0.0, 1.0 - 2.0 * x - abs(y - phase + 0.088) * 55.0);
		fade = 0.96 * core + 0.54 * pow(1.0 - x, 2.0) + glint + trail;
		light = mix(ice, vec3(0.92, 1.0, 1.0), 0.23 * core + 0.77 * glint + 0.45 * trail);
	} else if (shape < 1.5) {
		// A soft shaft of light that ends just above the first chevron.
		float core = 1.0 - smoothstep(0.0, 0.31 + aa, x);
		float halo = 1.0 - smoothstep(0.09, 0.98, x);
		float reach = phase < 0.0 ? 1.0 : smoothstep(0.0, 0.23, phase);
		float end = 1.0 - smoothstep(0.46 * reach, reach + 0.01, y);
		fade = (0.49 * halo + 0.28 * core) * end * (1.0 - 0.42 * y);
		light = mix(mix(vec3(0.62, 0.97, 1.0), ice, y), mix(vec3(1.0, 0.81, 0.29), gold, y), COLOR.g) + vec3(0.0, 0.09, 0.13) * core;
	} else if (shape < 2.5) {
		// Distance to one arm of a shallow V, reflected at its tip.
		vec2 arm = vec2(0.73, -0.46);
		vec2 p = vec2(x, y - 0.75);
		float d = length(p - arm * clamp(dot(arm,p) / dot(arm,arm), 0.0, 1.0));
		float footprint = clamp(fwidth(d) * 0.55, 0.008, 0.16);
		float body = 1.0 - smoothstep(0.046 - footprint, 0.057 + footprint, d);
		float edge = 1.0 - smoothstep(0.0, 0.12 + footprint, d);
		fade = 0.92 * body + 0.42 * edge + 0.26 * (1.0 - smoothstep(0.0, 0.25, d));
		light = mix(mix(ice, gold, COLOR.g), mix(vec3(0.8, 0.99, 1.0), vec3(1.0, 0.94, 0.65), COLOR.g), body * (1.0 - 0.52 * x));
	} else if (shape < 3.5) {
		// A cut-glass sparkle and two fine corner lights at the point of
		// contact. The surrounding object keeps its own depth and shading.
		float v = abs(y * 2.0 - 1.0);
		float arrival = max(0.0, 1.0 - abs(phase - 1.0) * 8.0);
		float spark = max(0.0, 1.0 - (0.91 - 0.19 * arrival) * (sqrt(x) + sqrt(v)));
		float edge = max(0.0, 1.0 - abs(x + v - 0.81) * 8.0) * smoothstep(0.43, 0.7, x);
		fade = 1.5 * spark + 0.49 * max(0.0, 1.0 - (x + v) * 1.5) + edge;
		light = mix(ice, vec3(1.0), min(1.0, spark + 0.3 * arrival));
	} else {
		// A pin of light in the lens matches the colour it is projecting.
		float r = length(vec2(x, y * 2.0 - 1.0));
		float core = 1.0 - smoothstep(0.1, 0.34, r);
		fade = core + 0.46 * (1.0 - smoothstep(0.0, 1.0, r));
		light = mix(mix(ice, gold, phase), vec3(1.0), 0.78 * core);
	}
	ALBEDO = light;
	EMISSION = light * 0.42;
	ALPHA = min(fade, 1.0) * COLOR.a;
}
