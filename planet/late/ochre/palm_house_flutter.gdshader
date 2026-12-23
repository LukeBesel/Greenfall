shader_type spatial;
// [late works] A few butterflies on slow rounds through the Palm House; by night they are small warm motes.
// INSTANCE_CUSTOM: phase, reach, speed, hue. UV.x: 0 at the body, 1 at the wing's tip.
render_mode cull_disabled, shadows_disabled, diffuse_lambert_wrap;
uniform float night = 0.0;
varying vec3 tone;
void vertex() {
	float ph = INSTANCE_CUSTOM.x * 6.283;
	float t = TIME * (0.16 + 0.14 * INSTANCE_CUSTOM.z) + ph;
	float reach = INSTANCE_CUSTOM.y;
	vec3 at = vec3(sin(t) * reach, sin(t * 2.3 + ph) * 0.7, cos(t * 0.83 + ph) * reach);
	vec3 go = normalize(vec3(cos(t) * reach, 0.0, -0.83 * sin(t * 0.83 + ph) * reach) + 0.0001);
	float flap = sin(TIME * 11.0 + ph * 3.0) * (0.55 + 0.45 * sin(TIME * 0.9 + ph)) * 0.9 + 0.35;
	vec3 p = VERTEX * mix(1.0, 0.4, night);
	float side = sign(p.x);
	p = vec3(side * abs(p.x) * cos(flap), abs(p.x) * sin(flap), p.z);
	vec3 right = cross(vec3(0.0, 1.0, 0.0), go);
	VERTEX = at + right * p.x + vec3(0.0, p.y, 0.0) + go * p.z;
	NORMAL = vec3(0.0, 1.0, 0.0);
	float h = INSTANCE_CUSTOM.w;
	tone = h < 0.4 ? vec3(0.95, 0.42, 0.08) : (h < 0.7 ? vec3(0.94, 0.9, 0.75) : vec3(0.2, 0.55, 0.72));
}
void fragment() {
	ALBEDO = mix(tone, tone * 0.15, smoothstep(0.7, 0.95, UV.x) + (1.0 - smoothstep(0.0, 0.12, UV.x)));
	ROUGHNESS = 0.8;
	EMISSION = vec3(1.0, 0.66, 0.3) * night * 1.6;
}
