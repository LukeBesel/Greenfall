shader_type spatial;
// The reef awake: light with no body to it. Drifting jellies (mode 0) and the soft halo round a lit
// colony (mode 1, turned to the eye). The colony halos wake with the coral: the same sum as
// wake() in tidewell_reef_coral.gdshader.
//   INSTANCE_CUSTOM = red, green, blue, a number of its own (mode 1: above 1 it is always lit)
//   mode 0: COLOR.r how near the bell's rim   COLOR.g how far down an arm   COLOR.b brightness
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform int mode = 0;
uniform float now = 0.0;
uniform vec3 from = vec3(0.0);
uniform float front = 0.0;
uniform float gain = 1.0;
uniform float wander = 0.0;      // metres a speck drifts about
varying vec3 col;
varying float bright;

void vertex() {
	float own = INSTANCE_CUSTOM.w;
	col = INSTANCE_CUSTOM.rgb;
	vec3 o = MODEL_MATRIX[3].xyz;
	if (mode == 0) {
		float p = sin(now * 1.35 + own * 6.283);
		VERTEX.xz *= 1.0 - 0.15 * p * COLOR.r;
		VERTEX.y += 0.09 * p * COLOR.r;
		float t = COLOR.g;
		VERTEX.x += sin(now * 1.1 - t * 4.5 + own * 9.0 + VERTEX.z * 3.0) * 0.2 * t;
		VERTEX.z += cos(now * 0.9 - t * 3.7 + own * 5.0 + VERTEX.x * 3.0) * 0.2 * t;
		VERTEX.y *= 1.0 + 0.08 * p * t;
		bright = COLOR.b * (0.85 + 0.15 * p);
	} else {
		vec3 eye = normalize(CAMERA_POSITION_WORLD - o);
		vec3 off = wander * vec3(sin(now * 0.17 + own * 91.0), 0.6 * sin(now * 0.13 + own * 57.0), cos(now * 0.15 + own * 73.0));
		VERTEX = off / max(length(MODEL_MATRIX[0].xyz), 0.001) + eye * 0.55 + INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y;
		float d = length((o - from) * vec3(1.0, 1.9, 1.0));
		float on = smoothstep(0.0, 8.0, front - d) * (0.75 + 0.25 * sin(now * 0.8 - d * 0.25 + own * 1.6));
		bright = own > 1.0 ? 1.0 : on;
	}
	bright *= exp(-length(CAMERA_POSITION_WORLD - o) * 0.03);
}

void fragment() {
	float a;
	if (mode == 0) {
		float f = dot(NORMAL, NORMAL) > 0.0001 ? 1.0 - abs(dot(normalize(NORMAL), VIEW)) : 0.5;
		a = mix(0.07 + 0.75 * f * f * f, 0.5, step(0.001, COLOR.g)) * (1.0 - COLOR.g * 0.85);
		a += 0.35 * smoothstep(0.82, 1.0, COLOR.r) * (1.0 - step(0.001, COLOR.g));
	} else {
		float r = length(UV * 2.0 - 1.0);
		a = max(1.0 - r, 0.0);
		a = a * a * (0.6 + 0.4 * a);
	}
	ALBEDO = col * a * bright * gain;
}
