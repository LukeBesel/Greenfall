shader_type spatial;
// The big wind's own sky (wind_sky.gd): a shell round the camera, drawn first of all that is
// see-through and behind everything solid. Low torn cloud goes over with the wind under a slate
// deck, a paler strip stays open along the horizon, rain hangs from the far clouds in slanting
// veils, and at the height of the storm a slow glow swells and fades behind them.
// At strength 0 the shell is not drawn at all: the planet's own sky (orbit_sky.gdshader) is untouched.
render_mode unshaded, cull_front, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float strength = 0.0;   // 0 no storm .. 1 the night of the storm
uniform float day = 1.0;        // SkyDirector.daylight
uniform float rain = 0.0;
uniform vec2 drift = vec2(0.0); // how far the clouds have gone, in noise tiles
uniform vec3 up_dir = vec3(0.0, 1.0, 0.0);
uniform vec3 wind = vec3(1.0, 0.0, 0.0);
uniform vec3 horizon_col : source_color = vec3(0.4, 0.5, 0.52);  // the storm's fog, so far land melts into it
uniform vec3 deck_day : source_color = vec3(0.3, 0.38, 0.42);
uniform vec3 scud_day : source_color = vec3(0.15, 0.22, 0.26);
uniform vec3 deck_night : source_color = vec3(0.07, 0.115, 0.14);
uniform vec3 scud_night : source_color = vec3(0.028, 0.05, 0.068);
uniform vec3 glow_col : source_color = vec3(0.55, 0.78, 0.82);
uniform vec4 glow = vec4(1.0, 0.0, 0.0, 0.0);  // direction, how bright now

varying vec3 dir;

void vertex() {
	dir = mat3(MODEL_MATRIX) * VERTEX;
}

float bank(vec2 p) {
	return texture(noise_tex, p).r * 0.56 + texture(noise_tex, p * 2.17 + vec2(0.37, 0.11)).r * 0.29
		+ texture(noise_tex, p * 4.9 + vec2(0.71, 0.53)).r * 0.15;
}

void fragment() {
	vec3 d = normalize(dir);
	float e = dot(d, up_dir);
	float h = max(e, 0.0);
	vec3 side = cross(up_dir, wind);
	// A flat ceiling seen from below: the clouds crowd together toward the horizon.
	vec2 p = vec2(dot(d, wind), dot(d, side)) / (h + 0.16);
	float deck = bank(p * vec2(0.10, 0.13) - drift * 0.45);
	float torn = bank(p * vec2(0.17, 0.27) - drift + vec2(deck * 0.12, 0.0));
	float lit = bank(p * vec2(0.17, 0.27) - drift + vec2(deck * 0.12 + 0.02, 0.012));

	vec3 deck_c = mix(deck_night, deck_day, day);
	vec3 scud_c = mix(scud_night, scud_day, day);
	vec3 col = deck_c * mix(0.62, 1.32, smoothstep(0.34, 0.66, deck));
	float cover = mix(0.72, 0.44, strength);
	float scud = smoothstep(cover, cover + 0.17, torn);
	vec3 scud_lit = mix(scud_c, deck_c * 1.18, clamp(0.32 + (torn - lit) * 7.0, 0.0, 1.0) * 0.6);
	col = mix(col, scud_lit, scud * 0.85);

	// Behind the clouds, so their thick parts stay dark in front of it.
	float near_glow = exp(-(1.0 - dot(d, glow.xyz)) * 26.0) + 0.35 * exp(-(1.0 - dot(d, glow.xyz)) * 7.0);
	col += glow_col * near_glow * glow.w * mix(1.0, 0.25, scud) * mix(0.55, 1.2, deck);

	// The open strip under the deck and the rain that hangs across it.
	float strip = 1.0 - smoothstep(0.02, 0.2, h + (deck - 0.5) * 0.09);
	col = mix(col, horizon_col * mix(1.12, 1.3, day), strip * 0.85);
	float around = atan(dot(d, side), dot(d, wind));
	float lean = dot(cross(d, up_dir), side) * h * 1.3;
	float veil = texture(noise_tex, vec2(around * 0.4775 + lean * 0.4 + drift.x * 0.2, 0.31)).r
		* 0.7 + texture(noise_tex, vec2(around * 1.2732 + lean + drift.x * 0.5, 0.77)).r * 0.3;
	col = mix(col, scud_c * 1.25, smoothstep(0.38, 0.8, veil) * strip * strip * smoothstep(0.0, 0.05, h) * rain * 0.6);
	col = mix(horizon_col, col, smoothstep(-0.02, 0.05, e));

	float thin = mix(smoothstep(cover - 0.16, cover + 0.12, max(torn, deck)), 1.0, smoothstep(0.3, 0.85, strength));
	float body = smoothstep(0.0, 0.55, strength) * thin * mix(0.94, 0.985, strength);
	ALBEDO = col;
	ALPHA = clamp(max(body, strip * smoothstep(0.0, 0.7, strength) * 0.9), 0.0, 1.0) * smoothstep(-0.12, -0.02, e);
}
