shader_type spatial;
// [late works] The Palm House's plants. Vertex colours, tinted per plant; UV.x is the sway, UV.y 1 for bark.
// Light comes through the leaves. By night the lamps under them warm the inside of the house
// (the plant's own alpha: 1 indoors, less for what grows before the door).
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;

uniform float night = 0.0;
varying float indoors;
varying vec3 lp;

float h21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y); }

void vertex() {
	lp = VERTEX;
	vec3 o = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float ph = o.x * 0.9 + o.z * 0.7;
	float w = UV.x * UV.x;
	VERTEX.x += sin(TIME * 0.9 + ph + VERTEX.y * 0.6) * 0.05 * w;
	VERTEX.z += sin(TIME * 1.15 + ph * 1.3 + VERTEX.x) * 0.045 * w;
	VERTEX.y += sin(TIME * 0.8 + ph * 0.7 + VERTEX.x * 1.7) * 0.03 * w;
	indoors = COLOR.a;
}

void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	// Leaves: a pale midrib, veins running off it, a darker rim. UV2: across (-1..1) and along the leaf.
	float close = (1.0 - smoothstep(6.0, 16.0, length(VERTEX))) * step(0.0005, UV2.y) * (1.0 - step(0.5, UV.y));
	float across = abs(UV2.x);
	float rib = 1.0 - smoothstep(0.03, 0.11, across);
	float vein = smoothstep(0.32, 0.5, abs(fract((UV2.y - across * 0.22) * 7.0) - 0.5));
	c *= 1.0 + close * (rib * 0.4 + vein * 0.16 - 0.06 - smoothstep(0.72, 1.0, across) * 0.2);
	// Bark: fibres up the trunk and the scars of old fronds.
	float bark = step(0.9, UV.y);
	float fibre = vn(vec2(lp.x * 13.0 + lp.z * 17.0, lp.y * 19.0)) * 0.5 + vn(vec2(lp.x * 34.0 - lp.z * 31.0, lp.y * 23.0)) * 0.5;
	float scar = smoothstep(0.3, 0.5, abs(fract(lp.y * 5.2 + 0.25 * vn(lp.xz * 9.0)) - 0.5));
	c *= mix(1.0, (0.76 + 0.46 * fibre) * mix(1.0, 0.86, scar), bark);
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	// By night, seen from outside, what grows in the house stands dark before the lamplight; near by it is lit again.
	float near = 1.0 - smoothstep(9.0, 22.0, length(VERTEX));
	near = max(near, (1.0 - step(0.5, indoors)) * 0.55);  // the front garden stands in the light of the door
	ALBEDO = c * mix(1.0, mix(0.22, 0.75, near), night);
	ROUGHNESS = mix(0.52, 0.9, UV.y);
	SPECULAR = 0.35 * (1.0 - UV.y);
	BACKLIGHT = c * vec3(0.95, 0.9, 0.35) * (1.0 - UV.y) * 0.8 * mix(1.0, mix(0.15, 0.7, near), night);
	EMISSION = c * vec3(1.0, 0.66, 0.34) * night * indoors * mix(0.02, 0.6, near);
}
