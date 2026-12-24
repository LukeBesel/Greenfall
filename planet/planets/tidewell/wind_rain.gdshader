shader_type spatial;
// Rain driven by the wind (wind_streaks.gd): fine single streaks in a box round the camera, each
// lying along its own fall. The box wraps, so the drops stay where they are when the camera moves.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec3 box = vec3(22.0, 14.0, 22.0);
uniform vec3 gone = vec3(0.0);   // how far the rain has come, less the camera's own way (0..box)
uniform vec3 fall = vec3(6.0, -12.0, 0.0);  // m/s in the node's frame
uniform vec4 tint = vec4(0.8, 0.87, 0.9, 0.4);
uniform float amount = 1.0;      // share of the drops that fall

varying float shown;

void vertex() {
	vec3 seed = CUSTOM0.xyz;
	vec3 at = mod(seed * box + gone, box) - box * 0.5;
	vec3 along = normalize(fall + (seed.zxy - 0.5) * vec3(1.6, 0.0, 1.6));
	vec3 eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	vec3 to = at - eye;
	float far = length(to);
	float wide = max(0.0045, far * 0.00095);  // never thinner than a pixel, or it would flicker
	vec3 across = normalize(cross(along, to) + vec3(1e-5));
	VERTEX = at + across * UV.x * wide + along * UV.y * mix(0.3, 0.62, seed.y);
	NORMAL = vec3(0.0, 1.0, 0.0);
	shown = step(CUSTOM0.w, amount) * smoothstep(1.2, 3.2, far) * (1.0 - smoothstep(box.x * 0.34, box.x * 0.5, far)) * mix(0.55, 1.0, seed.x);
	if (shown <= 0.0) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	ALBEDO = tint.rgb;
	ALPHA = tint.a * shown * (1.0 - UV.y * UV.y) * (1.0 - abs(UV.x) * 0.6);
}
