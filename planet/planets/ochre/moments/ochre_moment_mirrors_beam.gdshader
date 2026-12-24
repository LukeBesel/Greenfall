shader_type spatial;
// Sam's light line: the sunbeam between the hand mirrors. One strip per stretch, turned to the
// camera round its own line (NORMAL = the way it runs), and a round soft spot where it lands (UV2.x = 1;
// 2: drawn a little nearer, for ground and glass it would sink into).
// Mixed, not added: added light is lost on pale sand at noon.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;

uniform vec3 tint : source_color = vec3(1.0, 0.5, 0.16);
uniform vec3 core : source_color = vec3(1.0, 0.84, 0.55);
uniform float strength = 1.0;

varying float power;

void vertex() {
	vec3 at = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	power = COLOR.a;
	float wide = UV2.y * max(1.0, length(at) / 26.0);  // still to be seen from the far end of the row
	if (UV2.x > 0.5) {
		at += vec3(UV * UV2.y, 0.0) + normalize(-at) * (UV2.x > 1.5 ? 0.35 : 0.0);
	} else {
		vec3 way = mat3(MODELVIEW_MATRIX) * NORMAL;
		at += normalize(cross(way, at) + vec3(1e-5)) * UV.x * wide;
	}
	VERTEX = at;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float r = UV2.x > 0.5 ? length(UV) : abs(UV.x);
	float soft = pow(clamp(1.0 - r, 0.0, 1.0), 1.5);
	float mid = smoothstep(0.55, 0.0, r);
	ALBEDO = mix(tint, core, mid) * 1.35;
	ALPHA = clamp(soft * power * strength, 0.0, 1.0);
}
