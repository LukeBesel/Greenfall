shader_type spatial;
// [late] Cloth of The Ice Run: flags and hangings in a light, steady wind. COLOR.rgb the dye, COLOR.a the flag's own
// moment, UV = metres from the pole (0: held fast), metres along the pole; UV2.x how far the cloth moves.
render_mode diffuse_burley, specular_disabled, cull_disabled;
uniform float night = 0.0;

void vertex() {
	float a = UV.x * 2.6 - TIME * 2.1 + COLOR.a * 40.0;
	float free = smoothstep(0.0, 1.2, UV.x) * UV2.x;
	VERTEX += NORMAL * (sin(a) * 0.16 + sin(a * 0.53 + UV.y * 1.7) * 0.1) * free;
}

void fragment() {
	float fold = 0.5 + 0.5 * sin(UV.x * 2.6 - TIME * 2.1 + COLOR.a * 40.0);
	ALBEDO = COLOR.rgb * mix(0.82, 1.0, mix(1.0, fold, clamp(UV2.x, 0.0, 1.0)));
	ROUGHNESS = 0.9;
	BACKLIGHT = COLOR.rgb * 0.45;
	EMISSION = COLOR.rgb * 0.1 * night;
}
