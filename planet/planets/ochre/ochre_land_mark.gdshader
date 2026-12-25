shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// [ochre-land] The shallow furrow Lumi's hover leaves in Ochre's sand for a moment (OchreLandMarks).
// It only darkens the ground that is there, so it takes the light, the shadow and the dust of the
// place without working any of them out. Each mark overlaps the next by half and thins out toward both
// its ends: multiplied, the row reads as one even furrow.
// Per instance (MultiMesh custom data): x = the second it was made (below 0: none), y = how deep.
uniform float now = 0.0;
uniform float life = 24.0;   // seconds until the wind has filled it
uniform int head = 0;        // the newest mark
uniform int count = 48;      // marks in the ring
uniform float depth = 0.36;

varying float deep;
varying float grain;

void vertex() {
	float age = now - INSTANCE_CUSTOM.x;
	float lives = INSTANCE_CUSTOM.x < 0.0 ? 0.0 : smoothstep(0.0, 0.5, age) * (1.0 - smoothstep(life * 0.3, life, age));
	// The oldest in the ring are gone before their place is needed again.
	int back = head - INSTANCE_ID;
	back = back < 0 ? back + count : back;
	lives *= 1.0 - smoothstep(0.5, 0.95, float(back) / float(count));
	deep = lives * INSTANCE_CUSTOM.y * depth;
	grain = float(INSTANCE_ID);
	if (lives <= 0.0) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	float x = abs(UV.x * 2.0 - 1.0);
	float along = 1.0 - abs(UV.y * 2.0 - 1.0);
	float wave = 0.05 * sin(UV.y * 6.283 + grain * 2.4);
	float groove = 1.0 - smoothstep(0.12, 0.66 + wave, x);
	float rim = smoothstep(0.6, 0.76, x) * (1.0 - smoothstep(0.76, 1.0, x));  // the sand pushed aside catches a little light
	ALBEDO = vec3(exp(deep * along * (rim * 0.3 - groove)));
}
