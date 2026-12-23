shader_type spatial;
// Where snowballs were rolled (roadmen_snow.gd's picture of cleared snow), or with road = 1 the old ice
// road's two ruts. A skin on the ground, drawn a hand's breadth nearer to the eye so that no
// bump of the snow comes through it.
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, specular_disabled;

uniform sampler2D cleared : filter_linear, repeat_disable;
uniform float road = 0.0;
uniform vec3 bare : source_color = vec3(0.27, 0.35, 0.47);
uniform float strength = 0.62;

float h21(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1130));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	v.xyz *= 1.0 - 0.14 / max(length(v.xyz), 1.0);
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	float a;
	vec3 col = bare;
	if (road > 0.5) {
		// UV: across the road 0..1, along it in metres. Ragged at both edges, two sledge ruts.
		float wear = vn(vec2(UV.x * 5.0, UV.y * 0.35)) * 0.6 + vn(vec2(UV.x * 16.0, UV.y * 1.7)) * 0.4;
		float side = min(UV.x, 1.0 - UV.x);
		a = smoothstep(0.02, 0.2, side - wear * 0.13) * (0.34 + 0.2 * wear);
		float rut = min(abs(UV.x - 0.33), abs(UV.x - 0.67));
		a += (1.0 - smoothstep(0.02, 0.085, rut)) * (0.12 + 0.4 * wear) * smoothstep(0.02, 0.12, side);
		a *= COLOR.a;
	} else {
		float g = texture(cleared, UV).r;
		const float D = 0.008;
		vec2 fall = vec2(texture(cleared, UV + vec2(D, 0)).r - texture(cleared, UV - vec2(D, 0)).r,
			texture(cleared, UV + vec2(0, D)).r - texture(cleared, UV - vec2(0, D)).r);
		float rim = length(fall);
		a = smoothstep(0.15, 0.8, g) * (0.8 + 0.2 * vn(UV * 180.0));
		// The trough's own shade: its edge toward the light side is darker.
		col *= 1.0 - 0.28 * rim;
		a = max(a, rim * 0.45);
	}
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	ALBEDO = col;
	ROUGHNESS = 0.9;
	ALPHA = a * strength;
}
