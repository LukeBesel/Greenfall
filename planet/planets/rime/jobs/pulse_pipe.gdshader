shader_type spatial;
// The frost on Pipe Bend's heat pipe and the warmth that travels inside it (pulse.gd). The mesh is a
// jacket a little fatter than the pipe; UV.x is how far along the pipe a point lies, in metres.
//   front  where the warmth is now        heat   how strong it is (0: no pulse)
//   thaw   the frost is gone up to here   calm   the steady warmth once everything runs
// Where the frost is gone nothing is drawn, so the pipe itself shows.
render_mode blend_mix, depth_draw_always, cull_back, diffuse_burley, specular_schlick_ggx;

uniform float front = -10.0;
uniform float thaw = -10.0;
uniform float heat = 0.0;
uniform float calm = 0.0;
uniform vec3 frost_col : source_color = vec3(0.70, 0.79, 0.88);
uniform vec3 shade_col : source_color = vec3(0.34, 0.50, 0.68);
uniform vec3 warm_col : source_color = vec3(1.0, 0.42, 0.12);

varying vec3 at;
varying float top;

float h31(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float vn3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h31(i), h31(i + vec3(1, 0, 0)), f.x), mix(h31(i + vec3(0, 1, 0)), h31(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h31(i + vec3(0, 0, 1)), h31(i + vec3(1, 0, 1)), f.x), mix(h31(i + vec3(0, 1, 1)), h31(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	at = VERTEX;
	top = NORMAL.y;
	// Where the frost is gone the jacket lies tight on the pipe, so that the glow is the metal's own.
	VERTEX -= NORMAL * UV2.x * (1.0 - smoothstep(thaw - 0.7, thaw + 0.2, UV.x));
}

void fragment() {
	float s = UV.x;
	float a = vn3(at * 1.7);
	float b = vn3(at * 4.3 + 3.0) * 0.65 + vn3(at * 9.7) * 0.35;
	float ragged = (a - 0.5) * 1.5 + (b - 0.5) * 0.5;
	float ice = smoothstep(-0.12, 0.12, s - thaw + ragged);
	// The warm band: a soft nose just ahead of the front, a long tail behind it.
	float d = front - s;
	float band = heat * smoothstep(-1.5, 0.35, d) * exp(-max(d, 0.0) * 0.42);
	float swell = calm * (0.055 + 0.075 * (0.5 + 0.5 * sin(s * 0.21 - TIME * 0.55)));
	// Behind the front the last wet frost shines for a moment in patches.
	float wet = heat * (1.0 - ice) * exp(-max(s < thaw ? thaw - s : 0.0, 0.0) * 0.9) * smoothstep(0.42, 0.75, b);
	vec3 cold = mix(shade_col, frost_col, clamp(0.36 + 0.4 * a + 0.32 * top + 0.24 * (b - 0.5), 0.0, 1.0));
	float glow = band + swell;
	ALPHA = clamp(max(ice, glow * 0.9 + wet * 0.35), 0.0, 1.0) * mix(1.0, ice, UV2.y);  // UV2.y: an icicle, gone with the frost
	ALBEDO = mix(cold, warm_col * 0.6, clamp(band * 1.3 + (1.0 - ice) * 0.8, 0.0, 1.0));
	EMISSION = warm_col * (band * (0.75 + 0.5 * a) * mix(1.5, 0.85, ice) + swell * 1.2);
	ROUGHNESS = mix(0.3, 0.86 - 0.3 * smoothstep(0.7, 0.9, b), ice);
	SPECULAR = 0.35;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(a - 0.5, b - 0.5, vn3(at * 3.1 + 9.0) - 0.5, 0.0)).xyz * 0.42 * ice);
}
