shader_type spatial;
// The thin ice over a robot that stood still too long (iced_bot.gd). One mesh, already broken into pieces:
// UV and UV2.x hold the middle of a corner's piece, UV2.y its number. `crack` first draws the seams, then
// lets the pieces slip down and out; `melt` shrinks them away on the ground.
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform float crack : hint_range(0.0, 1.0) = 0.0;
uniform float melt : hint_range(0.0, 1.0) = 0.0;
uniform float shiver = 0.0;
uniform vec3 ice : source_color = vec3(0.5, 0.76, 0.93);
uniform vec3 frost : source_color = vec3(0.93, 0.97, 1.0);

varying vec3 at;
varying vec3 up_n;
varying float piece;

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
	up_n = NORMAL;
	piece = UV2.y;
	vec3 mid = vec3(UV, UV2.x);
	vec3 off = VERTEX - mid;
	// The seams open a hair, then each piece lets go in its own time and drops to the ground.
	off *= 1.0 - 0.05 * smoothstep(0.0, 0.18, crack);
	float t = clamp((crack - 0.2 - piece * 0.25) / 0.55, 0.0, 1.0);
	float drop = min(t * t * 2.4, max(mid.y - 0.05, 0.0));
	float landed = clamp(t * t * 2.4 / max(mid.y, 0.12), 0.0, 1.0);
	vec2 away = normalize(mid.xz + vec2(0.001)) * (0.12 + 0.3 * fract(piece * 7.3)) * sqrt(landed);
	float a = (fract(piece * 13.7) - 0.5) * 2.2 * landed;
	off.xy = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * off.xy;
	off.y *= mix(1.0, 0.3, landed);  // it lies flat
	off *= 1.0 - melt * (0.7 + 0.3 * piece);
	VERTEX = mid + vec3(away.x, -drop, away.y) + off * (melt > 0.995 ? 0.0 : 1.0);
	VERTEX.y = max(VERTEX.y, 0.012);
	VERTEX.x += shiver * sin(TIME * 62.0) * 0.006;
}

void fragment() {
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = pow(1.0 - face, 1.8);
	float n = vn3(at * 7.0);
	float fine = vn3(at * 38.0);
	// Frost gathers on top and in feathers; the rest is clear blue ice with fine cracks in it.
	float feather = vn3(at * vec3(26.0, 9.0, 26.0) + n * 3.0);
	float rime = smoothstep(0.55, 0.78, up_n.y * 0.5 + n * 0.4 + feather * 0.42);
	float vein = 1.0 - smoothstep(0.0, 0.035, abs(vn3(at * 5.0 + 11.0) - 0.5));
	vec3 col = mix(ice, frost, clamp(rime + rim * 0.5 + vein * 0.6, 0.0, 1.0));
	ALBEDO = col;
	ALPHA = clamp(0.34 + rim * 0.5 + rime * 0.42 + vein * 0.25, 0.0, 0.95) * (1.0 - smoothstep(0.8, 1.0, melt));
	ROUGHNESS = mix(0.12, 0.75, rime);
	SPECULAR = 0.6;
	NORMAL = normalize(NORMAL + (fine - 0.5) * 0.22);
}
