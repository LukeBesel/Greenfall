shader_type spatial;
// [planet-anvil] Molten slag in Anvil's forge channels and pools. UV.x runs along the flow (metres),
// UV.y across (0..1). Dark crust plates drift on a glowing melt; the melt is hottest mid-channel
// and in the cracks. `heat` 1 = ruined forge running wild. As it falls with restoration the flow slows
// to a stop, the plates close to grey basalt split by a net of fine cracks, and those go out in patches,
// down to a thin, contained warm seam (geothermal).
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 hot_col = vec3(1.0, 0.26, 0.04);
uniform vec3 core_col = vec3(1.0, 0.55, 0.16);
uniform vec3 crust_col = vec3(0.05, 0.035, 0.03);
uniform float heat = 1.0;
uniform float flow = 0.35;      // m/s
uniform float glow = 1.7;
uniform float wide = 4.0;       // the pattern's width across UV.y (metres, for round plates)

varying vec2 mp;

vec2 h22(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}

// Distance to the nearest cell edge (Voronoi): crust plates and their glowing seams.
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

void vertex() {
	// Runs and pools are level (y hardly counts); the tap hole is upright, its mouth at -x: there y takes over.
	mp = vec2(VERTEX.x + VERTEX.y * 1.7, VERTEX.z);
}

void fragment() {
	float closed = 1.0 - smoothstep(0.2, 0.75, heat);     // how far the crust has shut
	// What has set lies still, and its cracks run in metres over the ground, not along the flow.
	bool still = heat < 0.2;
	vec2 p = vec2(UV.x - (still ? 0.0 : TIME * flow * smoothstep(0.2, 0.7, heat)), UV.y * wide);
	vec2 q = still ? mp : p;
	float big = vn(p * 0.3);
	float blot = vn(p * 0.8 + 3.0);
	float grain = vn(p * 3.0);
	float across = 1.0 - abs(UV.y - 0.5) * 2.0;           // 1 mid-channel, 0 at the banks
	float e = edge(p * 0.55 + vec2(big * 1.5, 0.0));
	float e2 = edge(q * 1.6 + 7.0);
	float crust_amt = mix(0.6, 0.95, 1.0 - heat) + (1.0 - across) * 0.4;
	float seam = 1.0 - smoothstep(0.0, mix(0.05, 0.24, 1.0 - crust_amt * 0.8), e);
	float plate = smoothstep(0.05, 0.25, e) * step(blot, crust_amt + 0.15);
	float melt = clamp(1.0 - plate + seam * 0.8, 0.0, 1.0);
	float hot = melt * (0.6 + 0.4 * across) * (0.75 + 0.25 * sin(TIME * 1.3 + p.x * 0.7));
	vec3 crust = crust_col * (0.7 + 0.6 * grain) + vec3(0.06, 0.02, 0.01) * (1.0 - smoothstep(0.0, 0.12, e2));
	// Shut: grey basalt with some ash on it, dark in the cracks.
	float crack = 1.0 - smoothstep(0.015, 0.08, e2);
	vec3 basalt = mix(vec3(0.085, 0.082, 0.085), vec3(0.17, 0.14, 0.12), smoothstep(0.35, 0.8, blot * 0.6 + grain * 0.4));
	basalt *= (0.8 + 0.4 * grain) * (1.0 - 0.75 * crack);
	ALBEDO = mix(mix(crust, basalt, closed), vec3(0.12, 0.025, 0.01), melt * heat);
	ROUGHNESS = mix(0.35, 0.8, plate);
	SPECULAR = 0.5;
	vec3 em = mix(hot_col, core_col, smoothstep(0.6, 1.0, hot * across)) * hot * heat * glow;
	// The fire still shows in the cracks, in fewer and fewer places, the banks first.
	float lit = smoothstep(0.75 - 0.6 * heat, 1.05 - 0.6 * heat, big * 0.7 + across * 0.3);
	em += hot_col * crack * lit * closed * smoothstep(0.0, 0.45, heat) * 0.9;
	// Restored: one thin warm seam stays alight down the channel.
	em += hot_col * (1.0 - smoothstep(0.0, 0.06, abs(UV.y - 0.5) + (vn(p * 2.0) - 0.5) * 0.08)) * (1.0 - heat) * 0.8;
	EMISSION = em;
	// Each small plate stands a little proud of its cracks: from the pattern itself, near the camera only.
	float h = smoothstep(0.0, 0.16, e2) * 0.03 * closed * (1.0 - smoothstep(12.0, 30.0, -VERTEX.z));
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 rx = cross(dy, NORMAL);
	vec3 ry = cross(NORMAL, dx);
	float det = dot(dx, rx);
	NORMAL = normalize(max(abs(det), 1e-9) * NORMAL - sign(det) * (dFdx(h) * rx + dFdy(h) * ry));
}
