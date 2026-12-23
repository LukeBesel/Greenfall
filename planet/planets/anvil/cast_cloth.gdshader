shader_type spatial;
// The tarpaulins over the crane's cab, the cupola and the moulds (cast_props.gd): waxed canvas, faded on
// top, dirty along the hem. `slip` 0 = as it hangs, 1 = pulled off into a heap towards +Z.
// UV2 = where a point lies in the heap (x, z); UV.y = 0 at the crown, 1 at the hem.
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
#include "res://planet/planets/anvil/cast_lib.gdshaderinc"

uniform vec3 dye : source_color = vec3(0.24, 0.29, 0.2);
uniform vec3 faded : source_color = vec3(0.47, 0.47, 0.37);
uniform float slip = 0.0;
uniform float hem_y = 0.4;

varying vec3 lp;

void vertex() {
	lp = VERTEX;
	// The hem goes first and drags the crown after it.
	float k = smoothstep(0.0, 1.0, clamp(slip * 1.6 - (1.0 - UV.y) * 0.6, 0.0, 1.0));
	float fold = fbm(UV2 * 2.3 + 5.0);
	vec3 heap = vec3(UV2.x, 0.05 + 0.5 * fold * fold * (1.3 - UV.y), UV2.y);
	vec3 p = mix(VERTEX, heap, k);
	p.y += sin(k * 3.14159) * 0.35 * (1.0 - UV.y);
	VERTEX = p;
	NORMAL = normalize(mix(NORMAL, vec3(fold - 0.5, 0.9, fbm(UV2 * 2.3 + 25.0) - 0.5), k));
}

void fragment() {
	vec3 n = normalize(NORMAL);   // the engine turns it for the inner side already
	float big = fbm3(lp * 0.8);
	float fine = n3(lp * 24.0);
	float weave = 0.95 + 0.05 * sin(UV.x * 900.0) * sin(UV.y * 900.0) * (1.0 - smoothstep(0.0, 0.002, fwidth(UV.y)));
	// Soft rumples between the big folds, drawn long by the weight of the cloth.
	float rumple = fbm3(lp * vec3(2.6, 0.9, 2.6) + 7.0);
	vec3 c = mix(dye, faded, smoothstep(0.75, 0.1, UV.y + (big - 0.5) * 0.7));
	c *= (0.8 + 0.4 * big) * weave * (0.82 + 0.36 * rumple);
	// Sewn seams between the widths of canvas, a darker patch here and there.
	float s = abs(fract(UV.x * 7.0) - 0.5);
	float seam = 1.0 - smoothstep(0.0, 0.02, s);
	c *= 1.0 - 0.3 * seam;
	vec2 at = vec2(UV.x * 14.0, UV.y * 9.0);
	vec2 cell = floor(at);
	vec2 off = abs(fract(at) - 0.5) + (vec2(n3(lp * 5.0), n3(lp * 5.0 + 9.0)) - 0.5) * 0.05;
	float patch_on = step(0.93, h21(cell + 3.0)) * step(2.5, cell.y);
	float inside = 1.0 - smoothstep(0.3, 0.32, max(off.x, off.y));
	c *= 1.0 - patch_on * inside * (0.16 + 0.2 * smoothstep(0.26, 0.3, max(off.x, off.y)));
	// Red dust and mud from below, bird lime and rust runs from above.
	c = mix(c, vec3(0.32, 0.19, 0.12) * (0.7 + 0.6 * fine), smoothstep(hem_y + 0.9, hem_y - 0.1, lp.y + (big - 0.5) * 0.8) * 0.62);
	c = mix(c, vec3(0.3, 0.16, 0.09), smoothstep(0.66, 0.86, vn(vec2(UV.x * 46.0, lp.y * 0.9))) * 0.32);
	ALBEDO = c;
	ROUGHNESS = 0.86 + 0.12 * fine;
	SPECULAR = 0.2;
	NORMAL = bumped(VERTEX, n, rumple * 0.09 + fine * 0.0012 + seam * 0.006);
}
