shader_type spatial;
// The wall of the Borehole's shaft: packed snow, blue ice in layers, then frosted rock, then rock the heart
// once melted smooth. COLOR.r is the depth's own shade.
render_mode unshaded, fog_disabled, shadows_disabled;
#include "res://planet/planets/rime/jobs/shaft_light.gdshaderinc"
uniform sampler2D rock_tex : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D rock_nrm : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D snow_tex : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D snow_nrm : hint_normal, repeat_enable, filter_linear_mipmap;
uniform float line_y = -86.0;

varying vec3 p;
varying vec3 n;

void vertex() {
	p = (shaft_from_world * MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	n = normalize(mat3(shaft_from_world) * MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	float depth = -p.y;
	float ang = atan(p.x, -p.z);
	vec2 uv = vec2(ang * 4.3, p.y);
	float big = vn(uv * vec2(0.35, 0.5));
	float mid = vn(uv * vec2(1.7, 2.6) + 3.0);
	float edge = depth + (big - 0.5) * 7.0 + (mid - 0.5) * 2.0;
	float snow = 1.0 - smoothstep(6.0, 10.0, edge);
	float rock = smoothstep(47.0, 55.0, edge);
	float melted = smoothstep(80.0, 87.0, depth + (big - 0.5) * 3.0);
	float ice = (1.0 - snow) * (1.0 - rock);

	vec3 rc = texture(rock_tex, uv * 0.27).rgb;
	vec3 sc = texture(snow_tex, uv * vec2(0.23, 0.31)).rgb;
	vec3 rn = texture(rock_nrm, uv * 0.27).xyz * 2.0 - 1.0;
	vec3 sn = texture(snow_nrm, uv * vec2(0.23, 0.31)).xyz * 2.0 - 1.0;

	// Years of snow, pressed into layers.
	float wob = big * 1.6 + mid * 0.35;
	float layer = 0.5 + 0.5 * sin((p.y + wob) * 3.1) * sin((p.y + wob) * 1.13 + 1.0);
	float fw = max(fwidth(p.y), 0.004);
	float seam = 1.0 - smoothstep(0.02, 0.02 + fw * 1.5, abs(fract((p.y + wob) * 0.43) - 0.5) * 0.9);
	vec3 icec = mix(vec3(0.13, 0.34, 0.50), vec3(0.50, 0.72, 0.84), layer * 0.7 + mid * 0.25);
	icec = mix(icec, vec3(0.80, 0.90, 0.96), seam * 0.4 + smoothstep(0.62, 0.9, mid) * 0.35);
	// Long cracks.
	float shear = dot(uv, vec2(0.21, 0.13)) + mid * 0.09 + vn(uv * 5.0) * 0.012;
	float shear2 = dot(uv, vec2(-0.30, 0.10)) + big * 0.13 + vn(uv * 6.0 + 9.0) * 0.012;
	float cr = 1.0 - smoothstep(0.0, 0.007 + fwidth(shear), abs(fract(shear) - 0.5));
	float cr2 = 1.0 - smoothstep(0.0, 0.004 + fwidth(shear2), abs(fract(shear2) - 0.5));
	float where = smoothstep(0.35, 0.7, vn(uv * vec2(0.5, 0.7) + 21.0));
	icec = mix(icec, vec3(0.86, 0.95, 1.0), max(cr * where, cr2 * (1.0 - where)) * 0.5);
	icec *= 0.72 + 0.5 * sc.g;

	vec3 stone = rc * vec3(1.25, 1.30, 1.45) * (0.75 + 0.5 * layer);
	stone = mix(stone, vec3(dot(stone, vec3(0.33))) * vec3(0.95, 1.0, 1.1), 0.55);
	float frost = smoothstep(0.50, 0.72, mid * 0.6 + big * 0.5 + (vn(uv * 8.0) - 0.5) * 0.30 + (sc.g - 0.6) * 0.5 - (depth - 60.0) * 0.02) * (1.0 - melted);
	stone = mix(stone, vec3(0.66, 0.75, 0.82), frost * 0.7);
	vec3 glass = mix(vec3(0.20, 0.13, 0.10), vec3(0.42, 0.27, 0.18), layer * 0.6 + big * 0.4);
	stone = mix(stone, glass, melted);

	vec3 col = sc * vec3(0.86, 0.93, 1.0) * snow + icec * ice + stone * rock * (1.0 - snow);
	// The drill's own scoring runs round the wall.
	col *= 0.955 + 0.045 * sin(p.y * 17.0 + ang * 3.0 + mid * 7.0);

	// The painted line: a hand's breadth of orange, run a little before it dried.
	float dy = depth - line_y - (vn(vec2(ang * 9.0, 2.0)) - 0.5) * 0.05;
	float drip = max(vn(vec2(ang * 34.0, 7.0)) - 0.62, 0.0) * 1.3;
	float paint = smoothstep(-0.10, -0.085, dy) * (1.0 - smoothstep(0.09 + drip, 0.11 + drip, dy)) * smoothstep(0.2, 0.36, vn(uv * 6.0) + 0.12);
	col = mix(col, vec3(0.78, 0.23, 0.05), paint * 0.92);

	vec3 bump = mix(mix(sn, rn, rock), vec3(0.0, 0.0, 1.0), melted * 0.7 + paint * 0.3);
	vec3 t = vec3(cos(ang), 0.0, sin(ang));
	vec3 nn = normalize(n + (t * bump.x + vec3(0.0, 1.0, 0.0) * bump.y) * mix(0.75, 1.1, rock));
	float gloss = ice * (0.25 + 0.4 * layer) + melted * 0.55;
	ALBEDO = lamp_lit(col, p, nn, ice * 0.9 + snow * 0.35, gloss * (1.0 - frost));
}
