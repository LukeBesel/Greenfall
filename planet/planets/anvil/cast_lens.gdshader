shader_type spatial;
// The lens of the home light (cast_ring_props.gd): a lighthouse optic, a belt of glass with stepped prisms
// over and under it. COLOR.a = 0 in the steps between the prisms. `lit` 0..1: the lamp comes up
// behind it: the belt goes first and is always the brightest; the colour is a warm white.
render_mode diffuse_burley, specular_schlick_ggx, blend_mix, depth_draw_always, cull_back;
#include "res://planet/planets/anvil/cast_lib.gdshaderinc"

uniform float lit = 0.0;
uniform float half_h = 0.62;         // the lens is this high above and below its middle
uniform vec3 lamp_col : source_color = vec3(1.0, 0.87, 0.66);

varying vec3 lp;

void vertex() {
	lp = VERTEX;
}

void fragment() {
	vec3 n = normalize(NORMAL);
	float facing = clamp(dot(n, normalize(VIEW)), 0.0, 1.0);
	float step_ = 1.0 - COLOR.a;
	float y = abs(lp.y) / half_h;
	float dust = fbm3(lp * 5.0);
	vec3 c = mix(vec3(0.24, 0.37, 0.36), vec3(0.05, 0.1, 0.11), clamp(step_ * 0.8 + (1.0 - facing) * 0.4, 0.0, 1.0));
	c = mix(c, vec3(0.66, 0.78, 0.76), COLOR.r * 0.5);
	c = mix(c, vec3(0.4, 0.33, 0.26), smoothstep(0.55, 0.85, dust) * 0.25 * (1.0 - lit));
	ALBEDO = c;
	ALPHA = clamp(0.74 + 0.2 * step_ + 0.25 * (1.0 - facing) + lit, 0.0, 1.0);
	ROUGHNESS = 0.12 + 0.2 * dust;
	SPECULAR = 0.8;
	float belt = 1.0 - smoothstep(0.12, 0.42, y);
	float k = smoothstep(0.0, 1.0, lit * 1.5 - (1.0 - belt) * 0.5);
	EMISSION = lamp_col * k * mix(0.75, 2.6, belt * pow(facing, 1.5)) * (1.0 - 0.62 * step_);
}
