shader_type spatial;
// Marks in Rime's loose snow (rime_trails.gd): flat strips end to end, one MultiMesh. Only shade, no
// light: a trough is a little darker than the snow round it, and a low sun darkens the wall it cannot
// reach. The snow blows in: the mark gets shallower, softer and narrower until it is gone.
//   MODEL_MATRIX     [0] and [1] half the width at the start and at the end, [2] the way, [3] the start
//   INSTANCE_CUSTOM  x when it was made, y 0 a trough / 1 two ruts, z metres along the trail, w its length
//   COLOR            r and g how strong it is at the start and at the end
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;

uniform float now = 0.0;
uniform float life_s = 170.0;
uniform float reach_m = 46.0;
uniform vec3 sun = vec3(0.0);  // towards it, in the world; as long as the day is bright

varying vec2 at;          // -1..1 across, metres along
varying float strength;
varying flat float ruts;
varying flat float age;
varying float sun_side;   // -1..1: the sun stands on that side, low

void vertex() {
	float t = VERTEX.z + 0.5;
	vec3 side = mix(MODEL_MATRIX[0].xyz, MODEL_MATRIX[1].xyz, t);
	vec3 p = MODEL_MATRIX[3].xyz + MODEL_MATRIX[2].xyz * t + side * VERTEX.x * 2.0;
	at = vec2(VERTEX.x * 2.0, INSTANCE_CUSTOM.z + INSTANCE_CUSTOM.w * t);
	ruts = INSTANCE_CUSTOM.y;
	age = clamp((now - INSTANCE_CUSTOM.x) / life_s, 0.0, 1.0);
	vec3 seen = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
	vec3 start = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	strength = mix(COLOR.r, COLOR.g, t) * (1.0 - smoothstep(reach_m * 0.55, reach_m, length(seen)));
	sun_side = dot(sun, normalize(side));
	VERTEX = seen;
	NORMAL = vec3(0.0, 0.0, 1.0);
	// A hand's width nearer the eye than the ground it lies on, as art/shaders/ground_shade.gdshader: the
	// ground between two points of the trail is not level. Old and far ones shrink to nothing.
	bool shown = age < 1.0 && length(start) < reach_m + 10.0;
	POSITION = shown ? PROJECTION_MATRIX * vec4(seen * (1.0 - min(0.1 / max(length(seen), 0.2), 0.3)), 1.0) : vec4(2.0, 2.0, 2.0, 1.0);
}

void fragment() {
	float uneven = sin(at.y * 2.3) * 0.5 + sin(at.y * 5.7 + 1.3) * 0.3;
	float x = at.x;
	float d;
	if (ruts > 0.5) {
		x = (abs(at.x) - 0.6) * sign(at.x);
		d = abs(x) / (0.27 + 0.03 * uneven);
	} else {
		d = abs(at.x) / (0.86 + 0.1 * uneven);
	}
	// Fresh: a flat bottom with a clear edge. Old: a shallow dip.
	float dip = 1.0 - smoothstep(mix(0.45, 0.0, age), 1.0 - 0.25 * age, d);
	float wall = dip * (1.0 - dip) * 4.0;
	float shade = 0.16 * dip + wall * (0.05 + 0.26 * max(sign(x) * sun_side, 0.0));
	if (ruts > 0.5) {  // the cleats of a track, gone where they are finer than a pixel
		float bars = at.y * 6.5;
		float fine = clamp(1.5 - fwidth(bars) * 3.0, 0.0, 1.0);
		shade *= 1.0 + 0.4 * fine * (1.0 - age) * (smoothstep(0.3, 0.5, abs(fract(bars) - 0.5) * 2.0) - 0.5);
	}
	ALBEDO = vec3(0.012, 0.017, 0.03);
	ALPHA = clamp(shade * strength * (1.0 - age) * (1.0 - age * 0.4), 0.0, 0.6);
}
