shader_type spatial;
// [rime-tracks] Sawn snow blocks of the shelter (tracks_props.gd, mesh by hall_props.gd IceMesh): dense snow,
// saw strokes, and a lamp inside that shows in the joints and, faintly, through the blocks themselves.
//   COLOR r chamfer, g shade, b seed, a how much light comes through; UV 0..1 over a face, UV2 its size
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://planet/planets/rime/tales/lake_noise.gdshaderinc"

uniform vec3 pale : source_color = vec3(0.82, 0.86, 0.9);
uniform vec3 shade : source_color = vec3(0.56, 0.67, 0.79);
uniform vec3 warm : source_color = vec3(1.0, 0.62, 0.3);
uniform vec3 lamp_at = vec3(0.0, 0.9, -0.9);

instance uniform float lamp = 1.0;

varying vec3 op;
varying vec3 on;

void vertex() {
	op = VERTEX;
	on = NORMAL;
}

void fragment() {
	vec3 n = normalize(on);
	float seed = COLOR.b;
	vec2 face = UV * UV2;
	vec2 q = face + seed * 37.0;
	float fine = 1.0 - smoothstep(0.004, 0.02, length(fwidth(face)));
	float cloud = vnoise(q * 3.0 + op.y);
	float grit = vnoise(q * 46.0);
	float stroke = sin((face.y + face.x * (seed - 0.5) * 0.5 + cloud * 0.03) * 150.0) * fine;
	vec2 rim = min(face, UV2 - face);
	float in_m = UV2.x > 0.0 ? min(rim.x, rim.y) : 0.0;
	float edge = max(COLOR.r, 1.0 - smoothstep(0.0, 0.05, in_m));
	vec3 col = mix(shade, pale, clamp(0.45 + 0.5 * seed + (cloud - 0.5) * 0.6, 0.0, 1.0));
	col *= 0.86 + 0.16 * grit + 0.05 * stroke;
	col *= mix(1.0, 0.62, COLOR.r) * COLOR.g;
	ALBEDO = col * 0.88;
	vec3 to = lamp_at - op;
	float d2 = dot(to, to);
	float facing = dot(n, to) / sqrt(d2);
	float room = step(length(op * vec3(1.0, 1.0, 1.0)), 2.02);
	float near = 1.0 / (1.0 + d2 * 0.22);
	vec3 e = warm * near * max(facing, 0.0) * room * 0.55 * col;
	float through = COLOR.a * smoothstep(0.35, -0.5, facing);
	e += mix(vec3(0.85, 0.3, 0.09), warm, near) * through * near * (edge * edge * 1.15 + 0.2 + 0.22 * cloud * seed);
	EMISSION = e * lamp + col * vec3(0.03, 0.05, 0.08);
	NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX) * (MODEL_NORMAL_MATRIX * (vec3(cloud, grit, vnoise(q * 11.0)) - 0.5) * 0.3) + mat3(VIEW_MATRIX) * MODEL_NORMAL_MATRIX * vec3(0.0, stroke * 0.06, 0.0));
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
}
