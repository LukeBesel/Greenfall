shader_type spatial;
// [tw-lost] Everything made by hand on the sunken Marigold (lost_wreck.gd), in the ship's own space:
// painted boards, deck planks, hull strakes, brass, iron and rope, a hundred years of quiet on them.
render_mode cull_back, diffuse_burley;

// 0 painted wood, 1 deck, 2 hull, 3 brass, 4 iron, 5 bare wood, 6 a line of rope between two points
uniform int kind = 0;
uniform float age : hint_range(0.0, 1.0) = 0.6;
uniform vec3 tint : source_color = vec3(0.5);
uniform bool use_tint = false;
uniform vec3 line_a = vec3(0.0);
uniform vec3 line_b = vec3(0.0, 1.0, 0.0);
uniform vec3 line_sag = vec3(0.0);
uniform float line_r = 0.03;

#include "res://planet/planets/tidewell/lost_dive_water.gdshaderinc"
#include "res://planet/planets/tidewell/lost_dive_lit.gdshaderinc"

varying vec3 opos;
varying vec3 onrm;
varying vec3 paint;

void vertex() {
	if (kind == 6) {
		// A unit tube: xz is the ring, y runs along the line.
		float t = VERTEX.y;
		vec3 along = normalize(line_b - line_a);
		vec3 side = normalize(cross(along, vec3(0.31, 0.12, 0.94)));
		vec3 out_ = side * VERTEX.x + cross(along, side) * VERTEX.z;
		VERTEX = mix(line_a, line_b, t) + line_sag * sin(t * PI) + line_sag.zyx * 0.35 * sin(t * PI * 2.0) + out_ * line_r;
		NORMAL = out_;
	}
	opos = VERTEX;
	onrm = NORMAL;
	paint = CUSTOM0.rgb;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float seam(float x, float w, float px) {
	float d = abs(fract(x) - 0.5) * 2.0;  // 1 on the seam
	return smoothstep(1.0 - w - px, 1.0 - w * 0.4, d) * clamp(1.0 - px * 1.6, 0.0, 1.0);
}

void fragment() {
	vec3 n = normalize(onrm);
	vec3 an = abs(n);
	// The two axes that lie in the surface, so every board gets its own grain.
	vec2 q = an.y > 0.6 ? opos.xz : (an.x > an.z ? opos.zy : opos.xy);
	float patchy = fbm(q * 1.3 + COLOR.b * 17.0);
	float fine = fbm(q * 7.0 + COLOR.b * 5.0);
	vec3 col = use_tint ? tint : paint;
	vec3 wood = mix(vec3(0.27, 0.215, 0.16), vec3(0.42, 0.37, 0.295), fbm(vec2(q.x * 9.0, q.y * 1.4)));
	float shade = 1.0;
	float up = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz).y;
	gloss = 0.05;
	wrap = 0.0;
	if (kind == 0) {
		// Boards show through where the paint let go, first along the edges.
		float bare = smoothstep(1.02 - age * 0.62, 1.1 - age * 0.62, patchy * 0.72 + fine * 0.34 + COLOR.r * 0.22 * age);
		if (an.y < 0.6) {
			float lines = seam(q.x / 0.17, 0.07, fwidth(q.x) / 0.17);
			shade *= 1.0 - lines * 0.3;
		}
		float runs = smoothstep(0.5, 0.85, vnoise(vec2(q.x * 6.0, q.y * 0.7) + COLOR.b * 9.0)) * (1.0 - an.y);
		col = mix(col, col * vec3(0.72, 0.64, 0.46), runs * age * 0.6);
		col = mix(col * mix(0.86, 1.05, fine), wood, bare);
	} else if (kind == 1) {
		float px = fwidth(opos.x) / 0.15;
		float row = floor(opos.x / 0.15 + 0.5);
		float butt = seam(opos.z / 3.4 + h21(vec2(row, 3.0)), 0.012, fwidth(opos.z) / 3.4);
		float tone = h21(vec2(row, floor(opos.z / 3.4 + h21(vec2(row, 3.0)) + 0.5)));
		wood = mix(vec3(0.33, 0.275, 0.205), vec3(0.56, 0.5, 0.4), tone * 0.6 + fbm(vec2(opos.x * 16.0, opos.z * 1.6)) * 0.45);
		shade *= 1.0 - max(seam(opos.x / 0.15, 0.13, px), butt) * 0.66;
		col = wood * 0.95;
	} else if (kind == 2) {
		// UV: metres along the ship, girth from the rail down. White over dark green.
		float strake = UV.y / 0.235;
		float line = smoothstep(-0.02, 0.02, UV.y - 1.36);
		col = mix(vec3(0.9, 0.9, 0.84), vec3(0.035, 0.17, 0.115), line);
		shade *= 1.0 - seam(strake, 0.1, fwidth(strake)) * 0.45;
		float butt = seam(UV.x / 4.2 + h21(vec2(floor(strake + 0.5), 1.0)), 0.006, fwidth(UV.x) / 4.2);
		shade *= 1.0 - butt * 0.5;
		float plank = h21(vec2(floor(strake + 0.5), floor(UV.x / 4.2 + h21(vec2(floor(strake + 0.5), 1.0)) + 0.5)));
		float worn = fbm(vec2(UV.x * 0.9, UV.y * 5.0) + plank * 9.0);
		float bare = smoothstep(0.62, 0.7, worn * 0.8 + fine * 0.3 + (plank - 0.5) * 0.12);
		col = mix(col * mix(0.82, 1.05, plank), wood * 0.85, bare);
		float runs = smoothstep(0.55, 0.9, vnoise(vec2(UV.x * 4.0, UV.y * 0.5)));
		col = mix(col, col * vec3(0.62, 0.52, 0.36), runs * 0.5 * (1.0 - line));
		// Growth climbs from the sand; small pale shells in it.
		float low = smoothstep(1.7, 2.6, UV.y + (patchy - 0.5) * 1.2);
		col = mix(col, mix(vec3(0.1, 0.14, 0.07), vec3(0.27, 0.25, 0.14), fine), low * 0.75);
		vec2 cell = floor(q * 9.0);
		vec2 in_cell = fract(q * 9.0) - 0.5 - (vec2(h21(cell), h21(cell + 7.0)) - 0.5) * 0.5;
		float shell = (1.0 - smoothstep(0.1, 0.2, length(in_cell))) * step(0.68, h21(cell + 3.0)) * low;
		col = mix(col, vec3(0.74, 0.72, 0.64), shell);
	} else if (kind == 3) {
		float green = smoothstep(0.52, 0.72, patchy * 0.75 + fine * 0.3 + age * 0.12);
		col = mix(mix(vec3(0.78, 0.5, 0.16), vec3(0.5, 0.3, 0.1), fine), vec3(0.2, 0.42, 0.34), green * age);
		gloss = 1.5 * (1.0 - green * 0.8);
		// Metal shows the bright water above it.
		vec3 back = reflect(-VIEW, NORMAL);
		float sky = smoothstep(-0.1, 0.9, (INV_VIEW_MATRIX * vec4(back, 0.0)).y);
		col = mix(col * 0.55, col * 1.5 + vec3(0.05, 0.09, 0.08), sky);
	} else if (kind == 4) {
		col = mix(vec3(0.12, 0.13, 0.13), vec3(0.36, 0.19, 0.1), smoothstep(0.35, 0.75, patchy) * age);
		col *= mix(0.8, 1.15, fine);
		gloss = 0.35;
	} else if (kind == 5) {
		col = wood * (use_tint ? tint * 2.0 : vec3(1.0));
	} else {
		float lay = fract(atan(onrm.z, onrm.x) / 6.2831853 * 3.0 + distance(opos, line_a) * 5.0);
		col = tint * mix(0.62, 1.1, smoothstep(0.0, 0.35, lay) * smoothstep(1.0, 0.65, lay));
	}
	if (kind < 3 || kind == 5) {
		// Silt settles on what faces up, a thin green film grows where it is thinnest.
		float film = smoothstep(0.42, 0.75, fbm(q * 0.8 + 4.0)) * smoothstep(-0.2, 0.7, up);
		col = mix(col, vec3(0.2, 0.26, 0.12), film * 0.4 * age);
		float lie = kind == 1 ? smoothstep(-0.6, 2.9, opos.x) * 0.36 : 0.0;  // drifted to the low side
		float silt = smoothstep(0.62, 0.8, fbm(q * 0.55 + 11.0) + lie + fine * 0.14) * smoothstep(0.55, 0.9, up);
		col = mix(col, vec3(0.67, 0.61, 0.46) * mix(0.9, 1.06, fine), silt * (kind == 1 ? 0.9 : 0.45 * age));
		shade = mix(shade, 1.0, silt * 0.8);
	}
	col *= shade * mix(0.4, 1.0, COLOR.g);
	float dist = length(VERTEX);
	web = light_web(wpos) * smoothstep(-0.3, 0.5, up);
	ALBEDO = under_hook(through_water(col, dist));
	ROUGHNESS = 0.9;
	FOG = water_fog(dist, -(INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
}
