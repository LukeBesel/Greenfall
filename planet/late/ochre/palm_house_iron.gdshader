shader_type spatial;
// [late works] The Palm House's painted iron and oiled wood: a calm satin paint, a little uneven, greyed by dust
// below. Colour from CUSTOM0 (a 0.15..0.45: wood). By night the paint goes deep, so that the lamplight behind the
// frame draws it as dark lines: the game's night fill is bright and would leave it pale.
render_mode diffuse_burley, specular_schlick_ggx;

uniform float night = 0.0;
varying vec3 op;
varying vec4 paint;

float h31(vec3 p) { p = fract(p * vec3(0.1031, 0.1030, 0.0973)); p += dot(p, p.yxz + 33.33); return fract((p.x + p.y) * p.z); }
float n3(vec3 x) { vec3 i = floor(x); vec3 f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h31(i), h31(i + vec3(1, 0, 0)), f.x), mix(h31(i + vec3(0, 1, 0)), h31(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h31(i + vec3(0, 0, 1)), h31(i + vec3(1, 0, 1)), f.x), mix(h31(i + vec3(0, 1, 1)), h31(i + vec3(1, 1, 1)), f.x), f.y), f.z); }

void vertex() { op = VERTEX; paint = CUSTOM0; }

void fragment() {
	vec3 c = pow(paint.rgb, vec3(2.2));
	bool wood = paint.a > 0.15 && paint.a < 0.45;
	float broad = n3(op * 1.7);
	float close = 1.0 - smoothstep(5.0, 14.0, length(VERTEX));
	float fine = mix(0.5, n3(op * vec3(23.0, 9.0, 23.0)), close);
	if (wood) {
		c *= 0.7 + 0.35 * n3(op * vec3(3.0, 40.0, 3.0)) + 0.25 * fine;
	} else {
		c *= 0.86 + 0.18 * broad + 0.1 * fine;
		c = mix(c, vec3(0.33, 0.2, 0.11), 0.22 * (1.0 - smoothstep(0.2, 2.2, op.y + broad)));  // dust from the yard
		c *= 1.0 + 0.25 * COLOR.r * close;                                                         // edges worn smooth
	}
	ALBEDO = c * mix(1.0, mix(0.62, 0.3, smoothstep(10.0, 24.0, length(VERTEX))), night);  // near by the lamps show the paint
	METALLIC = 0.0;
	ROUGHNESS = wood ? 0.6 : 0.42 + 0.16 * fine;
	SPECULAR = mix(0.4, 0.2, night);
	AO = COLOR.g;
}
