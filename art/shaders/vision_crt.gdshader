shader_type canvas_item;
// The vision as the old set shows it, filling the screen: a slightly bowed picture with soft
// scanlines, colour that bleeds sideways, a vignette, and static that gives way to the picture and
// takes it back. The static moves but its overall brightness stays level: nothing flashes.
uniform sampler2D pic : filter_linear, repeat_disable;
uniform float snow : hint_range(0.0, 1.0) = 1.0;
uniform float power : hint_range(0.0, 1.0) = 1.0;   // 0 off, 1 on (the picture opens from a line)
uniform float calm : hint_range(0.0, 1.0) = 0.0;    // reduced motion: still, soft grain
uniform float aspect = 1.7778;
uniform float lines = 270.0;

float h(vec2 p) {
	vec3 q = fract(p.xyx * 0.1031);  // even grain far from zero too: no stripes
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float n1(float x) {
	float i = floor(x);
	float f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(h(vec2(i, 3.0)), h(vec2(i + 1.0, 3.0)), f);
}

vec3 luma_chroma(vec2 uv, float spread) {
	// Sharp light, smeared colour, as a cheap set does it.
	vec3 c = texture(pic, uv).rgb;
	vec3 s = vec3(0.0);
	float w = 0.0;
	for (int i = -3; i <= 4; i++) {
		float k = 1.0 - abs(float(i) - 0.5) / 5.0;
		s += texture(pic, uv + vec2(float(i) * spread, 0.0)).rgb * k;
		w += k;
	}
	s /= w;
	float y = dot(c, vec3(0.299, 0.587, 0.114));
	float ys = dot(s, vec3(0.299, 0.587, 0.114));
	return max(s + (y - ys) * 1.05, vec3(0.0));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	p *= 1.0 + dot(p.yx * p.yx, vec2(0.018, 0.022));
	float open = max(power, 0.004);
	p.y /= smoothstep(0.0, 0.75, open);
	vec2 uv = p * 0.5 + 0.5;
	float t = TIME * mix(1.0, 0.25, calm);
	// The picture leans a little where the signal is weak.
	float tear = (n1(uv.y * 9.0 + t * 1.3) - 0.5) * 0.09 * snow * snow + (n1(uv.y * 40.0 - t * 3.0) - 0.5) * 0.012 * snow;
	float roll = (n1(uv.y * 3.0 + t * 0.21) - 0.5) * 0.0016;
	vec2 q = uv + vec2(tear * (1.0 - calm * 0.8) + roll, 0.0);
	vec3 c = luma_chroma(clamp(q, 0.001, 0.999), 0.0016 + 0.004 * snow);
	// Static: fine grain in short dashes, level in brightness.
	vec2 g = vec2(floor(uv.x * 300.0 * aspect * 0.45), floor(uv.y * lines));
	float fr = mod(floor(TIME * mix(24.0, 6.0, calm)), 211.0);
	float a = h(g + vec2(fr * 7.31, fr * 3.17));
	float b = h(vec2(floor(g.x * 0.33), g.y) + vec2(fr * 1.7, fr * 9.1));
	float st = mix(0.5, a * 0.6 + b * 0.4, mix(1.0, 0.45, calm));
	vec3 grey = vec3(0.30, 0.32, 0.34) * (0.25 + 1.1 * st) * (0.82 + 0.18 * n1(uv.y * 4.0 - t * 0.7));
	float where_ = smoothstep(0.0, 1.0, snow * 1.7 - 0.7 * n1(uv.y * 6.0 + t * 0.9));
	c = mix(c, grey, where_);
	c += (a - 0.5) * 0.028 * (1.0 - calm);
	float sl = 0.5 + 0.5 * cos(uv.y * lines * 6.28318);
	c *= mix(1.0, 0.86 + 0.18 * sl, 0.7);
	// A slow, faint band of light sinking through the glass.
	c *= 1.0 + 0.025 * sin(uv.y * 5.0 - t * 0.8) * (1.0 - calm);
	float v = dot(p * vec2(0.86, 0.9), p * vec2(0.86, 0.9));
	c *= mix(1.0, 0.32, smoothstep(0.45, 1.75, v));
	vec2 e = smoothstep(vec2(1.0), vec2(0.975), abs(p));
	c *= e.x * e.y;
	c *= smoothstep(0.0, 0.2, power) * (1.0 + (1.0 - power) * 0.35);
	COLOR = vec4(c, 1.0);
}
