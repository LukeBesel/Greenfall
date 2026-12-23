shader_type spatial;
// [ochre-finish] One soft glint on each mirror of the Mirror Field as the suns catch them: the
// light runs along the rows once (`sweep` 0..1), never a flare. INSTANCE_CUSTOM.r is the mirror's
// place in its row.
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;  // fog on an added card shows its whole square

uniform float sweep = 0.0;
uniform float far_grow = 0.016;  // a far glint is drawn larger so it still reads (times the distance)
uniform float window = 0.1;    // how much of a row is lit at once
uniform vec3 tint : source_color = vec3(1.0, 0.93, 0.78);
varying float lit;

void vertex() {
	float at = sweep * 1.5 - 0.25;
	float d = (at - INSTANCE_CUSTOM.r) / window;
	lit = exp(-d * d) * step(0.001, sweep) * step(sweep, 0.999);
	float grow = max(1.0, distance(CAMERA_POSITION_WORLD, MODEL_MATRIX[3].xyz) * far_grow);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * grow, INV_VIEW_MATRIX[1] * grow, INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX *= step(0.002, lit);
	VERTEX.z += 1.8;  // in front of its own mirror, still behind anything nearer
}

void fragment() {
	vec2 q = UV - 0.5;
	float r = length(q) * 2.0;
	float core = exp(-r * r * 14.0);
	float halo = exp(-r * r * 3.5) * 0.3;
	float ray = exp(-abs(q.y) * 60.0) * exp(-abs(q.x) * 7.0) * 0.35;
	ALBEDO = tint * (core * 2.2 + halo + ray) * lit * 1.2 * smoothstep(1.0, 0.7, r);
}
