shader_type spatial;
render_mode unshaded, blend_add, fog_disabled, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 glow : source_color = vec4(0.12, 0.91, 1.0, 1.0);
uniform float strength = 1.0;
uniform float reach = 1.0;
uniform float rain = 0.0;
varying vec2 offset;
varying vec3 paving;

void vertex() {
	offset = VERTEX.xz;
	paving = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Light gathers below the emitter. The longer, fractured highlight
	// lies toward the viewer, its small breaks fixed to the paving.
	float x = offset.x;
	float z = offset.y;
	float phase = dot(paving, vec3(11.3, 23.5, 36.7));
	float breaks = sin(dot(paving, vec3(37.2, -9.7, 15.4)));
	float ripple = 0.62 * sin(phase + breaks) + 0.38 * sin(1.43 * phase - 2.1 * breaks);
	float grain = mix(0.18, 1.0, smoothstep(-0.35, 0.48, ripple));
	float core = exp(-dot(offset, offset) * 92.0);
	float pool = exp(-(x * x * 13.0 + z * z * 9.0));
	float line = x + 0.019 * breaks;
	float tail = exp(-line * line * 90.0) * smoothstep(-0.12, 0.13, z);
	tail *= 1.0 - smoothstep(0.06, max(reach, 0.08), z);
	float light = 0.79 * core + 0.32 * pool + (0.31 + 0.29 * rain) * tail * grain;
	ALBEDO = glow.rgb * light * strength;
}
