shader_type spatial;
// Strips of old cloth on poles and flags (lake_props.gd): UV.x = metres from where it is tied, UV.y
// across. It moves a little in the wind. COLOR = its dye.
render_mode cull_disabled, diffuse_burley, specular_disabled;

#include "res://planet/planets/rime/tales/lake_noise.gdshaderinc"

void vertex() {
	float ph = dot(MODEL_MATRIX[3].xyz, vec3(1.7, 0.9, 2.3)) * 0.2;
	float t = TIME * 1.5 + ph;
	float k = UV.x * UV.x / (0.25 + UV.x);
	VERTEX += NORMAL * (sin(t - UV.x * 7.0) * 0.09 + sin(t * 2.3 - UV.x * 13.0 + 1.0) * 0.035) * k * 2.0;
}

void fragment() {
	vec2 p = UV;
	float weave = 0.5 + 0.25 * sin(p.x * 900.0) + 0.25 * sin(p.y * 900.0);
	weave = mix(weave, 0.5, smoothstep(0.001, 0.003, fwidth(p.x) + fwidth(p.y)));
	float fade = fbm(p * vec2(5.0, 12.0) + COLOR.g * 9.0);
	vec3 col = COLOR.rgb * (0.72 + 0.5 * fade) * (0.88 + 0.24 * weave);
	col = mix(col, vec3(dot(col, vec3(0.33))) + 0.08, 0.25 + 0.3 * fade);
	col = mix(col, vec3(0.75, 0.82, 0.88), smoothstep(0.62, 0.8, vnoise(p * vec2(9.0, 21.0))) * 0.35);  // rime
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ALBEDO = col;
	ROUGHNESS = 0.95;
	BACKLIGHT = COLOR.rgb * 0.25;
}
