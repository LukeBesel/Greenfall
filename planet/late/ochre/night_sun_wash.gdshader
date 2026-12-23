shader_type spatial;
// [late] The lens's light on the Night Sun's own painted steel and stone, laid over it as a second pass at night: from above on
// the shaft, thrown back up by roof and petals on every underside, and by the lit ground on the walls of the foot. No lamp could reach all of it without shadows.
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
uniform float night = 0.0;
uniform bool stone = false;
uniform vec3 lens_w = vec3(0.0, 67.9, 0.0);   // the lens and the way up, in the world
uniform vec3 up_w = vec3(0.0, 1.0, 0.0);
uniform vec3 warm : source_color = vec3(1.0, 0.64, 0.28);
varying vec3 wp;
varying vec3 wn;
varying vec3 paint;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	paint = stone ? vec3(0.42, 0.34, 0.25) : CUSTOM0.rgb;
}
void fragment() {
	vec3 to = lens_w - wp;
	float d = length(to);
	vec3 n = normalize(wn);
	float face = clamp((dot(n, to / d) + 0.45) / 1.45, 0.0, 1.0);
	float under = clamp(-dot(n, up_w), 0.0, 1.0) * exp(-d / 22.0);
	float foot = exp(-max(dot(wp - lens_w, up_w) + 67.9, 0.0) / 13.0) * (0.55 - 0.45 * dot(n, up_w));
	ALBEDO = warm * (paint * 0.85 + 0.05) * (face * (1.0 / (1.0 + d / 16.0) + 0.1) + under * 1.1 + foot * 0.6);
	ALPHA = night;
}
