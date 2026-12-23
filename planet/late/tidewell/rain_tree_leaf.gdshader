shader_type spatial;
// [late] The Rain Tree's leaves: thick, frosted sea glass. The sun shines through them (their undersides are
// bright under it), a skin of water runs down to the lip, and by night they are lit from inside.
// UV: the place on the leaf, -1 to 1; UV2.x 0 in the middle to 1 at the rim, UV2.y 1 on top.
render_mode specular_schlick_ggx;

uniform float night = 0.0;
uniform vec3 deep : source_color = vec3(0.04, 0.29, 0.33);
uniform vec3 pale : source_color = vec3(0.38, 0.70, 0.62);
uniform vec3 glow : source_color = vec3(0.12, 0.72, 0.68);

varying vec3 lp;
varying float own;

float h21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y); }

void vertex() {
	lp = VERTEX;
	own = fract(dot(MODEL_MATRIX[3].xyz, vec3(0.137, 0.071, 0.193)));
}

void fragment() {
	float rho = UV2.x;
	float top = UV2.y;
	// Side veins run out and forwards from the midrib.
	float side = abs(UV.x);
	float v = fract((UV.y - side * 0.55) * 4.5 + 0.5) - 0.5;
	float aa = fwidth(UV.y * 4.5) + 0.02;
	float vein = 1.0 - smoothstep(0.05, 0.05 + aa * 1.5, abs(v));
	vein = max(vein * smoothstep(0.02, 0.1, side), 1.0 - smoothstep(0.02, 0.05, side));
	float cloud = vn(lp.xz * 0.8 + own * 40.0) * 0.6 + vn(lp.xz * 2.7 + own * 17.0) * 0.4;
	vec3 c = mix(deep, pale, clamp(rho * rho * 0.75 + cloud * 0.5 - 0.15 + (own - 0.5) * 0.25, 0.0, 1.0));
	c = mix(c, deep * 0.7, vein * 0.55);
	// Seeds in the glass, close up.
	vec2 q = lp.xz * 9.0;
	float seed = h21(floor(q));
	float dotm = (1.0 - smoothstep(0.08, 0.2, length(fract(q) - 0.5))) * step(0.86, seed) * (1.0 - smoothstep(0.02, 0.08, fwidth(lp.x)));
	c += dotm * 0.12;
	ALBEDO = c;
	ROUGHNESS = mix(0.38, 0.1, top);
	SPECULAR = 0.55;
	if (top > 0.5) {
		vec2 dir = normalize(UV + 0.0001);
		float a = atan(UV.x, UV.y);
		float f = vn(vec2(a * 9.0, rho * 5.0 - TIME * 0.8)) - 0.5;
		float f2 = vn(vec2(a * 21.0, rho * 9.0 - TIME * 1.3)) - 0.5;
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(dir.y * f, 0.0, -dir.x * f2, 0.0)).xyz * 0.25);
	}
	BACKLIGHT = pale * 0.9;
	float inner = mix(0.95, 0.5, rho) * (0.75 + 0.5 * cloud) * (1.0 - 0.6 * vein);
	EMISSION = glow * inner * night * mix(1.7, 1.15, top);
}
