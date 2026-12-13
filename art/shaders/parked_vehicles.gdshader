shader_type spatial;
#include "res://art/shaders/street_sky.gdshaderinc"
// Shared by the town, the fields and the driveways. Repairs restore the
// colour and shine of the enamel without changing the finish on the tyres.
varying vec4 tint;
varying vec3 finish;
varying float height;
varying vec3 up_view;

void vertex() {
	height = VERTEX.y;
	up_view = normalize(MODELVIEW_MATRIX[1].xyz);
	// Keep the horizon upright on vehicles lying on their roofs.
	float orientation = dot(MODEL_MATRIX[1].xyz, MODEL_MATRIX[3].xyz) < 0.0 ? -1.0 : 1.0;
	up_view *= orientation;
	bool paint = distance(CUSTOM0.rgb, vec3(1.0)) < 0.01;
	bool glass = distance(CUSTOM0.rgb, vec3(0.0, 0.0, 1.0)) < 0.01;
	bool steel = distance(CUSTOM0.rgb, vec3(0.616, 0.647, 0.643)) < 0.01;
	// The three lens finishes use the same batch as the rest of the trim.
	bool lens = distance(CUSTOM0.rgb, vec3(0.914, 0.894, 0.784)) < 0.01
		|| distance(CUSTOM0.rgb, vec3(0.722, 0.220, 0.161)) < 0.01
		|| distance(CUSTOM0.rgb, vec3(0.937, 0.565, 0.161)) < 0.01;
	// Glass can reuse the two trim channels for the pane orientation.
	finish = glass ? vec3(sign(NORMAL.x), orientation, float(abs(NORMAL.z) > 0.35))
		: vec3(lens ? -1.0 : float(paint), 0.0, float(steel));
	tint = vec4(paint ? INSTANCE_CUSTOM.rgb : CUSTOM0.rgb, INSTANCE_CUSTOM.a);
}

void fragment() {
	float restored = tint.a;
	vec3 n = normalize(NORMAL);
	float grazing = 1.0 - clamp(dot(n, VIEW), 0.0, 1.0);
	vec3 base = tint.rgb;
	float rough = 0.65;
	float metal = 0.0;
	float reflection = 0.0;
	vec2 pixel = max(fwidth(UV), vec2(0.0001));
	if (abs(finish.y) > 0.5) {
		// Keep the cabin behind the glass in the opaque street batch.
		// Project the nearest seat backs a short distance inside the pane.
		// The glass normal faces out and the UVs run across each window.
		vec3 roof = up_view * finish.y;
		vec3 across = normalize(cross(roof, n));
		float sideways = dot(VIEW, across);
		float above = dot(VIEW, roof);
		vec2 cabin = UV - vec2(sideways * 0.24, above * 0.51);
		float seat_x = mix(abs(cabin.x - (0.5 + finish.x * 0.18)), abs(abs(cabin.x - 0.5) - 0.252), finish.z);
		vec2 cap = max(vec2(seat_x - 0.066, abs(cabin.y - 0.43) * 0.44 - 0.045), 0.0);
		float blur = max(0.015, pixel.x + pixel.y * 0.4);
		float headrest = 1.0 - smoothstep(0.02 - blur, 0.02 + blur, length(cap));
		vec2 shoulder = max(vec2(seat_x - 0.094, (cabin.y - 0.195) * 0.55), 0.0);
		float seat = 1.0 - smoothstep(0.055 - blur, 0.055 + blur, length(shoulder));
		float inside = smoothstep(0.02, 0.40, cabin.y) * (1.0 - smoothstep(0.65, 0.90, cabin.y));
		inside *= 1.0 - 0.81 * max(headrest, seat) * (1.0 - smoothstep(0.035, 0.11, pixel.y));
		// Bow the reflected horizon a little at the curved edges.
		vec3 curved = normalize(n + across * ((UV.x - 0.5) * 0.32) + roof * ((UV.y - 0.5) * 0.26));
		float elevation = dot(reflect(-VIEW, curved), up_view);
		float sky = smoothstep(-0.11, 0.30, elevation);
		float shade = smoothstep(0.05, 0.98, UV.y);
		float film = 0.13 + 0.31 * sky + 0.46 * grazing * grazing;
		vec3 cabin_color = mix(vec3(0.055, 0.079, 0.098), vec3(0.205, 0.255, 0.265), inside);
		base = mix(cabin_color, mix(vec3(0.17, 0.235, 0.29), vec3(0.54, 0.68, 0.77), shade), film);
		n = curved;
		// A narrow rubber seal outlines each pane. Fade it at distance
		// so it never turns into a crawling line on the far kerb.
		vec2 edge = min(UV, 1.0 - UV);
		vec2 inset = vec2(0.016, 0.035);
		vec2 pane = smoothstep(inset - pixel, inset + pixel, edge);
		float clear = mix(1.0, pane.x * pane.y, 1.0 - smoothstep(0.04, 0.13, pixel.y));
		base = mix(vec3(0.065, 0.084, 0.092), base, clear);
		reflection = clear * sky * mix(0.74, 1.16, restored);
		rough = mix(0.24, 0.13, restored);
	} else if (finish.x < -0.5) {
		// A recessed reflector, silver upper lip and a few broad flutes.
		// Drop the ridges when they approach a single pixel. Lamps stay off.
		vec2 lens = UV * 2.0 - 1.0;
		float recess = 1.0 - smoothstep(0.66, 1.08, max(abs(lens.x), abs(lens.y)));
		float detail = 1.0 - smoothstep(0.04, 0.12, pixel.x);
		float ridges = 0.08 * cos(UV.x * 37.699) * detail;
		float lip = 1.0 - smoothstep(0.06, 0.24 + pixel.y, abs(lens.y - 0.58));
		base *= 0.46 + recess * (0.44 + ridges - lens.y * 0.19);
		base = mix(base, vec3(1.0, 0.96, 0.90), lip * recess * 0.48);
		reflection = 0.33 * recess;
		rough = 0.20;
	} else if (finish.x > 0.5) {
		float lightness = dot(base, vec3(0.21, 0.72, 0.07));
		vec3 faded = mix(base, vec3(lightness), 0.19) * 0.91;
		base = mix(faded, base, restored);
		// Soft falloff towards the rocker panel. No texture projected
		// over the paint, windows or rubber at any viewing distance.
		base *= mix(0.76, 1.0, smoothstep(0.25, 0.99, height));
		float shoulder = COLOR.r * smoothstep(0.05, 0.48, dot(n, up_view));
		base = mix(base, vec3(0.87, 0.92, 0.95), shoulder * mix(0.11, 0.21, restored));
		rough = mix(0.44, 0.23, restored);
		// The curve into the roof picks up the same soft light as the quay.
		reflection = smoothstep(-0.08, 0.45, dot(n, up_view)) * mix(0.22, 0.41, restored);
		metal = 0.06;
	} else if (finish.z > 0.5) {
		rough = 0.34;
		metal = 0.65;
	}
	ALBEDO = OUTPUT_IS_SRGB ? base : pow(base, vec3(2.2));
	EMISSION = street_reflection(VIEW, n, INV_VIEW_MATRIX, reflection * pavement_zenith.a);
	ROUGHNESS = rough;
	METALLIC = metal;
}
