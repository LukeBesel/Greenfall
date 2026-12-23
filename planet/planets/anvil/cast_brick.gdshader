shader_type spatial;
// Brickwork of the cupola and its chimney (cast_props.gd), laid by UV in metres so the courses
// run level round a curve. `soot` blackens it towards the top of the piece (`soot_from`..`soot_to`, the
// model's own y); `hot` = the lining, which glows with the bath.
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://planet/planets/anvil/cast_lib.gdshaderinc"

uniform sampler2D brick_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D brick_arm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tone : source_color = vec3(0.86, 0.78, 0.74);
uniform float soot = 0.6;
uniform float soot_from = 2.0;
uniform float soot_to = 6.0;
uniform float hot = 0.0;
uniform float heat = 0.0;

varying vec3 lp;
varying vec3 ln;

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
}

void fragment() {
	vec2 uv = UV / 1.6;
	if (abs(ln.y) > 0.7) {
		uv = lp.xz / 1.6;
	}
	vec3 c = texture(brick_alb, uv).rgb;
	vec3 arm = texture(brick_arm, uv).rgb;
	float big = fbm3(lp * 0.9);
	float fine = n3(lp * 13.0);
	c *= tone * (0.78 + 0.4 * big);
	// Lime bloom in patches, rain and soot from above, dirt from the ground.
	c = mix(c, vec3(0.62, 0.57, 0.52), smoothstep(0.62, 0.8, fbm3(lp * 1.7 + 9.0)) * 0.22);
	float black = smoothstep(soot_from, soot_to, lp.y + (big - 0.5) * 2.0) * soot;
	black = max(black, smoothstep(0.55, 0.85, vn(vec2(UV.x * 3.0, UV.y * 0.35))) * soot * 0.5);
	black = max(black, (1.0 - smoothstep(0.0, 0.7, lp.y + (big - 0.5) * 0.5)) * 0.45);
	c = mix(c, vec3(0.05, 0.045, 0.042) * (0.7 + 0.6 * fine), black);
	// The lining: scorched, glazed with slag, then red hot.
	c = mix(c, c * vec3(0.5, 0.42, 0.38), hot);
	float t = heat * (0.42 + 0.26 * big + 0.12 * fine) * hot;
	ALBEDO = c * mix(0.75, 1.0, COLOR.g);
	ROUGHNESS = mix(clamp(arm.g + 0.05, 0.5, 1.0), 0.6, hot);
	SPECULAR = 0.3;
	AO = arm.r;
	NORMAL = bumped(VERTEX, NORMAL, dot(texture(brick_arm, uv).rgb, vec3(0.7, 0.0, 0.0)) * 0.012 + fine * 0.002);
	EMISSION = hot_ramp(t) * 1.3;
}
