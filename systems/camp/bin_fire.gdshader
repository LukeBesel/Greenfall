shader_type spatial;
// The fire in the trash bin (systems/camp/bin_fire.gd), one draw: the ember bed, its glow up the
// inside of the walls and the red haze over the rim. UV2.x: 0 bed, 1 wall, 2 haze,
// 3 a barred slot in the outside, 4 the gap between two louvres.
// No real light: a glowing surface costs the graphics card next to nothing.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform float power = 1.0;   // 0 cold, 1 lit
uniform float flare = 0.0;   // 0 idle, 1 just fed
uniform float grade = 0.0;   // 0 the first bin, 1 the last: a hotter, finer bed
uniform float drift = 1.0;   // 0 holds the embers still (reduced motion)

varying flat float part;
varying flat float half_run;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 345.45));
	p += dot(p, p + 34.345);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	part = UV2.x;
	half_run = UV2.y;
	if (part > 1.5 && part < 2.5) {  // the haze stands upright and turns to the camera
		vec3 up = normalize(MODEL_MATRIX[1].xyz);
		vec3 to_cam = CAMERA_POSITION_WORLD - (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		vec3 side = normalize(cross(up, to_cam));
		vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz + side * UV2.y * length(MODEL_MATRIX[0].xyz);
		VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
	}
}

void fragment() {
	float t = TIME * drift;
	vec3 red = vec3(1.0, 0.03, 0.006);  // past about 1.0 the picture's tone curve turns it pink
	vec3 hot = mix(vec3(1.0, 0.15, 0.01), vec3(1.0, 0.3, 0.04), grade);
	float heat = power * (1.0 + 0.15 * grade + 0.6 * flare);
	if (part < 0.5) {
		vec2 p = UV * mix(7.0, 10.0, grade);
		float n = noise(p + vec2(t * 0.11, -t * 0.07)) * 0.62 + noise(p * 2.3 - vec2(t * 0.09, t * 0.13)) * 0.38;
		float vein = 1.0 - smoothstep(0.0, 0.16, abs(n - 0.5));
		float glow = clamp(vein * 0.8 + smoothstep(0.42, 0.8, n) * 0.55 + flare * 0.35, 0.0, 1.0) * min(heat, 1.25);
		ALBEDO = vec3(0.022, 0.016, 0.015) + red * (0.14 * heat + 0.2 * glow) + hot * glow * glow * 0.42;
		ALPHA = 1.0;
	} else if (part < 1.5) {
		float h = clamp(UV.y, 0.0, 1.0);
		float lick = noise(vec2(UV.x * 6.0, h * 1.6 - t * 0.35)) * 0.6 + noise(vec2(UV.x * 13.0, h * 3.0 - t * 0.6)) * 0.4;
		float up = clamp(1.15 - h * (1.25 - 0.55 * flare) + (lick - 0.5) * 0.9, 0.0, 1.0);
		ALBEDO = mix(red * 0.6, hot * (0.92 + 0.12 * flare), up * up);
		ALPHA = clamp((0.5 + 0.5 * up) * heat, 0.0, 0.97);
	} else if (part < 2.5) {
		float across = 1.0 - smoothstep(0.35, 1.0, abs(UV.x));
		float along = smoothstep(0.0, 0.12, UV.y) * pow(1.0 - UV.y, 1.8);
		ALBEDO = red * 0.6;
		ALPHA = across * along * power * (0.58 + 0.08 * grade + 0.36 * flare);
	} else {
		float n = noise(vec2(UV.x * 7.0, t * 0.4)) * 0.6 + noise(vec2(UV.x * 17.0, t * 0.7)) * 0.4;
		float lit = clamp(0.45 + 0.55 * n + 0.45 * flare, 0.0, 1.0) * (1.0 - 0.45 * UV.y);
		float ends = 1.0 - smoothstep(half_run - 0.05, half_run, abs(UV.x));
		vec3 fire = mix(red * 0.45, hot * (0.78 + 0.2 * flare), lit) * power;
		float open = part > 3.5 ? mix(0.35, 1.0, ends) : 1.0;
		if (part < 3.5) {  // upright bars and a frame, in dark metal
			float px = fwidth(UV.x);
			float bar = abs(fract(UV.x / 0.042) - 0.5) * 0.042;
			open = smoothstep(0.0, max(px, 0.002), 0.0165 - bar);
			open = mix(open, 0.62, smoothstep(0.012, 0.03, px));  // far off the bars melt together
			open *= step(abs(UV.y - 0.5), 0.36) * step(abs(UV.x), half_run - 0.012);
		}
		ALBEDO = mix(vec3(0.012, 0.012, 0.015), fire, open);
		ALPHA = 1.0;
	}
}
