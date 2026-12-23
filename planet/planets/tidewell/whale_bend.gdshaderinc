// How the whale's body moves (whale.gd). Shared by its skin, its nets and its shadow on the water.
// The model's own metres: +Z ahead, y up. CUSTOM0: x = how far out on a fin or fluke (0 on the
// body, 1 at its tip), y = which (0 body, 1 fin, 2 fluke).
uniform float size_m = 16.0;
uniform float phase = 0.0;
uniform float beat = 0.3;   // how hard the tail beats, 0 to 1
uniform float tail = 0.0;   // how far the tail hangs down (whale.gd _tail), in lengths
uniform float bend = 0.0;   // the body's curve in a turn, radians over its length

void whale_bend(inout vec3 v, inout vec3 n, vec4 part) {
	float z = v.z / size_m;
	float t = clamp((0.22 - z) / 0.72, 0.0, 1.0);
	float wave = phase + z * 4.2;
	float amp = beat * 0.085 * size_m;
	if (part.y > 0.5 && part.y < 1.5) {  // a fin rows slowly from its root
		float a = sin(phase * 0.5 + 0.6) * 0.2 * (0.4 + beat) * part.x;
		v.y += abs(v.x) * a;
		n = normalize(n + vec3(-sign(v.x) * a, 0.0, 0.0));
	}
	float y0 = sin(wave) * t * t * amp + sin(phase) * 0.004 * size_m * (1.0 - t);
	float slope = (cos(wave) * 4.2 * t * t - sin(wave) * 2.0 * t / 0.72) * amp / size_m;
	if (part.y > 1.5) {  // the fluke lags behind the tail and its tips curl
		float pitch = cos(wave - 1.1) * beat * 0.55;
		v.y += (v.z + 0.44 * size_m) * pitch;
		v.y -= sin(wave - 0.9) * beat * 0.05 * size_m * part.x * part.x;
		slope += pitch;
	}
	v.y += y0 - tail * size_m * t * t * t;
	slope += tail * 3.0 * t * t / 0.72;
	n = normalize(n + vec3(0.0, 0.0, -slope * n.y));
	float turn = bend * z;
	v.x += sin(turn) * z * size_m * 0.5;
	n.x += -n.z * turn;
}
