shader_type spatial;
// Slabs of lake ice shoved up on end (lake_props.gd ridge(), dress()): in the mesh's own metres, so they
// stay the same wherever the round world turns them. COLOR: r = broken edge, g = the slab's own number,
// b = snow lies on it.
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://planet/planets/rime/tales/lake_noise.gdshaderinc"

uniform vec3 deep : source_color = vec3(0.07, 0.23, 0.36);
uniform vec3 clear : source_color = vec3(0.33, 0.57, 0.7);
uniform vec3 frost : source_color = vec3(0.82, 0.89, 0.95);

varying vec3 lpos;
varying vec3 lnrm;

void vertex() {
	lpos = VERTEX;
	lnrm = NORMAL;
}

void fragment() {
	vec3 n = normalize(lnrm);
	vec3 w = abs(n);
	vec2 p = (w.y > w.x && w.y > w.z ? lpos.xz : (w.x > w.z ? lpos.zy : lpos.xy)) + COLOR.g * 17.0;
	float px = length(fwidth(p));
	float big = fbm(p * 1.6);
	float grit = vnoise(p * 19.0);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	float vein = abs(vnoise(p * 1.7 + 4.0) - 0.5);
	float crack = (1.0 - smoothstep(0.0, 0.012 + px, vein)) * min(1.0, 0.03 / max(px, 0.001));
	float layer = smoothstep(0.35, 0.65, vnoise(vec2(p.x * 0.8, p.y * 13.0)));  // lake ice grows in layers
	vec3 col = mix(deep, clear, clamp(0.12 + big * 0.75 + COLOR.g * 0.2 - 0.1, 0.0, 1.0));
	col *= 0.86 + 0.2 * layer * COLOR.r + 0.12 * grit;
	col = mix(col, frost, crack * 0.4);
	float worn = smoothstep(0.35, 1.0, COLOR.r + (grit - 0.5) * 0.5 + (big - 0.5) * 0.7);
	col = mix(col, frost * 0.85, worn * (0.25 + 0.4 * vnoise(p * 7.0)));
	col = mix(col, frost * 0.8, fres * 0.3);
	float top = smoothstep(0.5, 0.85, n.y + (big - 0.5) * 0.7 + (COLOR.b - 0.5) * 0.4);
	col = mix(col, vec3(0.86, 0.91, 0.97) * (0.92 + 0.12 * grit), top);
	float foot = 1.0 - smoothstep(0.0, 0.16, lpos.y + (big - 0.5) * 0.12);
	col = mix(col, frost * 0.85, foot * 0.5);
	ALBEDO = col;
	ROUGHNESS = mix(0.13 + 0.2 * grit + worn * 0.4, 0.88, max(top, foot * 0.6));
	SPECULAR = 0.5;
	// Light gathered by the slab leaves again at its broken edges.
	EMISSION = clear * (0.035 + 0.07 * COLOR.r) * (1.0 - top);
}
