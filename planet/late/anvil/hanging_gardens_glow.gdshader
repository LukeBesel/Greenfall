shader_type spatial;
// [late works] The Hanging Gardens' lamp glass, and the lamplight inside the old furnace doors (UV2.x 1: UV goes
// from -1 to 1 over the opening, a lamp standing low in the middle). Steady: nothing flickers.
uniform float night = 0.0;
uniform vec3 lamp : source_color = vec3(1.0, 0.56, 0.22);
void fragment() {
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float glass = mix(0.12, 2.6, night) * mix(0.55, 1.0, face);
	vec2 q = (UV - vec2(0.0, -0.25)) * vec2(1.0, 0.8);
	float d = length(q);
	float core = 1.0 - smoothstep(0.16, 0.26, d);
	float hollow = exp(-d * 1.9);
	float brick = 0.8 + 0.2 * step(0.12, abs(fract(UV.y * 5.0) - 0.5) * 2.0);
	float fire = (hollow * 1.5 * brick + core * 1.6) * mix(0.45, 1.5, night);
	ALBEDO = mix(mix(vec3(0.85, 0.74, 0.56), vec3(1.0, 0.8, 0.5), night), vec3(0.12, 0.05, 0.03), UV2.x);
	ROUGHNESS = mix(0.3, 0.9, UV2.x);
	EMISSION = lamp * mix(glass, fire, UV2.x) * mix(vec3(1.0), vec3(1.0, 0.86, 0.7), UV2.x);
}
