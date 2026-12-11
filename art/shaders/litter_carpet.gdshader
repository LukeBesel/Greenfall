shader_type spatial;
render_mode cull_disabled;
// [art3] The litter carpet (planet/sites/sphere_litter.gd): one quad-ish sheet per piece, its kind
// (paper, cardboard, film, leaves, grit ...) picked from a 4 x 4 painted atlas by the instance
// colour's alpha, its outline cut by the atlas alpha. Instance colour rgb is the piece's tint.
// Distance: pieces drop out one by one (each by its own number) while the ones that stay grow and
// lean to the carpet's mean colour, so the far carpet is a quiet drift and its range ends without
// a line or sparkle. A dropped piece collapses in the vertex stage (no pixels are spent on it).
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_atlas : hint_normal, filter_linear_mipmap;
uniform float fade_from = 24.0;
uniform float fade_to = 60.0;
uniform float thin = 0.72;  // share of the pieces gone at the far end
uniform float grow = 0.9;   // how much the rest grow there
uniform vec3 far_mean : source_color = vec3(0.13, 0.115, 0.095);
uniform float far_amt = 0.5;
uniform float normal_depth = 0.9;

varying vec3 v_tint;
varying float v_far;
varying float v_seat;

void vertex() {
	float kind = min(15.0, floor(COLOR.a * 16.0));
	UV = (vec2(mod(kind, 4.0), floor(kind * 0.25)) + UV) * 0.25;
	vec3 origin = MODEL_MATRIX[3].xyz;
	float d = distance(origin, CAMERA_POSITION_WORLD);
	float f = smoothstep(fade_from, fade_to, d);
	float h = fract(sin(dot(origin, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
	float end = smoothstep(fade_to * 0.9, fade_to, d);
	if (h < f * thin || h < end) {
		VERTEX = vec3(0.0);
	} else {
		// Each four-triangle sheet has a raised centre. Bend opposite corners
		// away from it. The packed tint stays with the scrap during a sweep.
		float paper = (kind < 9.0 || kind == 13.0 || kind == 14.0) ? 1.0 : 0.0;
		float fold = clamp((COLOR.r - COLOR.b) * 12.0, -1.0, 1.0) * paper;
		float twist = fold * 0.21 * (1.0 - f);
		vec2 q = VERTEX.xz;
		// Set the low corners into the sheet's lift allowance. Preserve a
		// little clearance above the road, including on sloping ground.
		float curl = twist * q.x * q.y;
		VERTEX.y += curl - 0.035;
		NORMAL = normalize(vec3(q.x * 0.15 - twist * q.y, 1.0, q.y * 0.15 - twist * q.x));
		VERTEX.xz *= 1.0 + f * grow;
	}
	v_seat = smoothstep(-0.065, 0.025, VERTEX.y);
	v_tint = COLOR.rgb;
	v_far = f;
}

void fragment() {
	vec4 a = texture(atlas, UV);
	if (a.a < mix(0.5, 0.22, v_far)) {
		discard;
	}
	vec3 c = a.rgb * v_tint;
	// [a2] soiled toward its torn edge (the atlas alpha falls off there): the piece sits in the dirt
	c *= mix(0.55, 1.0, smoothstep(0.5, 0.95, a.a));
	// Low corners wick up water while the fold stays light and matte.
	float wet = (1.0 - v_seat) * (1.0 - v_far);
	c *= mix(vec3(1.0), vec3(0.78, 0.73, 0.68), wet);
	ALBEDO = mix(c, far_mean, v_far * far_amt);
	AO = 1.0 - 0.23 * wet;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	float dry = mix(0.61, 0.93, smoothstep(0.02, 0.25, l));
	ROUGHNESS = mix(dry, 0.57, wet * 0.65);
	NORMAL_MAP = texture(normal_atlas, UV).rgb;
	NORMAL_MAP_DEPTH = normal_depth * (1.0 - v_far);
}
