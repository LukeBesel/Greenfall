shader_type spatial;
// [anvil-finish] The last pour in the Lava Forge channel (finish_scene.gd). Same melt and crust as
// anvil_lava.gdshader (UV.x = metres along the flow, UV.y across), but the heat is local: the
// channel rests as cool crust (`rest`), the pour's bright head runs down it to `head` metres, and
// behind it the melt cools to crust again from the tap end, up to `tail` metres (over `fade` m).
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 hot_col = vec3(1.0, 0.26, 0.04);
uniform vec3 core_col = vec3(1.0, 0.55, 0.16);
uniform vec3 crust_col = vec3(0.05, 0.035, 0.03);
uniform float rest = 0.08;      // heat of the channel before and after the pour
uniform float head = 0.0;       // metres: how far the pour has run
uniform float tail = -30.0;     // metres: how far the cooling has come
uniform float fade = 16.0;      // metres over which the melt cools behind the tail
uniform float seam = 1.0;       // the thin warm seam of a restored channel (0 = out)
uniform float flow = 0.35;      // m/s
uniform float glow = 1.7;
uniform float clock = 0.0;      // the scene's own seconds (stills are the same on every run)

vec2 h22(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}

float edge(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = h22(i + g);
			float d = length(g + o - f);
			if (d < d1) { d2 = d1; d1 = d; } else if (d < d2) { d2 = d; }
		}
	}
	return d2 - d1;
}

float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = h22(i).x;
	float b = h22(i + vec2(1, 0)).x;
	float c = h22(i + vec2(0, 1)).x;
	float d = h22(i + vec2(1, 1)).x;
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	float along = UV.x;
	float across = 1.0 - abs(UV.y - 0.5) * 2.0;
	// The head is a soft tongue, a little ahead mid-channel; the cooling creeps in from the banks.
	float arrived = 1.0 - smoothstep(head - 2.5, head + 0.6, along - across * 1.6 + vn(vec2(along * 0.6, UV.y * 3.0)) * 1.2);
	float kept = smoothstep(tail - fade, tail, along + (across - 0.5) * 3.0);
	float heat = mix(rest, 1.0, arrived * kept);
	vec2 p = vec2(along - clock * flow * mix(0.3, 1.0, heat), UV.y * 4.0);
	float e = edge(p * 0.55 + vec2(vn(p * 0.3) * 1.5, 0.0));
	float e2 = edge(p * 1.6 + 7.0);
	// Fresh melt right behind the head has hardly any crust yet.
	float fresh = arrived * kept * (1.0 - smoothstep(2.0, 18.0, head - along));
	float crust_amt = mix(0.6, 0.95, 1.0 - heat) + (1.0 - across) * 0.4 - fresh * 0.42;
	float seam_line = 1.0 - smoothstep(0.0, mix(0.05, 0.24, 1.0 - crust_amt * 0.8), e);
	float plate = smoothstep(0.05, 0.25, e) * step(vn(p * 0.8 + 3.0), crust_amt + 0.15);
	float melt = clamp(1.0 - plate + seam_line * 0.8, 0.0, 1.0);
	float hot = melt * (0.6 + 0.4 * across) * (0.8 + 0.2 * sin(clock * 1.3 + p.x * 0.7));
	vec3 crust = crust_col * (0.7 + 0.6 * vn(p * 3.0)) + vec3(0.06, 0.02, 0.01) * (1.0 - smoothstep(0.0, 0.12, e2));
	ALBEDO = mix(crust, vec3(0.12, 0.025, 0.01), melt * heat);
	ROUGHNESS = mix(0.35, 0.8, plate);
	SPECULAR = 0.5;
	vec3 em = mix(hot_col, core_col, smoothstep(0.6, 1.0, hot * across)) * hot * heat * glow * (1.0 + 0.5 * fresh);
	em += hot_col * (1.0 - smoothstep(0.0, 0.06, abs(UV.y - 0.5) + (vn(p * 2.0) - 0.5) * 0.08)) * (1.0 - heat) * 0.8 * seam;
	EMISSION = em;
}
