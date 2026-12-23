shader_type spatial;
// [tw-lost] Light in the water itself: 0 the long soft shafts from the surface, 1 the fine drift
// that every sea has, 2 the cyan mark at the next thing's grab point.
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform int kind = 0;
uniform vec3 tint : source_color = vec3(0.6, 0.95, 0.95);
uniform float strength = 1.0;

varying vec4 mine;
varying float far_fade;

void vertex() {
	mine = INSTANCE_CUSTOM;
	vec3 at = MODEL_MATRIX[3].xyz;
	vec3 eye = CAMERA_POSITION_WORLD;
	if (kind == 0) {
		// The quad turns about its own length (the sun's way) to face the eye.
		vec3 along = normalize(MODEL_MATRIX[1].xyz);
		vec3 side = normalize(cross(along, eye - at));
		vec3 w = at + MODEL_MATRIX[1].xyz * VERTEX.y + side * length(MODEL_MATRIX[0].xyz) * VERTEX.x * mix(1.3, 0.7, UV.y);
		POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
		far_fade = 1.0;
	} else {
		if (kind == 1) {
			float t = TIME * 0.05 + mine.r * 40.0;
			at += vec3(sin(t * 2.1 + mine.g * 9.0), sin(t * 1.3), cos(t * 1.7 + mine.b * 7.0)) * 0.8;
			at.y = mix(-0.2, 10.0, fract((at.y + 0.2) / 10.2 - TIME * 0.0035 * (0.5 + mine.g)));
		}
		float s = length(MODEL_MATRIX[0].xyz);
		vec4 v = VIEW_MATRIX * vec4(at, 1.0);
		far_fade = exp(v.z * 0.09) * smoothstep(1.0, 2.5, -v.z);
		if (kind == 2) {
			v.xyz *= 0.4;  // same place in the picture, never buried in what it marks
			far_fade = 1.0;
		}
		v.xy += VERTEX.xy * s * (kind == 2 ? 0.4 : 1.0);
		POSITION = PROJECTION_MATRIX * v;
	}
}

void fragment() {
	vec2 c = (UV - 0.5) * 2.0;
	float r = length(c);
	float a;
	if (kind == 0) {
		float edge = exp(-c.x * c.x * 5.5) * (0.72 + 0.28 * sin(c.x * 9.0 + TIME * 0.21 + mine.r * 20.0));
		float len = smoothstep(0.0, 0.3, UV.y) * pow(1.0 - UV.y, 1.3);
		a = edge * len * (0.62 + 0.38 * sin(TIME * (0.16 + mine.g * 0.13) + mine.r * 6.283)) * smoothstep(1.0, 0.75, abs(c.x));
	} else if (kind == 1) {
		a = exp(-r * r * 5.0) * (1.0 - smoothstep(0.7, 1.0, r)) * far_fade * (0.35 + 0.65 * mine.b);
	} else {
		float breath = 0.5 + 0.5 * sin(TIME * 1.7);
		float rr = mix(0.62, 0.7, breath);
		float ring = exp(-pow((r - rr) * 15.0, 2.0));
		// Four gaps make it a mark, not a halo.
		ring *= smoothstep(0.12, 0.3, abs(fract(atan(c.y, c.x) / 1.5707963 + TIME * 0.03) - 0.5));
		a = ring * 0.95 + exp(-r * r * 90.0) * 1.1 + exp(-r * r * 4.5) * 0.16;
		a *= 1.0 - smoothstep(0.9, 1.0, r);
	}
	ALBEDO = tint * a * strength;
	ALPHA = kind == 2 ? clamp(a, 0.0, 0.85) : 0.0;  // the mark also reads on white paint
}
