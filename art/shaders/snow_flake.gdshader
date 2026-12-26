shader_type spatial;
render_mode unshaded, cull_disabled, skip_vertex_transform, shadows_disabled, depth_draw_never;

// One soft, uneven crystal at a real depth. Its settling motion follows
// the tangent plane of the globe, independent of the camera's rotation.
uniform float strength : hint_range(0.0, 1.0) = 0.0;
uniform float daylight : hint_range(0.0, 1.0) = 1.0;
uniform bool gentle = false;
uniform float soft : hint_range(0.0, 1.0) = 0.0;  // a healed planet: fewer, larger flakes that rock as they sink
varying float opacity;

void vertex() {
	float age = INSTANCE_CUSTOM.y;
	float seed = fract(float(INSTANCE_ID) * 0.618034);
	float phase = seed * TAU + age * (11.0 + seed * 4.0);
	vec3 center = MODEL_MATRIX[3].xyz;
	if (!gentle) {
		vec3 up = center * inversesqrt(max(dot(center, center), 1.0));
		vec3 swirl = vec3(sin(phase), cos(phase * 1.2), sin(phase * 1.5));
		center += (swirl - up * dot(swirl, up)) * mix(0.22, 0.38, soft);
	}
	vec3 eye = (VIEW_MATRIX * vec4(center, 1.0)).xyz;
	float depth = length(eye);
	float near_fade = gentle ? smoothstep(3.5, 6.0, depth) : smoothstep(1.0, 2.5, depth);
	float fade = near_fade * (1.0 - smoothstep(10.0, 16.0, depth));
	fade *= smoothstep(0.0, 0.12, age) * (1.0 - smoothstep(0.80, 1.0, age));
	opacity = fade * smoothstep(0.0, 0.42, strength - seed * 0.58) * (gentle ? 0.36 : 0.82);
	opacity *= 1.0 - soft * smoothstep(0.5, 0.7, fract(seed * 29.0));
	vec2 card = VERTEX.xy * mix(0.48, 1.0, fract(seed * 17.0)) * mix(1.0, 1.3, soft);
	if (!gentle) {
		card.y *= 0.75 + sin(phase) * 0.22;
	}
	VERTEX = eye + vec3(card, 0.0);
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	ALBEDO = mix(vec3(0.20, 0.32, 0.52), vec3(0.86, 0.94, 1.0), daylight);
	ALPHA = opacity * (1.0 - smoothstep(0.025, 1.0, dot(q, q)));
}
