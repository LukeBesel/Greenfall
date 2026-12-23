shader_type spatial;
// [rime-hall] What lies on the ice, drawn just above it: chalk outlines, trodden snow, melt holes, soft
// light, the shade under a block, the hall's footing trench. UV: metres from the middle, UV2: half size.
render_mode blend_mix, depth_draw_never, cull_back, diffuse_burley, specular_schlick_ggx, shadows_disabled;

uniform int mode = 0;  // 0 chalk, 1 trodden snow, 2 open hole, 3 soft light, 4 shade, 5 trench, 6 lamp light on the ice
uniform float taper = 0.0;  // the keystone's plan: narrower at -z
uniform vec3 tint : source_color = vec3(0.86, 0.94, 1.0);
uniform float strength = 1.0;
instance uniform float lamp_k = 1.0;

varying vec3 op;
varying vec3 eye;

float h21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}

// Boot prints and scuffs: two sizes of lumps, turned against each other.
float tread_at(vec2 p) {
	return vn(mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p * 4.3 + 31.0) * 0.55 + vn(mat2(vec2(0.5, -0.87), vec2(0.87, 0.5)) * p * 9.7 + 3.0) * 0.45;
}

float rect(vec2 p, vec2 half_size, float round_m) {
	half_size.x *= 1.0 - taper * (0.5 - 0.5 * clamp(p.y / half_size.y, -1.0, 1.0));
	vec2 d = abs(p) - half_size + round_m;
	return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0) - round_m;
}

void vertex() {
	op = VERTEX;
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

void fragment() {
	vec2 p = UV;
	float grit = vn(p * 21.0 + 5.0) * 0.6 + vn(mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p * 43.0) * 0.4;
	float mid = vn(p * 5.3 + 11.0);
	float big = vn(p * 1.4 + 2.0);
	float a = 0.0;
	vec3 col = tint;
	float rough = 0.9;
	EMISSION = vec3(0.0);
	if (mode == 0) {
		float d = rect(p, UV2, 0.06) + (mid - 0.5) * 0.025;
		float line = 1.0 - smoothstep(0.03, 0.06, abs(d));
		float dust = (1.0 - smoothstep(0.0, 0.2, abs(d))) * 0.22;
		float worn = smoothstep(0.12, 0.45, grit * 0.6 + mid * 0.5);
		float fill = (1.0 - smoothstep(-0.02, 0.0, d)) * (0.1 + 0.12 * smoothstep(0.5, 0.75, vn(vec2(p.x + p.y, (p.x - p.y) * 0.2) * 9.0)));
		a = max(line * worn * 0.95, max(dust, fill)) * strength;
		EMISSION = col * line * worn * 0.1;
	} else if (mode == 1) {
		float d = rect(p, UV2, 0.35) + (big - 0.5) * 0.4 + (mid - 0.5) * 0.24 + (grit - 0.5) * 0.08;
		a = smoothstep(0.05, -0.16, d) * (0.8 + 0.2 * mid);
		float tread = smoothstep(0.42, 0.6, tread_at(p));
		float dirt = smoothstep(0.62, 0.82, grit) * 0.6 + smoothstep(0.55, 0.8, mid) * 0.25;
		col = mix(vec3(0.62, 0.7, 0.8), vec3(0.86, 0.91, 0.97), tread * 0.7 + grit * 0.3);
		col = mix(col, vec3(0.2, 0.19, 0.19), dirt * 0.75);
		float e = 0.05;
		float slope_x = tread_at(p + vec2(e, 0.0)) - tread_at(p - vec2(e, 0.0));
		float slope_y = tread_at(p + vec2(0.0, e)) - tread_at(p - vec2(0.0, e));
		vec3 bn = normalize(vec3(-slope_x * 0.9 + (grit - 0.5) * 0.3, 1.0, -slope_y * 0.9 + (mid - 0.5) * 0.3));
		NORMAL = normalize((VIEW_MATRIX * vec4(MODEL_NORMAL_MATRIX * bn, 0.0)).xyz);
	} else if (mode == 2) {
		float wob = (big - 0.5) * 0.22 + (mid - 0.5) * 0.09;
		float d = rect(p, UV2, 0.42) + wob;
		vec3 v = normalize(eye - op);
		// The water lies a hand below the ice: its edge is looked up along the view.
		vec2 low = p - v.xz / max(v.y, 0.25) * 0.24;
		float dw = rect(low, UV2, 0.42) + (vn(low * 1.4 + 2.0) - 0.5) * 0.22 + (vn(low * 5.3 + 11.0) - 0.5) * 0.09;
		float wall = smoothstep(-0.02, 0.02, dw);
		float slush = smoothstep(0.42, 0.78, vn(low * 3.1 + TIME * vec2(0.05, 0.03)) * 0.7 + vn(low * 13.0) * 0.4 + dw * 0.35);
		vec3 water = mix(vec3(0.006, 0.02, 0.036), vec3(0.26, 0.38, 0.48), slush * 0.8);
		vec3 side = mix(vec3(0.05, 0.22, 0.4), vec3(0.5, 0.75, 0.88), clamp(dw * 5.0 + mid * 0.3, 0.0, 1.0));
		col = mix(water, side, wall);
		float lip = smoothstep(-0.07, 0.03, d);
		col = mix(col, vec3(0.85, 0.92, 0.98) * (0.8 + 0.25 * grit), lip);
		a = 1.0 - smoothstep(0.1, 0.3, d + (grit - 0.5) * 0.14);
		rough = mix(mix(0.06, 0.7, slush), 0.8, max(wall, lip));
	} else if (mode == 3) {
		float d = rect(p, UV2, 0.2);
		a = d < 0.0 ? 0.35 : exp(-d * 4.2) * smoothstep(0.75, 0.35, d) * 0.85;
		a *= strength * (0.85 + 0.15 * sin(TIME * 1.6));
		EMISSION = col * a * 0.9;
		a *= 0.6;
	} else if (mode == 4) {
		float d = rect(p, UV2, 0.05);
		a = 0.62 * strength * (d < 0.0 ? 1.0 : exp(-d * 6.0) * smoothstep(0.7, 0.3, d));
		col = vec3(0.004, 0.012, 0.035);
	} else if (mode == 5) {
		float d = abs(rect(p, UV2, 0.1)) + (mid - 0.5) * 0.1;
		float cutm = 1.0 - smoothstep(0.34, 0.4, d);
		float spoil = (1.0 - smoothstep(0.45, 0.85, d + (big - 0.5) * 0.35)) * (1.0 - cutm);
		vec3 v = normalize(eye - op);
		float dl = abs(rect(p - v.xz / max(v.y, 0.3) * 0.2, UV2, 0.1));
		vec3 pit = mix(vec3(0.02, 0.07, 0.14), vec3(0.36, 0.58, 0.74), smoothstep(0.3, 0.42, dl) * 0.8 + grit * 0.12);
		col = mix(vec3(0.8, 0.88, 0.96) * (0.75 + 0.3 * grit), pit, cutm);
		a = max(cutm, spoil * (0.45 + 0.6 * mid));
	} else {
		float d = rect(p, UV2, 1.0);
		a = 0.0;
		float l = d < 0.0 ? smoothstep(-0.7, -0.3, d) : exp(-d * 0.75) * smoothstep(3.6, 1.6, d);  // round the walls, not on the floor inside
		ALPHA = l * l * lamp_k * strength * 0.2 * (0.7 + 0.4 * big);
		EMISSION = tint * (OUTPUT_IS_SRGB ? 2.4 : 0.9);  // Forward+ keeps what Compatibility clips
	}
	ALBEDO = mode == 6 ? vec3(0.0) : col;
	if (mode != 6) {
		ALPHA = clamp(a, 0.0, 1.0);
	}
	ROUGHNESS = rough;
	SPECULAR = mode == 2 ? 0.5 : 0.2;
}
