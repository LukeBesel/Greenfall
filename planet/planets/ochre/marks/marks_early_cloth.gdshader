shader_type spatial;
render_mode cull_disabled, diffuse_burley, shadows_disabled;
// Washing on a line, all in one mesh. COLOR: the cloth. UV: x its own phase, y metres below the line.
// UV2: x the order it was hung in (0..1), y the line's height there. hung 0..1: how much is up.

uniform float hung : hint_range(0.0, 1.0) = 1.0;
uniform float wind = 1.0;

void vertex() {
	float down = UV.y;
	float out_ = smoothstep(UV2.x * 0.8, UV2.x * 0.8 + 0.2, hung);
	VERTEX.y = mix(UV2.y - down * 0.04, VERTEX.y, out_);
	float gust = 0.6 + 0.4 * sin(TIME * 0.43 + VERTEX.x * 0.12);
	float a = TIME * 1.7 + UV.x * 5.0 + down * 1.9 + VERTEX.x * 1.3;
	float amp = down * down * 0.11 * wind * gust;
	VERTEX.z += (0.8 + sin(a)) * amp + sin(a * 2.3 + VERTEX.x * 4.0) * amp * 0.25;
	NORMAL = normalize(NORMAL + vec3(-cos(a * 2.3) * 0.5, 0.0, 0.0) * amp * 4.0 + vec3(0.0, cos(a), 0.0) * amp * 1.6);
}

void fragment() {
	ALBEDO = COLOR.rgb * 0.8;
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
	BACKLIGHT = COLOR.rgb * 0.2;
}
