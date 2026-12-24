shader_type spatial;
// [rime-fun] The pale streak behind the ice that comes down (sky_ice.gd): one ribbon along the whole
// way, turned to the camera here. UV.x: how far along the way (0..1), UV.y: side (0 or 1). NORMAL: the
// way's direction. `head`: where the ice is. Behind it the streak widens, thins and is gone.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform float head = 0.0;
uniform float after = 0.0;      // seconds since it landed
uniform float light = 1.0;
uniform vec3 shift = vec3(0.0); // the landing place moved a little: the end of the way bends with it

void vertex() {
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz + shift * UV.x * UV.x * UV.x;
	vec3 along = normalize(mat3(MODEL_MATRIX) * NORMAL);
	vec3 to_cam = CAMERA_POSITION_WORLD - p;
	vec3 side = normalize(cross(along, to_cam));
	float back = clamp((head - UV.x) * 3.2, 0.0, 1.0);
	float far = clamp(length(to_cam) / 260.0, 0.25, 1.6);
	p += side * (UV.y - 0.5) * mix(2.4, 11.0, back) * far;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(p, 1.0)).xyz;
}

void fragment() {
	float d = head - UV.x;
	float back = clamp(d * 3.2, 0.0, 1.0);
	float across = 1.0 - abs(UV.y - 0.5) * 2.0;
	float soft = smoothstep(0.0, mix(0.8, 1.0, back), across);
	float wisp = 0.72 + 0.28 * sin(UV.x * 61.0 + sin(UV.x * 23.0) * 2.0);
	float a = step(0.0, d) * soft * mix(0.9, wisp * 0.3, sqrt(back)) * (1.0 - smoothstep(0.55, 1.0, back));
	a *= mix(1.0, smoothstep(0.0, 0.22, d), clamp(after * 1.5, 0.0, 1.0));  // down: it lifts off the ground first
	a *= smoothstep(0.0, 0.06, UV.x) * (1.0 - smoothstep(0.0, 5.0, after));
	ALBEDO = mix(vec3(1.0, 0.98, 0.94), vec3(0.82, 0.92, 1.0), back) * light;
	ALPHA = a;
}
