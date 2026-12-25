shader_type spatial;
// The faint glint over a find lying on clean ground (finds.gd): a small soft star that swells and
// fades once every few seconds. On the GPU, so nothing has to run for it.
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;
uniform vec3 tint = vec3(1.0, 0.70, 0.26);
uniform float phase = 0.0;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float halo = exp(-dot(p, p) * 9.0) * 0.45;
	float rays = exp(-abs(p.x) * 26.0) * exp(-abs(p.y) * 4.5) + exp(-abs(p.y) * 26.0) * exp(-abs(p.x) * 4.5);
	float rim = smoothstep(1.0, 0.6, length(p));
	float t = mod(TIME + phase, 5.5) / 1.8;
	float swell = t < 1.0 ? sin(t * PI) : 0.0;
	ALBEDO = tint * (halo + rays * 0.8) * rim * swell * 0.8;
}
