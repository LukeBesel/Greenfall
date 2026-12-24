shader_type spatial;
// [late] Shell concrete: a pale, warm cast stone full of broken shell, darker and a little green where the water
// reaches it. `core` 1: the trunk's inside, wet all over, lit from within by night. COLOR as in the art kit.
render_mode diffuse_burley, specular_schlick_ggx;

uniform float night = 0.0;
uniform float core = 0.0;
uniform vec3 base : source_color = vec3(0.67, 0.60, 0.50);
uniform vec3 glow : source_color = vec3(0.14, 0.72, 0.62);
uniform sampler2D alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D arm : filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 op;
varying vec3 on;

float h31(vec3 p) { p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3)); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float n3(vec3 x) { vec3 i = floor(x); vec3 f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h31(i), h31(i + vec3(1, 0, 0)), f.x), mix(h31(i + vec3(0, 1, 0)), h31(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h31(i + vec3(0, 0, 1)), h31(i + vec3(1, 0, 1)), f.x), mix(h31(i + vec3(0, 1, 1)), h31(i + vec3(1, 1, 1)), f.x), f.y), f.z); }

void vertex() { op = VERTEX; on = NORMAL; }

// A chip of shell per cell of a plane: x how much, y its own number.
vec2 chips(vec2 p) {
	vec2 i = floor(p);
	float a = h31(vec3(i, 1.0));
	float b = h31(vec3(i, 7.0));
	vec2 q = fract(p) - 0.5 - (vec2(a, b) - 0.5) * 0.4;
	float s = sin(a * 6.28), c = cos(a * 6.28);
	q = vec2(c * q.x - s * q.y, s * q.x + c * q.y);
	float d = length(q * vec2(1.0, 1.7 + b)) - 0.1 - 0.2 * b;
	return vec2(step(0.35, a) * (1.0 - smoothstep(-0.02, 0.03, d)), b);
}

void fragment() {
	vec3 w = pow(abs(on), vec3(4.0));
	w /= w.x + w.y + w.z;
	vec2 pl = w.y > 0.5 ? op.xz : (w.x > w.z ? op.zy : op.xy);
	vec3 tx = texture(alb, op.zy * 0.4).rgb * w.x + texture(alb, op.xz * 0.4).rgb * w.y + texture(alb, op.xy * 0.4).rgb * w.z;
	float rough = texture(arm, pl * 0.4).g;
	vec3 c = base * (0.35 + 1.15 * dot(tx, vec3(0.333)));
	c *= 0.9 + 0.2 * COLOR.b + 0.16 * (n3(op * 0.6) - 0.5);
	float near = 1.0 - smoothstep(0.006, 0.03, fwidth(pl.x) + fwidth(pl.y));
	vec2 a = chips(pl * 9.0);
	vec2 b = chips(pl * 21.0 + 4.0);
	vec3 shell = mix(vec3(0.92, 0.86, 0.76), vec3(0.80, 0.55, 0.46), smoothstep(0.55, 0.9, a.y));
	shell = mix(shell, vec3(0.36, 0.42, 0.42), step(0.92, a.y));
	c = mix(c, shell * 0.92, max(a.x * 0.6, b.x * 0.4) * near);
	c *= mix(0.72, 1.0, COLOR.g);
	c = mix(c, c * 1.12, COLOR.r * 0.6);
	float wet = 0.0;
	if (core > 0.5) {
		float ang = atan(op.x, op.z);
		float run = n3(vec3(ang * 5.0, op.y * 0.6 + TIME * 1.1, 2.0)) * 0.6 + n3(vec3(ang * 13.0, op.y * 1.3 + TIME * 1.9, 5.0)) * 0.4;
		wet = 1.0;
		c = mix(c * vec3(0.55, 0.72, 0.70), vec3(0.75, 0.92, 0.92), smoothstep(0.52, 0.8, run) * 0.7);
		EMISSION = glow * (0.45 + 0.9 * run) * night;
	} else {
		float r = length(op.xz);
		float line = 0.72 + 0.16 * n3(op * vec3(1.4, 0.0, 1.4));
		wet = 1.0 - smoothstep(line, line + 0.1, op.y);
		if (r > 12.5) {
			line -= 0.5;
			wet = 0.7 * (1.0 - smoothstep(line, line + 0.2, op.y));
		}
		c = mix(c, c * vec3(0.52, 0.62, 0.55), wet);
		// Long damp streaks on what stands under the falls.
		float st = smoothstep(0.5, 0.75, n3(vec3(op.x * 2.2, op.y * 0.35, op.z * 2.2))) * (1.0 - abs(on.y)) * smoothstep(1.4, 3.0, op.y);
		c *= 1.0 - st * vec3(0.3, 0.2, 0.22);
	}
	ALBEDO = c;
	ROUGHNESS = mix(0.62 + 0.3 * rough, 0.22, wet * 0.8);
	SPECULAR = 0.45;
}
