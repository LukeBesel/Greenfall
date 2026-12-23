shader_type spatial;
// [ochre-finish] The stream's banks (story/finish/ochre_finish_set.gd): the same triangles as the
// ground beside the channel, drawn just over it. Damp earth follows the water (`front`, metres),
// green follows the damp (`green_front`). UV.x is metres from the stream, UV.y metres along it,
// COLOR.r 1 on level ground, 0 on a wall.
render_mode depth_draw_never, shadows_disabled, cull_back;

uniform float front = 0.0;
uniform float green_front = 0.0;
uniform float time_s = 0.0;
uniform sampler2D tex_leaf : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 wpos;

float h21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y); }

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// A hair toward the camera, more with distance, so it never fights the ground under it.
	vec3 to_cam = CAMERA_POSITION_WORLD - wpos;
	float d = length(to_cam);
	VERTEX += (inverse(MODEL_MATRIX) * vec4(normalize(to_cam) * (0.03 + d * 0.0006), 0.0)).xyz;
}

void fragment() {
	float lat = abs(UV.x);
	float s = UV.y;
	float level = COLOR.r;
	float n1 = vn(wpos.xz * 0.45);
	float n2 = vn(wpos.xz * 1.7 + 9.0);
	// Down a wall the spray wets the rock well to both sides, in ragged vertical tongues.
	float drip = vn(vec2(UV.x * 1.9, s * 0.12));
	float wet_w = (2.3 + n1 * 1.5) * mix(1.5 + drip * 1.4, 1.0, level);
	float wet = (1.0 - smoothstep(wet_w * 0.55, wet_w, lat)) * smoothstep(0.0, 6.0, front - s);
	float reach = mix(4.5, 12.0, n1) * mix(0.45, 1.0, level);
	float grown = smoothstep(0.0, 30.0, green_front - s - lat * 2.0);
	float green = (1.0 - smoothstep(reach * 0.5, reach, lat + (n2 - 0.5) * 1.6)) * grown * smoothstep(0.15, 0.5, n2 + grown * 0.6);
	green *= mix(0.5, 1.0, level) * smoothstep(1.1, 2.0, lat);  // never over the water itself
	vec3 leaf = texture(tex_leaf, wpos.xz * 0.3).rgb * vec3(0.72, 0.98, 0.5);
	vec3 damp = vec3(0.2, 0.115, 0.07) * (0.8 + 0.4 * n2);
	float a_wet = wet * mix(0.74, 0.62, level) * smoothstep(0.6, 1.5, lat);
	float a = max(a_wet, green * 0.92);
	ALBEDO = mix(damp, leaf, clamp(green * 1.4, 0.0, 1.0));
	ROUGHNESS = mix(mix(0.85, 0.32, level), 0.9, clamp(green * 1.4, 0.0, 1.0));  // wet rock on a wall stays dark, no sky glare
	SPECULAR = mix(0.15, 0.45, level);
	ALPHA = a;
}
