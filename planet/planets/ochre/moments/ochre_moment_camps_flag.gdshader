shader_type spatial;
// The weather flag of B shift's camp (ochre_moment_camps.gd). UV.x: from the pole to the free end.
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;

uniform float wind = 0.0;  // 0 hangs limp at the pole, 1 streams
uniform float wear = 0.5;

void vertex() {
	float x = UV.x;
	float blow = clamp(wind, 0.0, 1.0);
	float len = VERTEX.x;
	VERTEX.x = len * mix(0.2, 0.97, blow);
	VERTEX.y -= len * mix(0.42, 0.06, blow);
	float beat = TIME * mix(0.6, 3.4, blow);
	VERTEX.z += sin(x * mix(14.0, 7.5, blow) - beat + UV.y * 0.8) * x * mix(0.1, 0.17, blow);
	VERTEX.y += sin(x * 5.0 - beat * 0.8) * x * 0.05 * blow;
	NORMAL = normalize(vec3(-cos(x * mix(14.0, 7.5, blow) - beat + UV.y * 0.8) * mix(0.5, 0.42, blow), 0.0, 1.0));
}

float disc(vec2 p, float r) {
	return 1.0 - smoothstep(r - 0.012, r + 0.012, length(p));
}

void fragment() {
	// Teal cloth, a sand stripe below, Ochre's two suns.
	vec2 p = vec2(UV.x * 1.9, UV.y);
	vec3 c = vec3(0.03, 0.27, 0.29);
	c = mix(c, vec3(0.8, 0.5, 0.26), smoothstep(0.695, 0.705, UV.y));
	c = mix(c, vec3(0.95, 0.62, 0.12), disc(p - vec2(0.62, 0.36), 0.2));
	c = mix(c, vec3(0.9, 0.86, 0.72), disc(p - vec2(1.0, 0.46), 0.1));
	c *= 0.94 + 0.06 * sin(UV.x * 700.0) * sin(UV.y * 420.0);
	c = mix(c, vec3(0.62, 0.44, 0.3), wear * 0.35 * smoothstep(0.5, 1.0, UV.x));
	ALBEDO = c;
	ROUGHNESS = 0.9;
	BACKLIGHT = c * 0.45;
}
