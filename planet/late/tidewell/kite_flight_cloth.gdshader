shader_type spatial;
// [late] Sailcloth of The Kite Flight: sails, streamers and signal flags. COLOR.rgb the cloth (linear), COLOR.a how
// freely it moves; UV 0..1 across one sewn panel; UV2 = metres from where it is tied, phase.
// It throws a shadow but takes none: thin cloth would only stripe itself.
render_mode cull_disabled, shadows_disabled, diffuse_lambert_wrap, specular_schlick_ggx;
uniform float night = 0.0;
uniform float sway = 0.45;     // metres at the loose end
uniform float lit = 0.12;      // how much of the lamps' light the cloth holds at night
uniform float lamp_h = 0.0;    // tall sails: lit from lamps at the foot, fading over this many metres (0 = evenly)
varying float up;
varying vec3 cloth;

void vertex() {
	cloth = COLOR.rgb;
	up = VERTEX.y;
	float w = COLOR.a;
	float t = TIME * 2.3 + UV2.y;
	VERTEX += NORMAL * w * sway * (sin(t - UV2.x * 1.5) + 0.35 * sin(t * 1.7 - UV2.x * 3.1));
	VERTEX.y += w * sway * 0.3 * sin(t * 0.6 - UV2.x * 0.7);
	NORMAL = normalize(NORMAL + vec3(0.0, 0.0, 0.0001) + normalize(vec3(0.3, 0.1, 0.9)) * w * 0.35 * cos(t - UV2.x * 1.5));
}

void fragment() {
	vec2 e = min(UV, 1.0 - UV);
	vec2 fw = fwidth(UV) + 0.0001;
	float seam = 1.0 - smoothstep(0.012, 0.03, min(e.x, e.y));
	seam *= 1.0 - smoothstep(0.02, 0.12, max(fw.x, fw.y));
	ALBEDO = cloth * (1.0 - 0.28 * seam);
	ROUGHNESS = 0.82;
	SPECULAR = 0.25;
	BACKLIGHT = cloth * 0.45;
	float reach = lamp_h > 0.0 ? 0.35 + 1.5 * exp(-max(up - 4.0, 0.0) / lamp_h) + 0.7 * smoothstep(28.0, 37.0, up) : 1.0;
	EMISSION = cloth * mix(vec3(1.0), vec3(1.0, 0.8, 0.55), night) * night * lit * reach * (1.0 - 0.4 * seam);
}
