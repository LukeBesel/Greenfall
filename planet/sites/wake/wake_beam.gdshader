shader_type spatial;
// The light of a landmark's lamp (act_beam.gd): a cone of lit haze along -z from the node, and what
// it falls on. The haze is summed along the view ray, so the beam is soft from every side and from
// inside it. The ground, sea, roofs and trash in it are brightened here from the depth picture: a
// real spot light would be one too many for most meshes (8 a mesh in Compatibility).
render_mode unshaded, blend_add, cull_front, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform vec3 color : source_color = vec3(1.0, 0.81, 0.55);
uniform float power = 0.0;       // 0 off .. 1 on
uniform float haze = 0.05;       // how much of the light the air shows
uniform float surface = 1.0;     // how much of it lit things give back
uniform float near_r = 0.4;      // the lamp's own radius (m)
uniform float spread = 0.1;      // metres wider for each metre along
uniform float reach = 80.0;
uniform float glare = 0.0;       // the camera is in the beam

varying vec3 at_local;
varying flat vec3 eye_local;

const int STEPS = 12;

void vertex() {
	at_local = VERTEX;
	eye_local = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

// The light at a place in the cone: soft at its sides, thinner as it widens, gone at its end.
float light_at(vec3 p) {
	float s = -p.z;
	float r = near_r + spread * max(s, 0.0);
	float q = dot(p.xy, p.xy) / (r * r);
	float side = max(0.0, 1.0 - q);
	float ends = smoothstep(0.0, 1.2, s) * (1.0 - smoothstep(0.55, 1.0, s / reach));
	return side * side * ends;
}

void fragment() {
	vec3 rd = normalize(at_local - eye_local);
	// Where the view ray runs inside the cone (its tip lies near_r / spread behind the lamp).
	vec3 o = eye_local - vec3(0.0, 0.0, near_r / spread);
	float k2 = spread * spread;
	float a = dot(rd.xy, rd.xy) - k2 * rd.z * rd.z;
	float b = dot(o.xy, rd.xy) - k2 * o.z * rd.z;
	float c = dot(o.xy, o.xy) - k2 * o.z * o.z;
	float h = b * b - a * c;
	if (h <= 0.0 || abs(a) < 0.000001) {
		discard;
	}
	h = sqrt(h);
	float r0 = min((-b - h) / a, (-b + h) / a);
	float r1 = max((-b - h) / a, (-b + h) / a);
	float t0 = r0;
	float t1 = r1;
	if (a < 0.0) {  // looking nearly along the beam: open at one end
		t0 = rd.z < 0.0 ? r1 : -10000.0;
		t1 = rd.z < 0.0 ? 10000.0 : r0;
	}
	// Between the lamp and the far end.
	float e0 = -eye_local.z / rd.z;
	float e1 = (-reach - eye_local.z) / rd.z;
	t0 = max(max(t0, min(e0, e1)), 0.0);
	t1 = min(t1, max(e0, e1));

	float raw = texture(depth_tex, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	raw = raw * 2.0 - 1.0;
#endif
	vec4 vp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
	float seen = min(length(vp.xyz / vp.w), 5000.0);

	float air = 0.0;
	float far_t = min(t1, seen);
	if (far_t > t0) {
		float dt = (far_t - t0) / float(STEPS);
		for (int i = 0; i < STEPS; i++) {
			vec3 p = eye_local + rd * (t0 + (float(i) + 0.5) * dt);
			float r = near_r + spread * max(-p.z, 0.0);
			air += light_at(p) / (0.8 + r) * dt;
		}
	}
	// Haze throws light forward: the beam is brighter when it comes toward the eye, up to a limit.
	float toward = rd.z;
	air *= haze * (0.75 + 0.55 * max(toward, 0.0) * max(toward, 0.0));
	air = air / (1.0 + 1.4 * air) * (1.0 - 0.75 * glare);

	float lit = 0.0;
	if (seen < 4000.0) {
		vec3 hit = eye_local + rd * seen;
		lit = light_at(hit) * mix(1.0, 0.55, clamp(-hit.z / reach, 0.0, 1.0));
	}
	vec3 there = min(texture(screen_tex, SCREEN_UV).rgb, vec3(1.2));
	ALBEDO = color * power * (air + lit * surface * (there + 0.012));
}
