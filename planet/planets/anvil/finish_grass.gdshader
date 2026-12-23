shader_type spatial;
// [anvil-finish] Everything that comes up at The Pour (finish_scene.gd): the site's grass tufts
// and flower clumps (as anvil_grass.gdshader draws them: INSTANCE_CUSTOM rgb = colour, a = pick;
// vertex red = petal), and the film's own first growth: lichen crusts (kind 2), red-leaf and
// green seedling rosettes (kind 1). Each clump rises from the ground once the green, spreading
// out from the channel (the line a..e, site metres), has reached it. `reach` = how far the green
// has spread (m); `early` lets a layer come up ahead of the grass (lichen first, as on the globe).
render_mode cull_disabled, diffuse_burley;

uniform float wind = 1.0;
uniform float reach = 0.0;
uniform float soft = 7.0;
uniform float early = 0.0;
uniform int kind = 0;                            // 0 grass and flowers, 1 leaf rosettes, 2 lichen
uniform vec2 line_a = vec2(-6.0, -8.5);
uniform vec2 line_b = vec2(5.7, 0.0);
uniform vec2 line_c = vec2(12.0, 8.5);
uniform vec2 line_d = vec2(13.5, 17.0);
uniform vec2 line_e = vec2(15.0, 25.5);
uniform float channel_clear = 2.4;               // nothing grows this close to the channel's middle
uniform vec3 keep_clear = vec3(0.0, 0.0, 0.0);   // x, z, radius: nothing grows here (the mould)
uniform vec3 keep_clear_b = vec3(0.0, 0.0, 0.0);
uniform vec3 keep_clear_c = vec3(0.0, 0.0, 0.0);
uniform float clock = 0.0;
uniform mat4 to_site = mat4(1.0);              // world to site metres

varying vec3 v_col;
varying float v_h;
varying float v_petal;
varying float v_pick;
varying vec2 v_at;
varying vec2 v_l;

float seg(vec2 p, vec2 a, vec2 b) {
	vec2 ab = b - a;
	float t = clamp(dot(p - a, ab) / dot(ab, ab), 0.0, 1.0);
	return length(p - a - ab * t);
}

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

void vertex() {
	v_col = INSTANCE_CUSTOM.rgb;
	v_pick = INSTANCE_CUSTOM.a;
	v_petal = COLOR.r;
	v_h = clamp(VERTEX.y, 0.0, 1.0);
	v_l = VERTEX.xz;
	// The clump's own place in the site, in site metres.
	vec3 at = (to_site * MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec2 q = at.xz;
	v_at = q;
	float d0 = min(min(seg(q, line_a, line_b), seg(q, line_b, line_c)), min(seg(q, line_c, line_d), seg(q, line_d, line_e)));
	float d = max(d0 + v_pick * 5.0 - early, 0.0);
	float grow = smoothstep(d, d + soft, reach) * step(channel_clear, d0);
	grow *= step(keep_clear_c.z, length(q - keep_clear_c.xy));
	grow *= step(keep_clear.z, length(q - keep_clear.xy)) * step(keep_clear_b.z, length(q - keep_clear_b.xy));
	if (kind == 0) {
		// No two tufts the same: some stand short and wide, some lean, the fringe droops.
		float var = h21(q * 0.37);
		VERTEX.y *= mix(0.55, 1.12, var);
		VERTEX.xz *= mix(1.25, 0.9, var);
		vec2 lean = (vec2(h21(q * 0.71), h21(q * 0.53 + 9.0)) - 0.5) * 0.5;
		VERTEX.xz += lean * v_h * v_h;
	}
	VERTEX *= vec3(mix(0.35, 1.0, grow), grow, mix(0.35, 1.0, grow));
	float sway = kind == 2 ? 0.0 : (kind == 1 ? 0.4 : 1.0);
	float s = sin(clock * 1.4 + at.x * 0.31 + at.z * 0.23) + 0.4 * sin(clock * 3.1 + at.x * 1.7);
	VERTEX.x += s * 0.09 * v_h * v_h * wind * grow * sway;
	VERTEX.z += s * 0.05 * v_h * v_h * wind * grow * sway;
}

void fragment() {
	vec3 c;
	if (kind == 2) {
		// Lichen: a pale crust, speckled, a lighter growing edge.
		float sp = vn(v_at * 9.0 + v_l * 14.0);
		float rim = smoothstep(0.25, 0.5, length(v_l));
		c = v_col * (0.72 + 0.4 * sp) * mix(1.0, 1.22, rim);
	} else if (kind == 1) {
		// Seedling leaves: lit along the blade, a pale midrib side, young growth at the tip.
		c = v_col * mix(0.5, 1.05, v_h) * mix(0.85, 1.1, v_pick);
		c = mix(c, c * vec3(1.15, 1.12, 0.8), smoothstep(0.6, 1.0, v_h) * 0.5);
	} else {
		// Grass: patches of drier and of fresher green across the site, pale tips.
		float patch_n = vn(v_at * 0.11) * 0.65 + vn(v_at * 0.43 + 5.0) * 0.35;
		vec3 base = mix(v_col * vec3(1.18, 1.02, 0.62), v_col * vec3(0.82, 1.08, 0.86), smoothstep(0.3, 0.7, patch_n));
		c = base * mix(0.3, 0.92, v_h) * mix(0.8, 1.08, v_pick);
		c = mix(c, c * vec3(1.3, 1.22, 0.75), smoothstep(0.7, 1.0, v_h) * 0.55);
	}
	vec3 petal = v_pick < 0.3 ? vec3(0.95, 0.9, 0.78) : (v_pick < 0.55 ? vec3(1.0, 0.78, 0.18) : (v_pick < 0.8 ? vec3(0.92, 0.3, 0.22) : vec3(0.62, 0.38, 0.85)));
	ALBEDO = mix(c, petal, step(0.5, v_petal));
	ROUGHNESS = kind == 2 ? 0.95 : 0.8;
	SPECULAR = kind == 2 ? 0.1 : 0.3;
	BACKLIGHT = ALBEDO * (kind == 2 ? 0.0 : 0.42) * v_h;
}
