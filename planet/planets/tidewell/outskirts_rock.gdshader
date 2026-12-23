shader_type spatial;
// [tw-sea] The bare rock of Tidewell's sea stacks, skerries and beach boulders (outskirts_rocks.gd).
// Object space, y = 0 is the waterline (or the sand). A scanned rock wall laid from three sides,
// with sloping beds of paler and darker stone, dark cracks between them, a wet weed-dark foot,
// thin rain streaks, bird lime on the ledges and, once the sea is clean, turf on the flat tops.
// COLOR.r = how far a corner sticks out (worn pale), COLOR.g = shade in the hollows, COLOR.b = seed.
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D rock_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_arm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 stone_a : source_color = vec3(0.50, 0.46, 0.40);
uniform vec3 stone_b : source_color = vec3(0.34, 0.33, 0.32);
uniform float tex_scale = 0.22;
uniform float bed_m = 1.7;       // metres between beds
uniform float wet_m = 1.3;       // height of the dark foot, 0 = a dry boulder
uniform float lime = 0.5;        // bird lime on ledges
uniform float turf = 0.0;        // grass on flat tops
uniform float turf_from = 6.0;   // metres up where turf begins

varying vec3 opos;
varying vec3 onrm;
varying vec4 vcol;
varying mat3 to_world;  // MODEL_MATRIX in fragment() leaves out a MultiMesh instance's own turn

float h31(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float n3(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h31(i), h31(i + vec3(1, 0, 0)), f.x), mix(h31(i + vec3(0, 1, 0)), h31(i + vec3(1, 1, 0)), f.x), f.y),
			   mix(mix(h31(i + vec3(0, 0, 1)), h31(i + vec3(1, 0, 1)), f.x), mix(h31(i + vec3(0, 1, 1)), h31(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	opos = VERTEX;
	onrm = NORMAL;
	vcol = COLOR;
	to_world = mat3(MODEL_MATRIX);
}

void fragment() {
	vec3 n = normalize(onrm);
	vec3 w = pow(abs(n), vec3(5.0));
	w /= w.x + w.y + w.z;
	vec3 p = opos * tex_scale + vcol.b * 5.0;
	vec2 ux = p.zy * vec2(1.0, -1.0);
	vec2 uy = p.xz;
	vec2 uz = p.xy * vec2(1.0, -1.0);
	vec3 a = texture(rock_alb, ux).rgb * w.x + texture(rock_alb, uy).rgb * w.y + texture(rock_alb, uz).rgb * w.z;
	vec3 arm = texture(rock_arm, ux).rgb * w.x + texture(rock_arm, uy).rgb * w.y + texture(rock_arm, uz).rgb * w.z;
	vec3 tx = texture(rock_nrm, ux).xyz * 2.0 - 1.0;
	vec3 ty = texture(rock_nrm, uy).xyz * 2.0 - 1.0;
	vec3 tz = texture(rock_nrm, uz).xyz * 2.0 - 1.0;
	float lum = dot(a, vec3(0.3, 0.55, 0.15));
	float broad = n3(opos * 0.35 + vcol.b * 9.0);

	// Beds of stone: sloping, a little wavy, each its own tone; a dark crack where two meet.
	float lie = (opos.y + opos.x * 0.12 - opos.z * 0.07 + (n3(opos * vec3(0.2, 0.09, 0.2)) - 0.5) * 2.6 + (n3(opos * 1.1) - 0.5) * 0.35) / bed_m + vcol.b * 7.0;
	float bed = floor(lie);
	float in_bed = lie - bed;
	float tone = h31(vec3(bed, 3.0, 7.0));
	float side = 1.0 - smoothstep(0.55, 0.9, n.y);
	vec3 stone = mix(stone_a, stone_b, clamp(tone * 0.75 + broad * 0.4 - 0.1, 0.0, 1.0));
	vec3 col = stone * (0.45 + lum * 1.55);
	float px = fwidth(lie);
	float crack = (1.0 - smoothstep(0.0, 0.035 + px, min(in_bed, 1.0 - in_bed))) * side * (1.0 - smoothstep(0.1, 0.4, px));
	col *= 1.0 - 0.4 * crack * smoothstep(0.45, 0.7, n3(opos * vec3(0.5, 1.0, 0.5) + 4.0));

	// Rain has drawn thin dark lines down the walls.
	float around = atan(opos.z, opos.x) * 9.0;
	float run = smoothstep(0.62, 0.8, n3(vec3(around * 1.7, opos.y * 0.16, vcol.b * 20.0)));
	col *= 1.0 - (wet_m > 0.0 ? 0.2 : 0.06) * run * side * smoothstep(0.35, 0.65, n3(opos * 0.3 + 2.0));
	col *= 0.62 + 0.38 * vcol.g;
	col = mix(col, col * 1.22 + 0.02, vcol.r * 0.6);

	float rough = 0.84 + 0.1 * (arm.g - 0.5);
	// Bird lime where they stand: ledges, thin drips under them.
	float ledge = smoothstep(0.35, 0.75, n.y) * smoothstep(2.0, 5.0, opos.y);
	float drip = smoothstep(0.7, 0.86, n3(vec3(around * 2.6, opos.y * 0.3, 11.0))) * side * smoothstep(3.0, 7.0, opos.y) * smoothstep(0.55, 0.75, n3(opos * 0.33 + 8.0)) * 0.5;
	col = mix(col, vec3(0.74, 0.72, 0.66), lime * clamp(ledge * smoothstep(0.35, 0.7, n3(opos * 1.7)) * 0.7 + drip, 0.0, 0.8));

	// Turf on the tops, its rim eaten into by the stone.
	float grown = turf * smoothstep(0.62, 0.8, n.y + (lum - 0.4) * 0.35 + (n3(opos * 2.3) - 0.5) * 0.25) * smoothstep(turf_from - 1.0, turf_from + 1.0, opos.y);
	vec3 grass = mix(vec3(0.15, 0.24, 0.07), vec3(0.3, 0.36, 0.13), n3(opos * 1.1)) * (0.65 + 0.7 * n3(opos * vec3(9.0, 3.0, 9.0)));
	col = mix(col, grass, grown);

	// The sea's foot: weed, then a wet dark band with an uneven edge, then a pale salt line.
	if (wet_m > 0.0) {
		float edge = opos.y + (n3(opos * 0.9) - 0.5) * 0.9 + (lum - 0.4) * 0.6;
		float wet = 1.0 - smoothstep(wet_m * 0.75, wet_m * 1.15, edge);
		float weed = (1.0 - smoothstep(0.1, 0.65, edge)) * smoothstep(0.3, 0.6, n3(opos * vec3(5.0, 1.5, 5.0)));
		float salt = smoothstep(wet_m * 1.0, wet_m * 1.25, edge) * (1.0 - smoothstep(wet_m * 1.3, wet_m * 1.9, edge));
		col = mix(col, col * 1.18 + 0.03, salt * 0.5);
		col = mix(col, col * vec3(0.36, 0.37, 0.36), wet);
		col = mix(col, vec3(0.07, 0.085, 0.03), weed * 0.8);
		rough = mix(rough, 0.38, wet);
	}
	else {
		// A boulder ashore: pits and pale scars, lichen in rounds, sand and damp drawn up its foot.
		float pit = n3(opos * 6.0) * 0.6 + n3(opos * 15.0) * 0.4;
		col *= 0.7 + 0.45 * pit;
		float spot = n3(opos * 4.3 + vcol.b * 31.0) + (n3(opos * 17.0) - 0.5) * 0.4;
		float lichen = smoothstep(0.72, 0.8, spot) * smoothstep(-0.1, 0.5, n.y);
		col = mix(col, mix(vec3(0.42, 0.42, 0.33), vec3(0.33, 0.26, 0.1), step(0.5, n3(opos * 0.9 + 17.0))) * (0.7 + 0.5 * pit), lichen * 0.7 * (1.0 - grown));
		float foot = 1.0 - smoothstep(0.05, 0.55, opos.y + (n3(opos * 3.0) - 0.5) * 0.35);
		col = mix(col, vec3(0.085, 0.068, 0.048) * (0.7 + 0.6 * pit), foot * 0.85);
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = 0.35;
	AO = mix(1.0, arm.r, 0.7) * (0.6 + 0.4 * vcol.g);
	// The bumps bend the surface, never flip it.
	vec3 bump = vec3(0.0, -tx.y, tx.x) * w.x + vec3(ty.x, 0.0, ty.y) * w.y + vec3(tz.x, -tz.y, 0.0) * w.z;
	vec3 bent = normalize(n + bump * 0.9 * (1.0 - 0.6 * grown));
	NORMAL = normalize((VIEW_MATRIX * vec4(to_world * bent, 0.0)).xyz);
}
