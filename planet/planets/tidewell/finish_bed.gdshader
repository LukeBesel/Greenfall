shader_type spatial;
// [tw-finish] The finish set's ground: the sea bed, the shore and the islands (one height field each).
// Vertex colour: r rock, g green growth above the water. Foul: grey silt and sludge. Clean: pale rippled
// sand under water with the light's net on it, turf and warm rock over it.
render_mode diffuse_burley, specular_schlick_ggx, fog_disabled;
#include "res://planet/planets/tidewell/finish_lib.gdshaderinc"

uniform sampler2D sand_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 wpos;
varying vec3 wn;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 p = wpos.xz;
	vec3 cam = CAMERA_POSITION_WORLD - wpos;
	float dist = length(cam);
	float wet = smoothstep(0.10, -0.12, wpos.y);
	float reefed = smoothstep(-3.0, 2.0, wake_r - distance(p, wake_at));
	float clean = mix(smoothstep(-1.0, 4.0, line_d(p)), reefed, under);
	float n1 = fbm(p * 0.35);
	float n2 = vnoise(p * 2.7);
	// Sand, in ripples where the water lies over it.
	float bend = fbm(p * 0.16) * 9.0;
	float rip = sin(p.y * 5.2 + p.x * 1.1 + bend);
	float near = 1.0 - smoothstep(10.0, 34.0, dist);
	vec3 sand = texture(sand_tex, p * 0.31).rgb;
	float grain = dot(sand, vec3(0.333));
	sand = mix(vec3(0.60, 0.51, 0.37), vec3(0.80, 0.73, 0.58), n1) * (0.55 + 0.9 * grain);
	sand *= mix(1.0, 0.90 + 0.12 * rip, near * wet);
	sand *= mix(0.74, 1.0, smoothstep(0.02, 0.5, abs(wpos.y - 0.05)));  // the wet edge is darker
	vec3 stone = texture(rock_tex, p * 0.19 + wpos.y * 0.13).rgb;
	vec3 rock = stone * mix(vec3(0.95, 0.80, 0.72), vec3(0.72, 0.62, 0.74), n1) * 1.25;
	rock = mix(rock, vec3(0.50, 0.20, 0.30), wet * smoothstep(0.52, 0.72, fbm(p * 1.3 + 7.0)) * 0.75);  // coralline crust
	vec3 turf = mix(vec3(0.10, 0.22, 0.055), vec3(0.25, 0.36, 0.10), n1) * (0.65 + 0.6 * n2);
	float rocky = smoothstep(0.35, 0.65, COLOR.r + (n2 - 0.5) * 0.35);
	vec3 good = mix(sand, rock, rocky);
	good = mix(good, turf, smoothstep(0.35, 0.65, COLOR.g + (n1 - 0.5) * 0.5) * (1.0 - wet));
	// Foul: silt over everything, darker in the hollows; on land dead crust.
	vec3 silt = mix(vec3(0.105, 0.095, 0.075), vec3(0.20, 0.185, 0.15), n1) * (0.55 + 0.75 * grain);
	silt *= 1.0 + 0.5 * under;
	vec3 alb = mix(silt, good, clean);
	vec3 tint = sunk(wpos.y);
	float over = 1.0 - under;
	alb *= mix(tint, tint * tint, over);
	float net = 0.0;
	if (wpos.y < 0.0 && dist < 60.0) {
		vec2 at = p + sun_dir.xz / max(sun_dir.y, 0.3) * wpos.y;
		net = caustic(at) * smoothstep(-0.02, -0.5, wpos.y) * exp(wpos.y * 0.10) * max(wn.y, 0.0);
		net *= mix(clean, under_clean, under) * (mood.y + 0.06 * mood.z) * (1.0 - smoothstep(30.0, 60.0, dist));
	}
	vec3 glow = alb * net * 1.05;
	float f;
	vec3 air;
	if (under > 0.5) {
		f = water_haze(dist);
		air = water_col(-cam / dist);
	} else {
		f = 1.0 - exp(-dist * mix(0.0016, 0.0065, mood.x));
		air = sky_col(normalize(vec3(-cam.x, 0.02, -cam.z)), 0.0);
	}
	ALBEDO = alb * (1.0 - f);
	EMISSION = glow * (1.0 - f) + air * f;
	ROUGHNESS = mix(0.95, 0.6, wet);
	SPECULAR = 0.25 * (1.0 - f) * (1.0 - wet);
	vec3 bump = vec3(0.0);
	bump.x = -cos(p.y * 5.2 + p.x * 1.1 + bend) * 0.10 * near * wet * (1.0 - rocky);
	bump.z = -cos(p.y * 5.2 + p.x * 1.1 + bend) * 0.30 * near * wet * (1.0 - rocky);
	vec3 dn = dnoise(p * 3.1);
	bump.xz -= dn.yz * 0.22 * rocky * near;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(wn + bump), 0.0)).xyz);
}
