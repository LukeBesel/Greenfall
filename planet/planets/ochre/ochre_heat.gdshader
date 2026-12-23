shader_type spatial;
// [planet-ochre] The smelter stack's heat: a column of rising, wobbling air above the mouth that
// bends what is behind it. No smoke, no colour of its own beyond a faint warm breath at the lip.
// A camera-facing card (billboard round the up axis): UV.y 0 at the top, 1 at the mouth.
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float amount = 1.0;

float h21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y); }

void vertex() {
	// Turn the card to the camera round the model's up axis.
	vec3 up = normalize(MODEL_MATRIX[1].xyz);
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 to_cam = CAMERA_POSITION_WORLD - origin;
	vec3 right = normalize(cross(up, to_cam));
	vec3 world = origin + right * VERTEX.x * length(MODEL_MATRIX[0].xyz) + up * VERTEX.y * length(MODEL_MATRIX[1].xyz);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
}

void fragment() {
	float rise = 1.0 - UV.y;                       // 0 at the mouth, 1 at the top
	float width = mix(0.28, 0.5, rise);            // the column widens as it climbs
	float side = 1.0 - smoothstep(width * 0.4, width, abs(UV.x - 0.5 + (vn(vec2(UV.y * 3.0 - TIME * 0.25, 2.0)) - 0.5) * 0.18 * rise));
	float fade = smoothstep(0.0, 0.08, rise) * (1.0 - smoothstep(0.45, 1.0, rise));
	vec2 q = vec2(UV.x * 9.0, UV.y * 14.0 + TIME * 1.1);
	vec2 off = vec2(vn(q) - 0.5, vn(q + 31.0) - 0.5) * vec2(0.006, 0.004) * amount * side * fade;
	vec3 behind = textureLod(screen_tex, SCREEN_UV + off, 0.0).rgb;
	float breath = side * (1.0 - smoothstep(0.0, 0.3, rise)) * smoothstep(0.0, 0.04, rise);
	ALBEDO = behind + vec3(0.10, 0.05, 0.015) * breath * amount;
	ALPHA = clamp(side * fade * 1.4, 0.0, 1.0);
}
