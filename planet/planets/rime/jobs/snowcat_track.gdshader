shader_type spatial;
// The combed snow behind the snowcat (snowcat_track.gd): even ribs along its way. UV.x is metres across,
// UV.y metres along, COLOR.a how much of it is there (0 at a strip's ends), COLOR.r how new the row is.
render_mode blend_mix, depth_draw_always, cull_disabled, diffuse_burley, specular_schlick_ggx, skip_vertex_transform;

uniform vec3 crest : source_color = vec3(0.72, 0.78, 0.87);
uniform vec3 groove : source_color = vec3(0.45, 0.54, 0.7);
uniform float rib_m = 0.19;
uniform float half_m = 1.55;
uniform float show = 1.0;

varying vec3 across;

float h21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	VERTEX = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	NORMAL = normalize(MODELVIEW_NORMAL_MATRIX * NORMAL);
	across = normalize(MODELVIEW_NORMAL_MATRIX * TANGENT.xyz);
	// A little toward the eye: the snow under it is a mesh of its own and would come through in teeth.
	// A newer row lies over an older one.
	VERTEX *= 1.0 - (0.09 + 0.05 * COLOR.r) / max(length(VERTEX), 1.0);
}

void fragment() {
	float x = UV.x / rib_m;
	float near = 1.0 - smoothstep(0.18, 0.5, fwidth(x));
	float ph = x * TAU;
	float rib = 0.5 + 0.5 * cos(ph);
	float grain = vnoise(UV * vec2(9.0, 5.0)) * 0.6 + vnoise(UV * vec2(31.0, 19.0)) * 0.4;
	ALBEDO = mix(groove, crest, mix(0.55, smoothstep(0.05, 0.85, rib), near) * (0.86 + 0.14 * grain));
	NORMAL = normalize(NORMAL + across * sin(ph) * 0.75 * near);
	ROUGHNESS = 0.8;
	SPECULAR = 0.25;
	float edge = half_m - abs(UV.x) - (vnoise(vec2(UV.y * 1.7, step(0.0, UV.x) * 7.0)) - 0.4) * 0.14;
	ALPHA = smoothstep(0.0, 0.14, edge) * COLOR.a * show;
}
