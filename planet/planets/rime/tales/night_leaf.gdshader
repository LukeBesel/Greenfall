shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
// [planet-rime] Seedlings of the long night (night_props.gd): colours per vertex, light held in the leaf,
// a slow breath of air. COLOR.a = how far it moves (0 at the foot); UV.x = 1 on a flower, which glows.

uniform float glow = 0.16;

void vertex() {
	float t = TIME * 0.9 + VERTEX.x * 5.0 + VERTEX.z * 7.0;
	VERTEX.xz += vec2(sin(t), cos(t * 0.8)) * 0.014 * COLOR.a;
}

void fragment() {
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.62;
	SPECULAR = 0.3;
	BACKLIGHT = COLOR.rgb * 0.35;
	EMISSION = COLOR.rgb * (glow + UV.x * 0.55);
}
