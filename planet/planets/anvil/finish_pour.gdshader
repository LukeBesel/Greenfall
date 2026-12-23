shader_type spatial;
// [anvil-finish] The last pour in the Lava Forge channel and its pool (finish_scene.gd). UV.x =
// metres along the flow, UV.y across. The channel rests as cool crust (`rest`); the pour's bright
// head runs down it to `head` metres, and behind it the melt cools to crust again from the tap
// end, up to `tail` metres (over `fade` m). The melt is one soft field: a hot core down the
// middle that falls off to the banks, a skin of crust that drifts on it and closes as it cools,
// and thin warm cracks in the crust that go out last. No hard cells.
// pool = 1: the pool at the channel's end, one heat for all of it (`pool_heat`).
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 crust_col = vec3(0.075, 0.062, 0.058);
uniform float rest = 0.05;      // heat of the channel before and after the pour
uniform float head = 0.0;       // metres: how far the pour has run
uniform float tail = -30.0;     // metres: how far the cooling has come
uniform float fade = 16.0;      // metres over which the melt cools behind the tail
uniform float seam = 1.0;       // the warm cracks of a channel that has just cooled (0 = out)
uniform float flow = 0.5;       // m/s
uniform float glow = 1.0;
uniform float clock = 0.0;      // the scene's own seconds (stills are the same on every run)
uniform float pool = 0.0;
uniform float pool_heat = 0.0;
uniform float pool_r = 7.5;

float h21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}

float fbm(vec2 p) {
	return vn(p) * 0.55 + vn(p * 2.03 + 11.7) * 0.3 + vn(p * 4.1 + 3.1) * 0.15;
}

// Glowing metal by temperature: dull red, orange, yellow, a pale core.
vec3 ramp(float t) {
	vec3 c = mix(vec3(0.0), vec3(0.5, 0.025, 0.0), smoothstep(0.06, 0.38, t));
	c = mix(c, vec3(1.0, 0.2, 0.02), smoothstep(0.3, 0.62, t));
	c = mix(c, vec3(1.0, 0.52, 0.09), smoothstep(0.58, 0.84, t));
	return mix(c, vec3(1.0, 0.86, 0.5), smoothstep(0.84, 1.12, t));
}

void fragment() {
	float along = UV.x;
	float across = 1.0 - abs(UV.y - 0.5) * 2.0;
	vec2 m = vec2(along, (UV.y - 0.5) * 2.6);
	float heat;
	float fresh = 0.0;
	if (pool > 0.5) {
		m = vec2(UV.x, (UV.y - 0.5) * 15.6);
		across = clamp(1.0 - length(m) / pool_r, 0.0, 1.0);
		heat = pool_heat;
	} else {
		// The head is a soft tongue, a little ahead mid-channel; the cooling creeps in from the banks.
		float arrived = 1.0 - smoothstep(head - 2.5, head + 0.6, along - across * 1.6 + vn(vec2(along * 0.6, UV.y * 3.0)) * 1.2);
		float kept = smoothstep(tail - fade, tail, along + (across - 0.5) * 3.0);
		heat = mix(rest, 1.0, arrived * kept);
		// Fresh melt right behind the head has hardly any crust yet.
		fresh = arrived * kept * (1.0 - smoothstep(2.0, 20.0, head - along));
	}
	float core = smoothstep(0.0, 0.85, across);
	if (pool > 0.5) {
		core = mix(0.3, 0.72, core);  // one heat for the pool: no bare hot patch in its middle
	}
	vec2 p = m - vec2(clock * flow * mix(0.2, 1.0, heat) * (1.0 - pool), 0.0);
	vec2 w = p + (vec2(fbm(p * 0.32 + 4.0), fbm(p * 0.32 + 21.0)) - 0.5) * 2.6;
	w += (pool > 0.5 ? 1.0 : 0.0) * vec2(sin(clock * 0.11), cos(clock * 0.09)) * 0.6;
	float field = fbm(w * (pool > 0.5 ? vec2(0.95, 1.1) : vec2(0.42, 0.75)));  // the pool's crust breaks into many plates
	float fine = fbm(w * 1.9 + 9.0);
	// Crust: a little on a running pour, all of it once the melt is cold; first along the banks.
	float amt = mix(1.12, 0.3, heat) + (1.0 - core) * 0.34 - fresh * 0.3;
	float soft = pool > 0.5 ? 0.17 : 0.11;
	float crust = smoothstep(1.0 - amt - soft, 1.0 - amt + soft, field * 0.8 + fine * 0.2);
	float crack = 1.0 - smoothstep(0.0, 0.045, abs(fbm(w * 0.85 + 31.0) - 0.5));
	float pulse = 0.95 + 0.05 * sin(clock * 0.8 + along * 0.35);
	float t_melt = heat * (0.52 + 0.56 * core) * (0.86 + 0.28 * fine) * pulse + fresh * 0.16 * core;
	float t_crust = heat * 0.2 + crack * (0.46 * heat + 0.3 * seam * (1.0 - heat) * core);
	float temp = mix(t_melt, t_crust, crust);
	vec3 rock = crust_col * (0.65 + 0.7 * fine) + vec3(0.03, 0.012, 0.006) * field;
	ALBEDO = mix(vec3(0.1, 0.03, 0.015), rock, crust);
	ROUGHNESS = mix(0.3, 0.88, crust);
	SPECULAR = 0.45;
	EMISSION = ramp(temp) * glow * (1.0 + 0.9 * smoothstep(0.8, 1.1, temp));
}
