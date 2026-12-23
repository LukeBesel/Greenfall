shader_type spatial;
// [anvil-finish] The chimney's last smoke (finish_scene.gd): soft billboard puffs with a lit and
// a shaded side (`sun_view`: the sun's direction in view space), so the plume has volume against
// the sky. Particle colour alpha = the puff's own fade; `fade` = the whole plume's.
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec3 lit_col : source_color = vec3(0.56, 0.47, 0.42);
uniform vec3 shade_col : source_color = vec3(0.13, 0.11, 0.11);
uniform vec3 sun_view = vec3(0.0, 1.0, 0.0);
uniform float fade = 1.0;
uniform float soft = 1.0;

varying float v_seed;

float h21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	v_seed = float(INSTANCE_ID) * 0.37;
	mat4 world = mat4(normalize(INV_VIEW_MATRIX[0]), normalize(INV_VIEW_MATRIX[1]), normalize(INV_VIEW_MATRIX[2]), MODEL_MATRIX[3]);
	float a = INSTANCE_CUSTOM.x;
	world = world * mat4(vec4(cos(a), -sin(a), 0.0, 0.0), vec4(sin(a), cos(a), 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_MATRIX = VIEW_MATRIX * world;
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	float n = vn(q * 1.7 + v_seed) * 0.6 + vn(q * 3.9 + v_seed * 1.7) * 0.4;
	float a = smoothstep(1.0, 0.15, r + (n - 0.5) * 0.55 * soft);
	vec3 nrm = normalize(vec3(q, sqrt(max(1.0 - r * r, 0.04))));
	float lit = clamp(dot(nrm, normalize(sun_view)) * 0.6 + 0.45, 0.0, 1.0);
	ALBEDO = mix(shade_col, lit_col, lit * (0.75 + 0.25 * n));
	ALPHA = a * a * COLOR.a * fade;
}
