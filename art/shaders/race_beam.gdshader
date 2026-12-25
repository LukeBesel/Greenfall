shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
// The light over a race's next gate (planet/races/race_guide.gd): a tall column that turns to the camera, or
// (`tip`) the arrow that hangs under it. It shows through houses, arches, fog and sand, never gets thinner
// than a few pixels, and opens when Lumi comes near, so it never stands in the way.

uniform vec3 tint : source_color = vec3(0.35, 1.0, 0.55);
uniform float strength = 1.0;
uniform float wide = 1.6;     // metres
uniform float tall = 80.0;
uniform float low = 6.0;      // where it begins, metres over the ground
uniform bool tip = false;
uniform float flow = 1.0;     // 0 with reduced motion

varying float far;

void vertex() {
	vec3 foot = (MODELVIEW_MATRIX * vec4(0.0, low, 0.0, 1.0)).xyz;
	vec3 up = normalize((MODELVIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	vec3 side = normalize(cross(up, -foot) + vec3(0.00001, 0.0, 0.0));
	far = length(foot);
	float w = max(wide, far * (tip ? 0.055 : 0.03));  // still seen from the other end of the course
	float h = tip ? w : tall;
	float bob = tip ? sin(TIME * 2.0) * 0.18 * flow : 0.0;
	VERTEX = foot + side * VERTEX.x * w + up * ((VERTEX.y + 0.5) * h + bob);
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float near = smoothstep(9.0, 30.0, far);
	if (tip) {
		// A broad arrow pointing down, with a dark rim that holds it against a bright sky.
		float head = max(abs(q.x) * 0.72 + q.y * 0.62 - 0.52, -q.y - 0.1);
		float shaft = max(abs(q.x) - 0.3, max(q.y - 0.2, -q.y - 0.86));
		float d = min(head, shaft);
		float px = fwidth(d) + 0.01;
		float body = 1.0 - smoothstep(-px, px, d);
		float rim = 1.0 - smoothstep(0.09 - px, 0.09 + px, d);
		ALBEDO = mix(vec3(0.01, 0.07, 0.06), mix(tint, vec3(1.0), 0.25), body);
		ALPHA = max(body, rim * 0.75) * strength * mix(0.35, 1.0, near);
	} else {
		float r = abs(q.x);
		float core = 1.0 - smoothstep(0.16, 0.36, r);
		float halo = pow(1.0 - smoothstep(0.0, 1.0, r), 1.6);
		float up = 1.0 - UV.y;
		float fade = smoothstep(0.0, 0.03, up) * (1.0 - smoothstep(0.55, 1.0, up));
		ALBEDO = mix(tint * 0.7, mix(tint, vec3(1.0), 0.45), core);
		ALPHA = max(core * 0.95, halo * 0.65) * fade * strength * mix(0.12, 1.0, near);
	}
}
