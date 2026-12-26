shader_type spatial;
// The living light a small turtle wakes in the water: a pool round it and a tail behind.
// INSTANCE_CUSTOM.r = how bright. A flat card, +z the way it swims.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec3 life : source_color = vec3(0.24, 0.9, 0.82);
varying float bright;

void vertex() {
	bright = INSTANCE_CUSTOM.r;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float y = p.y - 0.35;
	float pool = exp(-(p.x * p.x * 9.0 + y * y * 16.0));
	float tail = exp(-p.x * p.x * 40.0) * smoothstep(-1.0, 0.3, p.y) * (1.0 - smoothstep(0.3, 0.5, p.y));
	float rim = (1.0 - smoothstep(0.75, 1.0, abs(p.x))) * (1.0 - smoothstep(0.75, 1.0, abs(p.y)));
	ALBEDO = life * (pool + tail * 0.45) * rim * bright;
}
