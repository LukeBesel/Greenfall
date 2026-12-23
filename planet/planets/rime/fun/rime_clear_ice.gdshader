shader_type spatial;
// [rime-fun] A block of clear ice with something in it (sky_ice.gd): clear where you look straight in,
// frosted along its edges and at a glancing angle, snow on top, a few old fractures inside. `crack`
// 0..1 runs new white cracks through it. UV.x: 0 at a facet's edge, 1 at its middle.
render_mode diffuse_burley, specular_schlick_ggx, cull_back, depth_draw_opaque;

uniform vec3 tint : source_color = vec3(0.24, 0.56, 0.78);
uniform vec3 frost : source_color = vec3(0.92, 0.96, 1.0);
uniform float crack = 0.0;
uniform float clear = 0.17;      // how much of the ice itself shows, looking straight in
uniform float fade = 1.0;       // a shard on its way into the snow
uniform vec3 top_dir = vec3(0.0, 1.0, 0.0);  // up, in the block's own frame

varying vec3 lp;
varying vec3 ln;

float h31(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float vn3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h31(i), h31(i + vec3(1, 0, 0)), f.x), mix(h31(i + vec3(0, 1, 0)), h31(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h31(i + vec3(0, 0, 1)), h31(i + vec3(1, 0, 1)), f.x), mix(h31(i + vec3(0, 1, 1)), h31(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

// A thin line where a bent plane through the ice meets its surface.
float seam(vec3 p, vec3 dir, float off, float wide) {
	float s = dot(p, dir) + off + (vn3(p * 2.1 + off * 9.0) - 0.5) * 0.9 + (vn3(p * 7.0) - 0.5) * 0.12;
	float w = max(wide, fwidth(s) * 1.1);
	return (1.0 - smoothstep(0.0, w, abs(s))) * min(1.0, wide * 1.6 / w);
}

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
}

void fragment() {
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.4);
	float cloud = vn3(lp * 1.7 + 3.0);
	float grain = vn3(lp * 9.0);
	float edge = 1.0 - smoothstep(0.0, 0.16 + 0.1 * cloud, UV.x);
	float a = clear + 0.5 * fres + 0.5 * edge * (0.5 + 0.5 * grain) + 0.36 * smoothstep(0.6, 0.9, cloud);
	vec3 col = mix(tint, frost, clamp(edge * 0.6 + fres * 0.7 + smoothstep(0.5, 0.9, cloud) * 0.6, 0.0, 1.0));
	// Old fractures: faint, always there.
	float old = max(seam(lp, vec3(0.62, 0.33, 0.7), 0.35, 0.012), seam(lp, vec3(-0.5, 0.75, 0.42), -0.6, 0.01));
	a += old * 0.3;
	col = mix(col, frost, old * 0.7);
	// New ones, one blow after another.
	float c1 = seam(lp, vec3(0.9, 0.2, -0.35), 0.1, 0.03) * smoothstep(0.0, 0.3, crack);
	float c2 = max(seam(lp, vec3(-0.25, 0.94, 0.2), -0.95, 0.03), seam(lp, vec3(0.5, -0.4, 0.76), 0.5, 0.026)) * smoothstep(0.34, 0.62, crack);
	float cr = max(c1, c2);
	a += cr * 0.85;
	col = mix(col, vec3(1.0), cr);
	// Snow lies on top.
	float snow = smoothstep(0.6, 0.86, dot(normalize(ln), top_dir) + (cloud - 0.5) * 0.35 + (grain - 0.5) * 0.14);
	a = mix(a, 1.0, snow * 0.93);
	col = mix(col, frost, snow);
	vec3 bump = vec3(vn3(lp * 3.1) - 0.5, vn3(lp * 3.1 + 5.0) - 0.5, vn3(lp * 3.1 + 11.0) - 0.5);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(bump, 0.0)).xyz * 0.22);
	ALBEDO = col;
	ROUGHNESS = mix(0.07, 0.75, clamp(snow + edge * 0.4 + cr * 0.5, 0.0, 1.0));
	SPECULAR = 0.55;
	ALPHA = clamp(a, 0.0, 1.0) * fade;
}
