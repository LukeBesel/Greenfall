shader_type spatial;
// [planet-rime] Clear lake ice cut to shape (night_props.gd): lenses, prisms, blocks, shards, crusts.
// Opaque on purpose, so nothing sorts wrongly: the look into the depth is done here. The eye's ray is
// bent into the ice and meets fracture sheets, air bubbles and the dark inside. All in the mesh's own
// space, so nothing swims while the globe turns. Vertex COLOR.r = 1 on cut edges (they catch the light).
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec3 deep : source_color = vec3(0.035, 0.19, 0.33);
uniform vec3 body : source_color = vec3(0.27, 0.58, 0.74);
uniform vec3 pale : source_color = vec3(0.8, 0.93, 1.0);
uniform float thick = 0.5;        // how far the eye looks in, metres
uniform float fracture = 1.0;     // how broken it is inside
uniform float grain = 3.2;        // size of the fractures: per metre
uniform float frosted = 0.0;      // 1 = white crust, not to be seen through
uniform float snow_top = 0.0;
uniform float rough = 0.09;
uniform vec3 core = vec3(0.0, 1.0, 0.0);   // where light through it is strongest
uniform float core_r = 0.3;
uniform vec2 melt_span = vec2(0.0, 2.0);     // foot and top: it melts from above, so nothing is left hanging
uniform float gather = 0.0;                // a lens gathers what light there is along its lower rim

instance uniform float lit = 0.0;                                  // light goes through it
instance uniform vec3 lit_col : source_color = vec3(1.0, 0.78, 0.5);
instance uniform float melt = 0.0;                                 // 1 = gone

varying vec3 op;
varying vec3 on;
varying vec3 eye;

float h31(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float vn(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h31(i), h31(i + vec3(1, 0, 0)), f.x), mix(h31(i + vec3(0, 1, 0)), h31(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h31(i + vec3(0, 0, 1)), h31(i + vec3(1, 0, 1)), f.x), mix(h31(i + vec3(0, 1, 1)), h31(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

// The next of a row of parallel cracks the bent ray meets: broken off here and there, streaked, and
// brightest where it ends. Also the fine line where it comes out at the surface.
float crack(vec3 q, vec3 r, vec3 pn, float gap, float seed, float px) {
	float a = dot(q, pn) / gap + seed * 0.37;
	float s = dot(r, pn) / gap;
	s = abs(s) < 0.02 ? 0.02 : s;
	float k = s > 0.0 ? ceil(a) : floor(a);
	float t = (k - a) / s;
	vec3 h = q + r * t;
	float m = vn(h * grain * 0.75 + vec3(k * 7.3, seed, k * 3.1));
	float on_it = smoothstep(0.52, 0.56, m);
	float end = 1.0 - smoothstep(0.0, 0.05 + px * 2.0, abs(m - 0.54));
	float streak = vn(h * grain * vec3(3.0, 9.0, 3.0) + seed);
	float seen = (on_it * (0.1 + 0.5 * streak) + end * 0.24) * (1.0 - smoothstep(0.35, 1.0, t / thick));
	float k2 = floor(a + 0.5);
	float m2 = vn(q * grain * 0.75 + vec3(k2 * 7.3, seed, k2 * 3.1));
	float w = 0.0025 + px * 0.8;
	float line = (1.0 - smoothstep(0.0, w, abs(a - k2) * gap)) * min(1.0, 0.004 / w) * smoothstep(0.5, 0.56, m2);
	return seen + line * 0.8;
}

void vertex() {
	op = VERTEX;
	on = NORMAL;
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

void fragment() {
	vec3 n = normalize(on) * (FRONT_FACING ? 1.0 : -1.0);
	float edge = COLOR.r;
	float n1 = vn(op * 2.3 + 3.0);
	float n2 = vn(op * 9.0 + 11.0);
	if (melt > 0.001) {
		float high = clamp((op.y - melt_span.x) / (melt_span.y - melt_span.x), 0.0, 1.0);
		float keep = 0.7 * (1.0 - high) + 0.24 * n1 + 0.06 * n2;
		if (keep < melt * 1.02) {
			discard;
		}
		edge = max(edge, 1.0 - smoothstep(0.0, 0.06, keep - melt * 1.02));
	}
	vec3 d = normalize(op - eye);
	float face = clamp(-dot(d, n), 0.0, 1.0);
	vec3 r = refract(d, n, 0.76);
	// Down into it: flat cracks that stand at their true depth, and a few bubbles.
	float px = length(fwidth(op));
	float sheets = crack(op, r, normalize(vec3(0.82, 0.22, 0.5)), 0.95 / grain, 1.0, px)
		+ crack(op, r, normalize(vec3(-0.5, 0.36, 0.78)), 1.25 / grain, 5.0, px)
		+ 0.8 * crack(op, r, normalize(vec3(0.2, 0.93, -0.3)), 1.5 / grain, 9.0, px);
	float glint = 0.0;
	for (int i = 0; i < 2; i++) {
		float t = 0.12 + 0.4 * float(i);
		float b = vn((op + r * thick * t) * 46.0 + float(i) * 9.0);
		glint += smoothstep(0.84, 0.93, b) * (1.0 - t) * (1.0 - smoothstep(0.006, 0.02, px));
	}
	sheets = min(sheets, 1.3) * fracture;
	float fres = pow(1.0 - face, 3.0);
	float inside = clamp(0.35 + 0.5 * r.y + 0.4 * (n1 - 0.5), 0.0, 1.0);   // looking up it is bright, down it is dark
	vec3 col = mix(deep, body, 0.12 + inside * 0.8);
	col = mix(col, pale, clamp(sheets * 0.42 + glint * 0.3 + fres * 0.34, 0.0, 0.85));
	col = mix(col, pale, edge * (0.5 + 0.35 * n2));
	vec3 off = (op - core) / 0.5;
	float low = smoothstep(0.45, 1.0, length(off)) * (0.5 - 0.5 * normalize(off + vec3(0.0, 0.001, 0.0)).y);
	col = mix(col, pale, gather * (0.55 * low * low + 0.1 * smoothstep(0.7, 1.0, length(off))));
	float crust = clamp(frosted * (0.72 + 0.5 * n1), 0.0, 1.0);
	col = mix(col, pale * (0.66 + 0.3 * n2), crust);
	float top = smoothstep(0.5, 0.86, n.y + (n1 - 0.5) * 0.6) * snow_top;
	col = mix(col, vec3(0.88, 0.94, 1.0) * (0.84 + 0.16 * n2), top);
	ALBEDO = col;
	ROUGHNESS = clamp(rough + 0.1 * n2 + 0.25 * edge + crust * 0.5 + top * 0.7, 0.04, 0.95);
	SPECULAR = mix(0.55, 0.3, max(crust, top));
	float through = lit * (1.0 - 0.7 * top);
	vec3 away = (op + r * thick * 0.4 - core) / core_r;
	float heart = exp(-dot(away, away));
	EMISSION = body * 0.05 * (1.0 - fres) * (1.0 - top)
		+ lit_col * through * (0.05 + 0.75 * heart + (0.25 + 0.5 * heart) * (sheets + glint) + 0.45 * edge + 0.2 * fres);
}
