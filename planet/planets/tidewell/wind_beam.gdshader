shader_type spatial;
// The Pan Light's beam in the rain (wind_watch.gd): a cone of lit air with no edge. A few steps
// through the cone add up how much lit air lies before each point of the picture, so it looks
// right from beside, behind and within; it thins out along the way and over the water.
// The cone lies along -Z from the lens; near_r is its radius at the lens, grow how fast it widens.
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled, fog_disabled;

uniform vec3 color : source_color = vec3(1.0, 0.86, 0.6);
uniform float energy = 1.0;
uniform float reach = 230.0;
uniform float near_r = 0.3;
uniform float grow = 0.06;
uniform float still = 0.0;      // 1 with reduced motion: the rain in the beam holds still
uniform vec4 sea = vec4(0.0, 1.0, 0.0, 12.0);  // the water in the beam's own space: normal, metres below the lens

const int STEPS = 14;

varying vec3 at;
varying vec3 eye;

float hash1(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1137, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float drops(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash1(i), hash1(i + vec3(1, 0, 0)), f.x), mix(hash1(i + vec3(0, 1, 0)), hash1(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash1(i + vec3(0, 0, 1)), hash1(i + vec3(1, 0, 1)), f.x), mix(hash1(i + vec3(0, 1, 1)), hash1(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	at = VERTEX;
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

void fragment() {
	vec3 rd = normalize(at - eye);
	float from = length(at - eye);
	// Where the ray leaves the cone again, or the end of the beam.
	float r0 = near_r - grow * eye.z;
	float k = -grow * rd.z;
	float a = dot(rd.xy, rd.xy) - k * k;
	float b = dot(eye.xy, rd.xy) - r0 * k;
	float c = dot(eye.xy, eye.xy) - r0 * r0;
	float to = rd.z < -0.001 ? (-reach - eye.z) / rd.z : from + 40.0;
	if (a > 0.00001) {
		to = min(to, (-b + sqrt(max(b * b - a * c, 0.0))) / a);
	}
	float span = max(to - from, 0.0);
	float lit = 0.0;
	float jitter = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	float fall = TIME * (1.0 - still);
	for (int i = 0; i < STEPS; i++) {
		// Closer steps near the lens, where the beam is thin.
		float f0 = float(i) / float(STEPS);
		float f1 = float(i + 1) / float(STEPS);
		float s0 = f0 * f0;
		float s1 = f1 * f1;
		vec3 p = eye + rd * (from + span * mix(s0, s1, jitter));
		float along = -p.z;
		float r = near_r + grow * along;
		float q = dot(p.xy, p.xy) / (r * r);
		float body = exp(-q * 4.2) - 0.015;
		float thin = smoothstep(0.0, 1.2, along) * (1.0 - smoothstep(reach * 0.45, reach, along)) / (1.0 + r * 1.1);
		float over = smoothstep(-0.3, 2.5, dot(p, sea.xyz) + sea.w);
		float rain = 0.72 + 0.56 * drops(vec3(p.x * 0.9, p.y * 0.35 + fall * 3.2, p.z * 0.22));
		lit += max(body, 0.0) * thin * over * rain * (s1 - s0) * span;
	}
	ALBEDO = color * (1.0 - exp(-lit * 0.22)) * energy;
}
