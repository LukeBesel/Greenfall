shader_type spatial;
// The cracks in a plate (channel_plate.gd): ribbons over its top. UV.x = metres from the landing that makes
// this crack, UV.y = -1..1 across it, COLOR.r = which landing (0, 0.5, 1).
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_burley;

uniform vec3 reach = vec3(0.0);  // how far each landing's cracks have run
uniform float water = 0.0;  // the core opens and dark water shows

varying float which;

void vertex() {
	which = COLOR.r;
}

void fragment() {
	float far = which < 0.25 ? reach.x : (which < 0.75 ? reach.y : reach.z);
	float tip = far - UV.x;
	float open = smoothstep(0.0, 0.9, tip);
	float across = abs(UV.y);
	float jag = 0.12 * sin(UV.x * 23.0) + 0.08 * sin(UV.x * 57.0);
	float white = (1.0 - smoothstep(0.45, 1.0, across + jag)) * open;
	float core = (1.0 - smoothstep(0.16 + 0.22 * water, 0.24 + 0.26 * water, across + jag * 0.4)) * smoothstep(0.35, 1.4, tip);
	ALBEDO = mix(vec3(0.8, 0.87, 0.91), vec3(0.02, 0.09, 0.14), core * mix(0.12, 1.0, smoothstep(0.0, 0.4, water)));
	ALPHA = clamp(max(white * 0.9, core), 0.0, 1.0) * step(0.0, tip);
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);  // both sides face up
	ROUGHNESS = 0.7;
	SPECULAR = 0.2;
}
