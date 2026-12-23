shader_type spatial;
// [anvil-finish] The site's grass tufts and flower clumps coming up (finish_scene.gd). Same look as
// anvil_grass.gdshader (INSTANCE_CUSTOM rgb = blade colour, a = pick; vertex red = petal), plus
// growth: each clump rises from the ground once the green, spreading out from the channel
// (the line a..e, site metres), has reached it. `reach` = how far the green has spread (m).
render_mode cull_disabled, diffuse_burley;

uniform float wind = 1.0;
uniform float reach = 0.0;
uniform float soft = 7.0;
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

float seg(vec2 p, vec2 a, vec2 b) {
	vec2 ab = b - a;
	float t = clamp(dot(p - a, ab) / dot(ab, ab), 0.0, 1.0);
	return length(p - a - ab * t);
}

void vertex() {
	v_col = INSTANCE_CUSTOM.rgb;
	v_pick = INSTANCE_CUSTOM.a;
	v_petal = COLOR.r;
	v_h = clamp(VERTEX.y, 0.0, 1.0);
	// The clump's own place in the site, in site metres.
	vec3 at = (to_site * MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec2 q = at.xz;
	float d0 = min(min(seg(q, line_a, line_b), seg(q, line_b, line_c)), min(seg(q, line_c, line_d), seg(q, line_d, line_e)));
	float d = d0 + v_pick * 5.0;
	float grow = smoothstep(d, d + soft, reach) * step(channel_clear, d0);
	grow *= step(keep_clear_c.z, length(q - keep_clear_c.xy));
	grow *= step(keep_clear.z, length(q - keep_clear.xy)) * step(keep_clear_b.z, length(q - keep_clear_b.xy));
	VERTEX *= vec3(mix(0.35, 1.0, grow), grow, mix(0.35, 1.0, grow));
	float s = sin(clock * 1.4 + at.x * 0.31 + at.z * 0.23) + 0.4 * sin(clock * 3.1 + at.x * 1.7);
	VERTEX.x += s * 0.09 * v_h * v_h * wind * grow;
	VERTEX.z += s * 0.05 * v_h * v_h * wind * grow;
}

void fragment() {
	vec3 blade = v_col * mix(0.15, 0.76, v_h) * mix(0.74, 1.0, v_pick);
	vec3 petal = v_pick < 0.3 ? vec3(0.95, 0.9, 0.78) : (v_pick < 0.55 ? vec3(1.0, 0.78, 0.18) : (v_pick < 0.8 ? vec3(0.92, 0.3, 0.22) : vec3(0.62, 0.38, 0.85)));
	ALBEDO = mix(blade, petal, step(0.5, v_petal));
	ROUGHNESS = 0.8;
	SPECULAR = 0.3;
	BACKLIGHT = ALBEDO * 0.36 * v_h;
}
