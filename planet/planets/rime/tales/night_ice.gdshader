shader_type spatial;
// [planet-rime] Clear lake ice cut to shape (night_props.gd): lenses, prisms, blocks, shards, crusts.
// Opaque on purpose, so nothing sorts wrongly: the look into the depth is done here. The eye's ray is
// bent into the ice and meets fracture sheets, air bubbles and the dark inside. All in the mesh's own
// space, so nothing swims while the globe turns. Vertex COLOR.r = 1 on cut edges (they catch the light).
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 deep : source_color = vec3(0.03, 0.15, 0.3);
uniform vec3 body : source_color = vec3(0.2, 0.48, 0.66);
uniform vec3 pale : source_color = vec3(0.8, 0.93, 1.0);
uniform float thick = 0.5;        // how far the eye looks in, metres
uniform float fracture = 1.0;     // how broken it is inside
uniform float grain = 3.2;        // size of the fractures: per metre
uniform float frosted = 0.0;      // 1 = white crust, not to be seen through
uniform float snow_top = 0.0;
uniform float rough = 0.09;

instance uniform float lit = 0.0;                                  // light goes through it
instance uniform vec3 lit_col : source_color = vec3(1.0, 0.78, 0.5);
instance uniform float melt = 0.0;                                 // 1 = gone (eaten away from the edges in)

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

void vertex() {
	op = VERTEX;
	on = NORMAL;
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

void fragment() {
	vec3 n = normalize(on);
	float edge = COLOR.r;
	float n1 = vn(op * 2.3 + 3.0);
	float n2 = vn(op * 9.0 + 11.0);
	if (melt > 0.001) {
		float keep = 0.62 * n1 + 0.38 * n2 + 0.12 * (1.0 - edge);
		if (keep < melt * 1.15) {
			discard;
		}
		edge = max(edge, 1.0 - smoothstep(0.0, 0.06, keep - melt * 1.15));
	}
	vec3 d = normalize(op - eye);
	float face = clamp(-dot(d, n), 0.0, 1.0);
	vec3 r = refract(d, n, 0.76);
	// Down into it: three depths of cracked sheets and a few bubbles.
	float sheets = 0.0;
	float glint = 0.0;
	float px = length(fwidth(op)) * grain;
	for (int i = 0; i < 3; i++) {
		float t = (float(i) + 0.35) / 3.0;
		vec3 q = op + r * thick * t;
		vec3 g = q * grain * vec3(1.0, 0.55, 0.85) + float(i) * 5.3;
		float f = vn(g) - 0.5 + (vn(g * 3.1) - 0.5) * 0.14;
		float w = 0.012 + px * 0.6;
		float line = 1.0 - smoothstep(0.0, w, abs(f));
		float veil = smoothstep(0.0, 0.16, f) * (1.0 - smoothstep(0.16, 0.2, f));   // a crack seen flat on
		sheets += (line * min(1.0, 0.03 / w) + veil * 0.2) * (1.0 - t * 0.7);
		float b = vn(q * 34.0 + 2.0);
		glint += smoothstep(0.86, 0.95, b) * (1.0 - t) * (1.0 - smoothstep(0.02, 0.09, px));
	}
	sheets = min(sheets, 1.4) * fracture;
	float fres = pow(1.0 - face, 3.0);
	float inside = clamp(0.35 + 0.5 * r.y + 0.4 * (n1 - 0.5), 0.0, 1.0);   // looking up it is bright, down it is dark
	vec3 col = mix(deep, body, inside * 0.8);
	col = mix(col, pale, clamp(sheets * 0.42 + glint * 0.3 + fres * 0.34, 0.0, 0.85));
	col = mix(col, pale, edge * (0.5 + 0.35 * n2));
	float crust = clamp(frosted * (0.72 + 0.5 * n1), 0.0, 1.0);
	col = mix(col, pale * (0.66 + 0.3 * n2), crust);
	float top = smoothstep(0.5, 0.86, n.y + (n1 - 0.5) * 0.6) * snow_top;
	col = mix(col, vec3(0.88, 0.94, 1.0) * (0.84 + 0.16 * n2), top);
	ALBEDO = col;
	ROUGHNESS = clamp(rough + 0.1 * n2 + 0.25 * edge + crust * 0.5 + top * 0.7, 0.04, 0.95);
	SPECULAR = mix(0.55, 0.3, max(crust, top));
	float through = lit * (1.0 - 0.7 * top);
	EMISSION = body * 0.05 * (1.0 - fres) * (1.0 - top)
		+ lit_col * through * (0.12 + 0.55 * sheets + 0.55 * edge + 0.3 * fres + 0.25 * glint);
}
