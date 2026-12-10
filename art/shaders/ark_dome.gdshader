shader_type spatial;
// [v11film] The glass of the ark's garden dome (story/cradle_ship.gd; the same dome seen from
// inside in the seed vault set). Thin clear glass with white ribs drawn on it (UV.x round the
// dome 0..1, UV.y 0 at the rim .. 1 at the top), a soft rim sheen, and damage: `breach` 0..1
// opens a jagged hole round `hole_dir` (object space) with white cracks running out from it.
render_mode blend_mix, cull_disabled, depth_draw_opaque, specular_schlick_ggx;
uniform vec4 glass : source_color = vec4(0.62, 0.86, 0.92, 0.1);
uniform vec4 rib : source_color = vec4(0.9, 0.91, 0.9, 1.0);
uniform float ribs_round = 12.0;
uniform float ribs_up = 3.0;
uniform float rib_w = 0.035;
uniform float breach : hint_range(0.0, 1.0) = 0.0;
uniform vec3 hole_dir = vec3(0.7, 0.6, 0.3);
uniform float hole_size = 0.5;
varying vec3 lp;

float hash1(float x) {
	return fract(sin(x * 127.1) * 43758.5453);
}

void vertex() {
	lp = VERTEX;
}

void fragment() {
	vec2 g = vec2(UV.x * ribs_round, UV.y * ribs_up);
	vec2 f = abs(fract(g) - 0.5);
	vec2 aw = fwidth(g);
	// Ribs keep their width on screen as the meridians close in toward the top.
	float wx = rib_w * ribs_round * 0.16 / max(0.12, 1.0 - UV.y * 0.9);
	float wy = rib_w * 1.4;
	float mer = 1.0 - smoothstep(wx, wx + aw.x, 0.5 - f.x);
	float par = 1.0 - smoothstep(wy, wy + aw.y, 0.5 - f.y);
	float r = max(mer, par) * step(UV.y, 0.985);
	// The hole: a jagged edge round hole_dir, cracks beyond it.
	vec3 n = normalize(lp);
	vec3 hd = normalize(hole_dir);
	float ang = acos(clamp(dot(n, hd), -1.0, 1.0));
	vec3 side = normalize(cross(hd, vec3(0.0, 1.0, 0.0)));
	float az = atan(dot(n, cross(hd, side)), dot(n, side));
	// [g8film] The hole is a polygon: straight broken edges between a few corners, as glass
	// breaks (it was a wavy round hole in a pane frosted white, which read as ice, not a shatter).
	const float CORNERS = 9.0;
	float k = (az / 6.2831853 + 0.5) * CORNERS;
	float ci = floor(k);
	float cf = fract(k);
	float r0 = hash1(mod(ci, CORNERS) + 3.0);
	float r1 = hash1(mod(ci + 1.0, CORNERS) + 3.0);
	float jag = mix(0.62 + 0.5 * r0, 0.62 + 0.5 * r1, cf);
	float edge = hole_size * breach * jag;
	if (breach > 0.001 && ang < edge) {
		discard;
	}
	// Cracks: one hair line running out from each corner (each its own length), and two short
	// cross cracks joining neighbours. Thin and bright where they catch the light; the glass
	// between them stays clear.
	float corner_d = min(cf, 1.0 - cf) / CORNERS * 6.2831853 * sin(max(ang, 0.02));
	float near_i = mod(ci + step(0.5, cf), CORNERS);
	float reach = hole_size * breach * (1.2 + 2.2 * hash1(near_i + 11.0));
	float past = ang - edge;
	float line_w = 0.004 + fwidth(ang) * 1.2;
	float ray = (1.0 - smoothstep(0.0, line_w, corner_d)) * step(0.0, past) * (1.0 - smoothstep(reach * 0.7, reach, ang));
	float ring_r = hole_size * breach * (1.25 + 0.5 * hash1(ci + 21.0));
	float arc = (1.0 - smoothstep(0.0, line_w, abs(ang - ring_r))) * step(0.55, hash1(ci + 31.0)) * step(edge, ang);
	float lip = 1.0 - smoothstep(0.0, line_w * 1.5, abs(past));
	float crack = breach * clamp(max(max(ray, arc), lip), 0.0, 1.0);
	float frost = 0.0;
	float fres = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 3.0);
	vec3 col = mix(glass.rgb, rib.rgb, r);
	col = mix(col, vec3(0.95, 0.98, 1.0), crack);
	ALBEDO = col;
	ALPHA = clamp(max(max(r, crack * 0.9), glass.a + fres * 0.35), 0.0, 1.0);
	ROUGHNESS = mix(0.05, 0.4, r);
	METALLIC = 0.1;
	SPECULAR = 0.6;
}
