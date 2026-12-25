shader_type spatial;
// The breath of a woken base's chimneys (rime_settled.gd puffs): soft puffs that rise, lean with the wind,
// widen and are gone. All movement is here; the squares come in with their corners in one point.
//   UV  the corner, -1..1    COLOR.r  where in its rise it starts    COLOR.g .b  its own number, its chimney's
// Lit like everything round it, so it does not glow at night.
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, diffuse_lambert, specular_disabled;

uniform float rise_m = 2.6;
uniform float lean_m = 1.1;
uniform float thick = 0.3;
uniform float rise_s = 6.5;

varying float seen;

void vertex() {
	float way = fract(TIME / rise_s + COLOR.r + COLOR.b);
	vec3 root = VERTEX;
	float turn = COLOR.g * 6.283;
	float slow = 1.0 - (1.0 - way) * (1.0 - way);  // quick out of the pipe, then it hangs
	root += vec3(way * way * lean_m + 0.12 * sin(turn + way * 4.0) * way, slow * rise_m, way * way * lean_m * 0.4 + 0.12 * cos(turn + way * 3.0) * way);
	float wide = mix(0.13, 0.75 + 0.25 * COLOR.g, way);
	float ca = cos(turn + way * 0.6);
	float sa = sin(turn + way * 0.6);
	vec2 q = mat2(vec2(ca, sa), vec2(-sa, ca)) * UV * wide;
	mat3 eye = mat3(INV_VIEW_MATRIX);
	vec3 out_w = eye[0] * q.x + eye[1] * q.y;
	mat3 to_base = transpose(mat3(MODEL_MATRIX));
	VERTEX = root + to_base * out_w;
	NORMAL = normalize(to_base * (eye[1] * 0.7 + eye[2] * 0.5));
	seen = smoothstep(0.0, 0.12, way) * (1.0 - way) * (1.0 - way);
}

void fragment() {
	float d = length(UV);
	float soft = clamp(1.0 - d, 0.0, 1.0);
	ALBEDO = vec3(0.93, 0.95, 0.98);
	ROUGHNESS = 1.0;
	ALPHA = thick * seen * soft * soft * (3.0 - 2.0 * soft);
}
