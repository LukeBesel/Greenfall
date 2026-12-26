shader_type spatial;
// The unpowered glass reflects daylight. The recessed mantle and its brass
// socket share the six opaque panes so the whole head stays one surface.
render_mode diffuse_burley, specular_schlick_ggx;

uniform float energy = 3.0;
uniform float power = 0.0;
// On a yard post the drum and the tiny relay lamp share a trim surface.
// Its origin is the foot of the post. Street heads are separate instances.
uniform float drum_center = 0.0;
// 1 while the player asked for no flashing (Settings.calm_light).
global uniform float calm_light;

varying vec3 point;
varying vec3 eye;
varying float flame;

float hash11(float x) {
	return fract(sin(x * 12.9898 + 4.1414) * 43758.5453);
}

void vertex() {
	point = VERTEX;
	// Both lamp styles use rigid transforms.
	eye = -MODELVIEW_MATRIX[3].xyz * mat3(MODELVIEW_MATRIX);
	if (drum_center > 0.0) {
		// Remap the 24 cm glass drum and the eye into the same coordinates
		// as the 42 cm street head. Its lathe UVs are in metres.
		point.y = (point.y - drum_center) * 1.75;
		eye.y = (eye.y - drum_center) * 1.75;
		UV = vec2(UV.x * 6.0 / (TAU * 0.15), point.y / 0.42 + 0.5);
		COLOR.rgb = CUSTOM0.rgb;
	}
	// Keep the bulb rhythm from neon.gdshader, shared across all six faces.
	float seed = float(INSTANCE_ID) * 0.6180339;
	float rate = 1.1 + hash11(seed * 3.1) * 1.7;
	float blink = step(0.997, hash11(floor(TIME * 9.0 + seed * 13.0) + seed * 7.77));
	flame = drum_center > 0.0 ? power : power * (0.85 + 0.15 * sin(TIME * rate + seed * 29.0)) * (1.0 - 0.6 * blink * (1.0 - calm_light));
}

void fragment() {
	// Intersect the eye ray with the plane through the lamp axis, keeping
	// the interior behind the ribs while walking around the post.
	vec3 ray = normalize(eye - point);
	vec3 p = point - ray * dot(point.xz, ray.xz) / max(dot(ray.xz, ray.xz), 0.10);
	float r = length(p.xz);
	float aa = clamp(fwidth(UV.y) * 0.22, 0.002, 0.055);
	float bulb_r = length(vec2(r, (p.y - 0.012) * 0.74));
	float bulb = 1.0 - smoothstep(0.048 - aa, 0.071 + aa, bulb_r);
	float socket_r = 0.027 + 0.022 * smoothstep(0.114, 0.184, -p.y);
	float socket = (1.0 - smoothstep(socket_r - aa, socket_r + aa, r))
			* (1.0 - smoothstep(-0.051 - aa, -0.041 + aa, p.y));
	float x = fract(UV.x);
	float edge = min(min(x, 1.0 - x), min(UV.y, 1.0 - UV.y) * 1.7);
	float clean = smoothstep(0.01, 0.22, edge);
	float reflection = smoothstep(0.39, 0.83, UV.y + 0.09 * x);
	vec3 glass = mix(vec3(0.30, 0.35, 0.35), vec3(0.49, 0.61, 0.65), reflection);
	vec3 brass = mix(vec3(0.52, 0.37, 0.20), vec3(0.22, 0.18, 0.15), smoothstep(0.0, socket_r, r));
	glass = mix(glass, brass, socket * 0.8);
	vec3 mantle = mix(vec3(0.78, 0.69, 0.53), vec3(0.37, 0.35, 0.28), smoothstep(0.0, 0.064, bulb_r));
	glass = mix(glass, mantle, bulb * 0.68);
	// A faint reflected bevel along the glazing bars, shaded by the hood.
	float bevel = 1.0 - smoothstep(0.0, 0.074, abs(x - 0.145 - UV.y * 0.04));
	glass += vec3(0.084, 0.099, 0.11) * bevel * reflection;
	glass = mix(vec3(0.23, 0.22, 0.19), glass, 0.46 + 0.54 * clean);
	ALBEDO = (OUTPUT_IS_SRGB ? glass : pow(glass, vec3(2.2))) * (1.0 - 0.74 * power);
	ROUGHNESS = mix(0.48, 0.29, clean);
	METALLIC = 0.23;
	SPECULAR = 0.54;
	float heat = 1.0 - smoothstep(0.05, 0.56, abs(UV.y - 0.5));
	vec3 rim = drum_center > 0.0 ? vec3(0.76, 0.67, 0.51) : vec3(0.76, 0.53, 0.32);
	vec3 ember = pow(COLOR.rgb * mix(rim, vec3(1.0), heat), vec3(2.2));
	float core = 1.0 - smoothstep(0.01, 0.11, bulb_r);
	EMISSION = mix(ember, vec3(1.0, 0.69, 0.27), core * 0.64) * flame * energy * (0.61 + 0.39 * clean);
	if (drum_center > 0.0 && point.y < -0.5) {
		// Keep the relay LED in the same batch, with its original trim finish.
		ALBEDO = mix(mix(COLOR.rgb * 0.22, vec3(0.11), 0.55), mix(COLOR.rgb, vec3(1.0), 0.4), power);
		ROUGHNESS = mix(0.5, 0.3, power);
		METALLIC = 0.0;
		SPECULAR = 0.5;
		EMISSION = COLOR.rgb * 2.2 * power;
	}
}
