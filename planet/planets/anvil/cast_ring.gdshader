shader_type spatial;
// The metals the five planets sent (cast_ring_props.gd): the rings of the home light, and the scrap in
// the crates (cast_props.gd), so a ring looks like what it was made from. `kind`:
//   1 copper with green patina in the grooves   3 bronze, rubbed bright on its letters
//   4 cold pipe with a bloom of frost           5 plain blue-grey steel   6 tin
//   7 iron that was left out: brown rust, old black paint where it held on
// Glass has its own shader (cast_glass.gdshader). COLOR.a = 0 deep in a groove, 1 on the face.
// `heat` = fresh from the mould. `lit` = the home light is on: the metal takes up the lamp's light,
// most on its inner side; `white` turns the five colours into one.
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://planet/planets/anvil/cast_lib.gdshaderinc"

uniform int kind = 5;
uniform float ring_r = 0.0;          // 0 = scrap, no inner side
uniform float heat = 0.0;
uniform float lit = 0.0;
uniform float white = 0.0;
uniform vec3 light_col : source_color = vec3(1.0, 0.8, 0.6);

varying vec3 lp;
varying vec3 ln;

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
}

void fragment() {
	vec3 n = normalize(ln);
	vec3 q = lp + vec3(COLOR.b * 5.0);
	float big = fbm3(q * 1.6);
	float mid = fbm3(q * 6.0 + 4.0);
	float fine = n3(q * 48.0);
	float groove = 1.0 - COLOR.a;
	float worn = COLOR.r;
	vec3 c;
	float metal = 0.75;
	float rough = 0.42;
	float bump = fine * 0.0014 + mid * 0.004;
	if (kind == 1) {
		c = mix(vec3(0.2, 0.108, 0.078), vec3(0.42, 0.25, 0.185), clamp(mid * 0.7 + worn * 0.5, 0.0, 1.0));
		c = mix(c, vec3(0.13, 0.07, 0.05), smoothstep(0.45, 0.75, big) * 0.65);
		// Verdigris sits in the grooves, creeps over their edges and runs down from them.
		float run = vn(vec2(atan(lp.z, lp.x) * 23.0, lp.y * 1.2));
		float green = smoothstep(0.34, 0.7, groove * 1.0 + (mid - 0.38) * 1.3 + (run - 0.45) * 0.5 + max(-n.y, 0.0) * 0.2 - worn * 0.25);
		vec3 patina = mix(vec3(0.075, 0.26, 0.2), vec3(0.24, 0.5, 0.4), fine * 0.6 + mid * 0.4);
		c = mix(c, patina, green * 0.93);
		metal = mix(0.8, 0.02, green);
		rough = mix(0.36 + 0.2 * mid, 0.9, green);
		bump += green * fine * 0.004;
	} else if (kind == 3) {
		c = mix(vec3(0.16, 0.122, 0.078), vec3(0.29, 0.21, 0.125), mid);
		c = mix(c, vec3(0.1, 0.155, 0.12), smoothstep(0.4, 0.68, groove * 0.5 + big * 0.75) * 0.6);
		c = mix(c, vec3(0.5, 0.375, 0.235), clamp(worn * (0.3 + 0.8 * mid), 0.0, 1.0));
		metal = mix(0.35, 0.7, clamp(worn + 0.3 - groove * 0.4, 0.0, 1.0));   // tarnish in the waist is no mirror
		rough = mix(0.62, 0.34, worn) + 0.15 * (mid - 0.5);
	} else if (kind == 4) {
		c = mix(vec3(0.09, 0.115, 0.15), vec3(0.17, 0.21, 0.26), big) * (0.85 + 0.3 * mid);
		metal = 0.35;
		rough = 0.5;
		// Frost: thick on what faces up and round the couplings, thin ferns on the sides.
		float fern = 1.0 - abs(n3(q * 15.0) * 2.0 - 1.0);
		float ferns = pow(fern, 3.0) * 0.6 + pow(1.0 - abs(n3(q * 37.0 + 9.0) * 2.0 - 1.0), 3.0) * 0.4;
		float bloom = smoothstep(0.5, 0.95, n.y * 0.3 + big * 0.55 + mid * 0.3 + COLOR.r * 0.12 + ferns * 0.22);
		float frost = clamp(bloom + ferns * smoothstep(0.35, 0.65, big + n.y * 0.15) * 0.6, 0.0, 1.0);
		frost *= 1.0 - smoothstep(0.02, 0.3, heat);
		c = mix(c, vec3(0.5, 0.6, 0.68) * (0.8 + 0.3 * fine), frost);
		metal *= 1.0 - frost;
		rough = mix(rough, 0.82 - 0.3 * step(0.93, fine), frost);
		bump += frost * (ferns * 0.004 + 0.006);
	} else if (kind == 6) {
		c = vec3(0.4, 0.405, 0.4) * (0.75 + 0.35 * big + 0.15 * worn);
		metal = 0.4;
		rough = 0.48 + 0.2 * mid;
	} else if (kind == 7) {
		c = mix(vec3(0.1, 0.05, 0.032), vec3(0.27, 0.115, 0.05), smoothstep(0.25, 0.7, mid));
		c = mix(c, vec3(0.36, 0.19, 0.09), smoothstep(0.55, 0.8, mid * 0.6 + fine * 0.4) * 0.6);
		float paint = smoothstep(0.5, 0.62, big * 0.8 + mid * 0.2 - worn * 0.3);
		c = mix(c, vec3(0.085, 0.08, 0.078) * (0.8 + 0.4 * fine), paint * 0.85);
		c *= 1.0 - 0.3 * smoothstep(0.6, 0.85, vn(vec2((q.x + q.z) * 8.0, q.y * 0.8)));
		metal = 0.15;
		rough = mix(0.88, 0.6, paint);
		bump += (1.0 - paint) * mid * 0.006;
	} else {
		float roll = n3(vec3(q.x * 2.0, q.y * 60.0, q.z * 2.0));   // drawn through the rolls
		c = mix(vec3(0.2, 0.235, 0.28), vec3(0.32, 0.365, 0.42), big * 0.7 + roll * 0.4) * (0.9 + 0.25 * worn);
		c = mix(c, vec3(0.11, 0.13, 0.165), smoothstep(0.5, 0.7, mid) * 0.5);   // mill scale
		c = mix(c, vec3(0.23, 0.11, 0.055), smoothstep(0.55, 0.85, groove * 0.6 + big * 0.55) * 0.55);
		metal = 0.4;
		rough = 0.46 + 0.22 * mid - 0.08 * worn;
	}
	c *= mix(0.68, 1.0, COLOR.g) * (1.0 - 0.35 * groove);
	ALBEDO = c;
	METALLIC = metal * (1.0 - 0.5 * smoothstep(0.1, 0.5, heat));
	ROUGHNESS = clamp(rough, 0.3, 1.0);
	SPECULAR = 0.5;
	NORMAL = bumped(VERTEX, NORMAL, bump);
	vec3 e = hot_ramp(heat * (0.62 + 0.3 * mid) + heat * groove * 0.12) * 1.3;
	if (lit > 0.0 && ring_r > 0.0) {
		float inner = clamp(-dot(n.xz, normalize(lp.xz)), 0.0, 1.0);
		vec3 lc = mix(light_col, vec3(1.0, 0.93, 0.8), white);
		e += lc * lit * (0.1 + (0.62 + 0.45 * white) * inner * (0.7 + 0.5 * mid) + 0.35 * max(n.y, 0.0) + 0.7 * groove) * (0.75 + 0.45 * white);
	}
	EMISSION = e;
}
