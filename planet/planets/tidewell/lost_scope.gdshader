shader_type canvas_item;
render_mode unshaded;
// The harbour master's spyglass seen from the eyepiece: the dark tube round the glass, its turned
// brass ring, and the iris that opens in it. Everything inside the iris stays clear.

uniform vec2 area = vec2(1280.0, 720.0);  // the screen in its own units
uniform float radius = 295.0;             // of the glass, in the same units
uniform float rim = 19.0;                 // width of the brass ring
uniform float iris : hint_range(0.0, 1.0) = 0.0;
uniform float shade : hint_range(0.0, 1.0) = 0.0;  // darkness over the glass (reduced motion)
uniform float fade : hint_range(0.0, 1.0) = 0.0;   // of the whole picture
uniform float turn = 0.0;                 // how far the ring is turned, radians

const float BLADES = 11.0;
const vec2 LAMP = vec2(-0.45, -0.89);

float hash(float n) {
	return fract(sin(n * 91.345) * 47453.545);
}

// A metal's answer to a room: a few soft bands round the ring, as on turned brass.
float bands(float a) {
	float s = 0.5 + 0.5 * cos((a + 2.03) * 2.0);
	float b = 0.5 + 0.5 * cos(a * 5.0 + 0.7);
	return 0.62 * pow(s, 3.0) + 0.16 * b * b + 0.1;
}

vec3 brass(float l) {
	vec3 low = vec3(0.085, 0.052, 0.022);
	vec3 mid = vec3(0.52, 0.355, 0.145);
	vec3 high = vec3(0.97, 0.83, 0.55);
	return l < 0.5 ? mix(low, mid, l * 2.0) : mix(mid, high, l * 2.0 - 1.0);
}

void fragment() {
	vec2 p = (UV - 0.5) * area;
	float r = length(p);
	float a = atan(p.y, p.x);
	float px = max(length(vec2(dFdx(p.x), dFdy(p.y))) * 0.7, 0.0001);
	vec2 n = p / max(r, 0.001);
	float facing = dot(n, LAMP);

	// The glass: darker to its edge, a breath of coating high on the left.
	float e = r / radius;
	float dark = smoothstep(0.84, 1.0, e);
	dark = dark * dark * 0.72 + smoothstep(0.35, 1.0, e) * 0.10;
	float coat = smoothstep(0.62, 0.80, e) * smoothstep(0.97, 0.86, e) * smoothstep(0.80, 1.0, facing);
	vec3 col = mix(vec3(0.012, 0.012, 0.014), vec3(0.50, 0.62, 0.72), coat * 0.5);
	float alpha = max(dark, coat * 0.10);
	alpha = mix(alpha, 1.0, shade);
	col = mix(col, vec3(0.012), shade);

	// The iris: thin dark blades, each lying over the next.
	float ri = radius * 1.03 * iris;
	float over = smoothstep(ri - px, ri + px, r);
	if (over > 0.0 && r < radius + rim) {
		float along = (a - acos(clamp(ri / max(r, 0.001), 0.0, 1.0)) - iris * 1.1) / TAU * BLADES;
		float u = fract(along);
		float id = mod(floor(along), BLADES);
		float steel = 0.055 + 0.030 * hash(id + 1.0) + 0.045 * smoothstep(0.55, 1.0, u);
		float seam = BLADES * px / (TAU * max(r, 1.0));
		steel *= mix(0.35, 1.0, smoothstep(0.0, max(seam * 2.5, 0.012), u));
		steel += 0.05 * smoothstep(ri + 3.5, ri, r) * step(0.01, iris);
		steel *= 1.0 - 0.45 * smoothstep(0.7, 1.0, e);
		col = mix(col, vec3(1.0, 0.95, 0.88) * steel, over);
		alpha = max(alpha, over);
	}

	// The ring: a dark lip, a polished face with fine engraved strokes, a groove, a knurled edge.
	float t = (r - radius) / rim;
	float on = smoothstep(-px / rim, px / rim, t);
	if (on > 0.0) {
		float ta = a - turn;
		float lit = bands(a);
		float l;
		float face = smoothstep(0.17, 0.23, t);
		float lip = 0.16 + 0.30 * max(-facing, 0.0) + 0.10 * lit;
		l = mix(lip, 0.26 + 0.62 * lit + 0.035 * sin(r * 5.0), face);
		// The strokes are cut in: a dark cut, its lower side catching light.
		float deg5 = TAU / 72.0;
		float d = (fract(ta / deg5 + 0.5) - 0.5) * deg5 * r;
		float cut = smoothstep(0.55 + px, 0.55, abs(d)) * smoothstep(0.27, 0.30, t) * smoothstep(0.56, 0.53, t);
		float glint = smoothstep(0.55 + px, 0.55, abs(d - 1.1)) * smoothstep(0.27, 0.30, t) * smoothstep(0.56, 0.53, t);
		l += glint * 0.16;
		l *= 1.0 - cut * 0.72;
		float groove = smoothstep(0.045, 0.02, abs(t - 0.655));
		l *= 1.0 - 0.75 * groove;
		float knurl = smoothstep(0.69, 0.72, t);
		float k = sin(ta * 190.0);
		float round_ = 1.0 - pow(abs((t - 0.85) / 0.17), 3.0) * 0.6;
		l = mix(l, (0.16 + 0.55 * lit + 0.13 * k * (0.4 + lit)) * round_, knurl);
		l += 0.10 * smoothstep(0.03, 0.0, abs(t - 0.24)) * (0.3 + max(facing, 0.0));
		vec3 metal = brass(clamp(l, 0.0, 1.0));
		// Outside: the tube's blackened inside, the ring's soft shadow on it.
		float away = (r - radius - rim) / radius;
		float tube = 0.036 + 0.030 * exp(-away * 3.0) * (0.6 + 0.4 * facing);
		tube *= smoothstep(-0.03, 0.09, away + 0.02 * facing);
		tube += (hash(floor(FRAGCOORD.x) + floor(FRAGCOORD.y) * 157.0) - 0.5) * 0.004;
		vec3 outside = vec3(1.0, 0.93, 0.84) * tube;
		float end = smoothstep(1.0 - px / rim, 1.0 + px / rim, t);
		col = mix(col, mix(metal, outside, end), on);
		alpha = max(alpha, on);
	}
	COLOR = vec4(col, alpha * fade);
}
