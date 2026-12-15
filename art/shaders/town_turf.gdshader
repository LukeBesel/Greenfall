shader_type spatial;
render_mode diffuse_burley, specular_disabled;

// A clipped lawn, with the last pass of the mower following its stone edging.
// UV is offset from this plot's centre in metres, UV2 its half dimensions.
uniform sampler2D grass : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 cut_direction = vec2(1.0, 0.0);
uniform float spread = 1.0;
varying vec2 town;

void vertex() {
	town = VERTEX.xz;
	// Unroll from inside each bed. No fragment discard, and no sweep across a path.
	VERTEX.xz -= UV * (1.0 - spread);
}

void fragment() {
	vec2 near_edge = abs(UV) - UV2;
	float radius = min(UV.x * UV.y > 0.0 ? 1.62 : 0.78, min(UV2.x, UV2.y) * 0.73);
	vec2 p = near_edge + vec2(radius);
	float inset = radius - (length(max(p, vec2(0.0))) + min(max(p.x, p.y), 0.0));
	float aa = clamp(fwidth(inset), 0.005, 0.15);
	float lip = min(0.087, radius * 0.26);
	// A broad, dappled change in moisture under finer cropped blades. Keep
	// the two texture scales in the same range on linear and GL renderers.
	vec2 grass_sample = vec2(texture(grass, town * 0.25).g,
		texture(grass, town.yx * 0.052 + vec2(0.38, 0.11)).g);
	if (!OUTPUT_IS_SRGB) {
		grass_sample = sqrt(grass_sample) + 0.018;
	}
	float grain = grass_sample.x;
	float damp = smoothstep(0.17, 0.31, grass_sample.y);
	float row = dot(town, cut_direction) + 0.12 * damp;
	float stripe = sin(row * 2.36) * (1.0 - smoothstep(0.38, 1.45, fwidth(row)));
	vec3 blades = mix(vec3(0.180, 0.239, 0.091), vec3(0.106, 0.197, 0.122), damp);
	float border = smoothstep(0.18 - aa, 0.49 + aa, inset + (grain - 0.24) * 0.6);
	vec3 cut = blades * (0.85 + border * (0.15 + 0.043 * stripe));
	cut *= clamp(0.44 + 2.3 * grain, 0.64, 1.33);

	// Mortar gaps along the straight runs die away at distance and on the rounded returns.
	float along = near_edge.x > near_edge.y ? UV.y : UV.x;
	float joint = abs(fract(along / 0.73) - 0.5);
	float mortar = (1.0 - smoothstep(0.002, 0.019 + aa, joint))
		* (1.0 - smoothstep(0.02, 0.08, aa)) * (1.0 - smoothstep(-radius, 0.0, min(p.x, p.y)));
	vec3 stone = vec3(0.32, 0.30, 0.257) * (0.85 + grain * 0.52 - mortar * 0.42);
	stone *= mix(0.53, 1.0, smoothstep(0.0, 0.036 + aa, inset));
	vec3 surface = mix(stone, cut, smoothstep(lip - aa, lip + aa, inset));
	float groove = 1.0 - smoothstep(0.0, 0.031 + aa, abs(inset - lip));
	ALBEDO = surface * COLOR.r * (1.0 - 0.37 * groove * (1.0 - smoothstep(0.02, 0.1, aa)));
	ROUGHNESS = 0.94;
}
