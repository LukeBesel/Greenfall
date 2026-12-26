shader_type spatial;
render_mode unshaded, cull_disabled, skip_vertex_transform, shadows_disabled, depth_draw_never;
// Small things the air carries: sand, snow crystals, ash, pollen, petals, embers
// (planet/weather/weather_layer.gd). One MultiMesh, one draw. Every piece keeps its own place in a
// box that wraps round the camera, so nothing is moved or sent per piece: the script only sends how
// far the wind has carried the air (`travel`) and how far the camera has walked (`anchor`).
// Space: x, z along the ground, y up from the planet's middle (the node's own axes).

uniform vec3 box = vec3(12.0, 6.0, 12.0);   // half extents, metres
uniform vec3 travel = vec3(0.0);            // how far the wind has carried the air so far
uniform vec3 anchor = vec3(0.0);            // how far the camera has walked (wrapped to the box)
uniform vec3 drift = vec3(1.0, -0.1, 0.0);  // the air's present direction and speed, for streaks
uniform float strength : hint_range(0.0, 1.0) = 0.0;
uniform float size = 0.03;                  // metres
uniform float stretch = 0.0;                // seconds of its own path a piece is drawn out to
uniform float sway = 0.2;                   // metres it wanders off its line
uniform float sway_speed = 0.8;
uniform float shape : hint_range(0.0, 1.0) = 0.0;  // 0 a soft round grain, 1 a flat leaf that tumbles
uniform float alpha : hint_range(0.0, 1.0) = 0.6;
uniform vec3 tint = vec3(1.0);              // colour times the light of the hour (set by the script)
uniform vec3 tint_b = vec3(1.0);            // the other end of the mix, piece by piece
uniform float glow = 0.0;                   // own light: embers, fireflies. Breathes slowly, never flashes
uniform vec3 glow_tint = vec3(1.0, 0.5, 0.2);
uniform float glint = 0.0;                  // lit from behind when looking toward the sun
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform vec3 sun_tint = vec3(1.0, 0.8, 0.5);
uniform float clock = 0.0;                  // seconds, held still with reduced motion

varying flat vec4 paint;

void vertex() {
	vec4 seed = INSTANCE_CUSTOM;
	float pace = 0.75 + 0.5 * seed.w;
	vec3 full = box * 2.0;
	float ph = seed.x * 43.0 + seed.y * 91.0;
	float t = clock * sway_speed * (0.7 + 0.6 * seed.z);
	vec3 wander = vec3(sin(t + ph), 0.45 * sin(t * 1.3 + ph * 1.7), cos(t * 0.8 + ph * 0.6)) * sway;
	vec3 p = mod(seed.xyz * full + travel * pace + wander - anchor, full) - box;
	vec3 edge = abs(p) / box;
	float rim = 1.0 - smoothstep(0.72, 1.0, max(max(edge.x, edge.z), edge.y));

	vec3 eye = (MODELVIEW_MATRIX * vec4(p, 1.0)).xyz;
	float depth = max(-eye.z, 0.01);
	float near = smoothstep(0.9, 2.6, -eye.z);
	// Never thinner than a pixel and a half: smaller ones flickered. The rest comes off the opacity.
	float s = size * mix(0.55, 1.25, seed.w);
	float px = 2.0 * depth / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float drawn = max(s, px * 1.5);
	float thin = s / drawn;

	vec2 card = VERTEX.xy * drawn;
	if (shape > 0.5) {
		float a = t * 1.1 + ph;
		card = vec2(VERTEX.x, VERTEX.y * 0.55 * (0.35 + 0.65 * abs(sin(t * 0.9 + ph * 2.0)))) * drawn;
		card = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * card;
	} else if (stretch > 0.0) {
		vec3 dv = (MODELVIEW_MATRIX * vec4(drift * pace, 0.0)).xyz;
		// The path as the lens sees it: along the screen, nothing for a piece that comes straight on.
		vec2 along = dv.xy - eye.xy / eye.z * dv.z;
		float l = length(along);
		vec2 dir = l > 0.001 ? along / l : vec2(1.0, 0.0);
		l = min(l, 0.4 / stretch);  // beside the lens the path has no end: one grain once veiled the whole view
		card = dir * VERTEX.x * (drawn + l * stretch) + vec2(-dir.y, dir.x) * VERTEX.y * drawn;
		thin *= mix(1.0, 0.75, clamp(l * stretch / max(drawn * 8.0, 0.001), 0.0, 1.0));
	}
	VERTEX = eye + vec3(card, 0.0);

	float on = smoothstep(0.0, 0.3, strength * 1.3 - seed.z);  // a weaker spell carries fewer pieces
	vec3 to_sun = (VIEW_MATRIX * vec4(sun_dir, 0.0)).xyz;
	float back = pow(clamp(dot(normalize(eye), to_sun), 0.0, 1.0), 6.0) * glint;
	float breath = 0.55 + 0.45 * sin(clock * (0.5 + 0.5 * seed.w) + ph);
	vec3 lit = mix(tint, tint_b, seed.y) + sun_tint * back + glow_tint * glow * breath;
	float seen = alpha * rim * near * thin * on * (1.0 + back) * mix(1.0, breath, clamp(glow, 0.0, 1.0));
	paint = vec4(lit, seen);
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	ALBEDO = paint.rgb;
	ALPHA = clamp(paint.a, 0.0, 1.0) * (1.0 - smoothstep(shape > 0.5 ? 0.7 : 0.05, 1.0, dot(q, q)));
}
