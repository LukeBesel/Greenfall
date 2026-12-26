shader_type spatial;
render_mode cull_disabled, world_vertex_coords, depth_draw_opaque;
// [art7] Every plant of the regrowth kit (art/models/flora, plants/flora_kit.gd): one material.
// Vertex colour: r sway weight, g ambient occlusion, b flutter phase, a kind (0 wood, 0.5 leaf,
// 1 petal). INSTANCE_CUSTOM: rgb petal colour, a a random per plant in its fraction and [regions]
// how dry its land is in eighths in its whole part (CellVerdure.pack_rnd). No instance colours.
// Wind: a lean downwind that gusts in bands travelling across the land, each plant swinging in
// it at its own phase; leaf cards flutter on top. All of it along the ground at the plant (the
// world is a sphere: up is the plant's own position).

uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform float wind = 1.0;
uniform float cut = 0.42;
uniform float gain = 1.0;
uniform float leaf_gain = 1.0;
// 0 = this plant's own colours; towards 1 the far crowns sink into the ground's green.
uniform float lush = 1.0;
// [greening] Metres round the camera in which the plant dissolves (a street tree's crown over the
// sidewalk, the camera behind Lumi); 0 = off (plants/town_green.gd sets it on its own copy).
uniform float near_fade = 0.0;
// Metres from the camera to Lumi while it follows him: what stands between them in the middle of the
// picture dissolves (a whole crown fits in there, farther off than near_fade); 0 = off.
global uniform float lumi_sight;

varying vec4 vc;
varying vec3 tint;
varying float rnd;
varying float dry;
varying float patchy;
varying float root;

const vec3 W1 = vec3(0.62, 0.21, 0.76);
const vec3 W2 = vec3(-0.48, 0.55, 0.68);

void vertex() {
	vc = COLOR;
	tint = INSTANCE_CUSTOM.rgb;
	float packed = INSTANCE_CUSTOM.a;
	dry = floor(packed) * 0.125;
	rnd = packed - floor(packed);
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 up = normalize(origin);
	float sc = length(MODEL_MATRIX[1].xyz);
	// The two grass tiles in build_flora.py stand on wide straight edges.
	// Pull their feet together and below the soil on uneven ground. Keep
	// separate tips and round the normals out from the centre of the tuft.
	root = 0.0;
	int tile = int(UV.x * 4.0) + int(UV.y * 4.0) * 4;
	if (tile == 5 || tile == 15) {
		vec3 radial = VERTEX - origin;
		radial -= up * dot(radial, up);
		root = 1.0 - step(0.01, vc.r);
		float rim = smoothstep(0.55, 0.89, length(radial) / max(length(MODEL_MATRIX[0].xyz), 0.001));
		VERTEX -= radial * mix(0.07 + 0.30 * rim, 0.69, root) + up * root * min(0.064, sc * 0.17);
		VERTEX += up * (((vc.b - 0.5) * 0.19 + rim * 0.12) * sc * (1.0 - root));
		NORMAL = normalize(NORMAL + radial * 0.43);
	} else if (tile == 4) {
		// The fern's six tips sat edge-on at walking height. Roll each
		// leaf and vary its pitch with its direction in the prevailing wind.
		// Fronds in street grates use sway weights below 0.02.
		if (vc.r > 0.08) {
			float tip = step(0.3, vc.r);
			float pitch = dot(NORMAL - up * dot(NORMAL, up), W1);
			float rise = 0.22 * tip + (0.31 + 0.52 * tip) * pitch + (vc.b - 0.5) * 0.06;
			float roll = (UV.x - 0.125) * (0.46 + 0.64 * rnd);
			VERTEX += up * sc * (rise + roll);
			UV.y -= 0.034 * (1.0 - tip);
			root = 0.42 * (1.0 - tip);
		} else if (vc.g > 0.4 && vc.r < 0.01) {
			root = 0.85;
		}
	} else if (tile == 12) {
		// The weed's two overlapping rosettes surround a pair of stems.
		// Keep the lower leaves dark and let the upper leaves catch light.
		root = mix(0.87, 0.56, step(0.01, vc.r));
	}
	vec3 wd = normalize(W1 - up * dot(W1, up));
	vec3 cross_w = cross(up, wd);
	// gust bands, 100-200 m apart, rolling downwind; a slower swell bends their front
	float g = sin(dot(origin, W1) * 0.045 - TIME * 0.85 + 2.2 * sin(dot(origin, W2) * 0.019 - TIME * 0.23));
	g = 0.5 + 0.5 * g;
	float strength = 0.3 + 1.0 * g * sqrt(g);
	float ph = rnd * 6.283 + dot(origin, W1) * 0.35;
	float swing = sin(TIME * (1.5 + 0.9 * rnd) + ph);
	float swing2 = sin(TIME * (2.3 + 0.7 * rnd) + ph * 1.7);
	float w = vc.r * sc * wind;
	float bend = strength * (0.62 + 0.38 * swing);
	VERTEX += wd * (bend * w) + cross_w * (swing2 * 0.22 * strength * w);
	VERTEX -= up * (bend * bend * w * 0.22);
	// leaf flutter: small, quick, each card on its own
	float leaf = step(0.25, vc.a);
	float fl = sin(TIME * (5.5 + 3.0 * vc.b) + vc.b * 37.0 + rnd * 11.0);
	VERTEX += NORMAL * (fl * 0.016 * sc * leaf * strength * wind * min(1.0, vc.r * 12.0));
	// colour patches a few metres across (dry / lush), the same for neighbours
	patchy = sin(dot(origin, W2) * 0.21) * sin(dot(origin, W1.zxy) * 0.17 + 1.3);
	// A slot given back is hidden with no size at the planet's centre (CellVerdure.ZERO), where there
	// is no up and no normal: every line above then gives NaN corners, and those went to the graphics chip.
	if (sc < 0.0001) {
		VERTEX = vec3(0.0);
		NORMAL = vec3(0.0, 1.0, 0.0);
	}
}

void fragment() {
	vec4 t = texture(atlas, UV);
	// the normals are the crown's or the clump's own (puffed), the same for both faces of a card:
	// undo the flip the renderer gives a two-sided material's back faces
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ALPHA = t.a;
	// [petals] The poppy's five broad petals met edge to edge and read as one disc of paper: cut a
	// notch between each two, and let both heads (daisy, poppy) darken into the middle.
	float eye = 1.0;
	vec2 tuv = UV * 4.0;
	if (vc.a > 0.75 && tuv.y >= 2.0 && tuv.y < 3.0 && tuv.x < 2.0) {
		vec2 hc = fract(tuv) - 0.5;
		float hr = length(hc);
		eye = mix(0.38, 1.0, smoothstep(0.10, 0.36, hr));
		if (tuv.x >= 1.0) {
			ALPHA *= step(hr, 0.37 + 0.095 * sin(5.0 * atan(hc.y, hc.x)));
		}
	}
	if (near_fade > 0.0) {
		float ign = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
		float whole = smoothstep(near_fade * 0.45, near_fade, length(VERTEX));
		if (lumi_sight > 0.0) {
			float side = length(VERTEX.xy) / max(-VERTEX.z, 0.01);
			whole = min(whole, max(smoothstep(0.24, 0.42, side), smoothstep(lumi_sight - 1.6, lumi_sight - 0.8, -VERTEX.z)));
		}
		if (whole < ign) {
			discard;
		}
	}
	// far cards keep their cover as the mipmaps thin the blades out
	ALPHA_SCISSOR_THRESHOLD = mix(cut, 0.16, smoothstep(8.0, 45.0, length(VERTEX)));
	vec3 col = t.rgb;
	float leaf = step(0.25, vc.a);
	float petal = step(0.75, vc.a);
	// petals: the unsaturated (white) pixels take the plant's colour; centres and leaves keep theirs
	float mx = max(col.r, max(col.g, col.b));
	float mn = min(col.r, min(col.g, col.b));
	float white = petal * (1.0 - smoothstep(0.1, 0.32, (mx - mn) / max(mx, 0.001)));
	col = mix(col, col * tint * eye, white);
	// [regions] the moss card is built as kind 0 (wood) and kept its atlas lime (bright discs on
	// fresh ground, more of them with the moss-rich communities): green-dominant texels of a wood
	// card take the leaves' colour steps too; bark (brown, grey, birch white) is not green-dominant
	// A flower card is a leaf only where it is green: its yellow or black middle was turned green too.
	float lf = max(leaf - petal, (1.0 - leaf + petal) * smoothstep(0.03, 0.1, col.g - max(col.r, col.b)));
	// leaves: every plant a little its own green, drier or lusher in patches
	vec3 var_c = mix(vec3(1.08, 1.03, 0.8), vec3(0.82, 0.98, 0.92), clamp(rnd * 0.7 + patchy * 0.4 + 0.15, 0.0, 1.0)) * mix(0.82, 1.12, fract(rnd * 7.3));
	col = mix(col, col * var_c, lf * (1.0 - white));
	// [light] Leaves sat a lime card on a dark sward. Greens are pulled toward a quieter leaf
	// green (less yellow), and a clump's foot sinks into the ground's own dark green, so the grass
	// stands in the lawn instead of on it.
	// The greens are the art direction's living green (olive and moss, never lime): the atlas keeps
	// its light and dark, its hue is pulled most of the way to that ramp.
	float lum = dot(col, vec3(0.3, 0.55, 0.15));
	vec3 olive = mix(vec3(0.085, 0.15, 0.036), vec3(0.25, 0.33, 0.075), smoothstep(0.04, 0.42, lum));
	col = mix(col, olive * mix(vec3(1.0), var_c, 0.6), 0.72 * lf * (1.0 - white));
	// [regions] dust and pioneer land: leaves go toward a dry straw khaki (still a plant, never brown)
	float dl = dot(col, vec3(0.3, 0.55, 0.15));
	col = mix(col, vec3(1.34, 1.12, 0.58) * dl, clamp(dry, 0.0, 1.0) * 0.8 * lf * (1.0 - white));
	// [regions] Leaves at the art direction's saturation (about 0.5, hue toward moss): in the noon sun
	// the olive ramp rendered as lime (S 0.75-0.85 at hue 70 on the tufts, frames at S 0.40-0.51).
	float ll = dot(col, vec3(0.3, 0.55, 0.15));
	col = mix(col, mix(vec3(ll), col, 0.55) * vec3(0.95, 1.0, 1.14), lf * (1.0 - white));
	col *= mix(mix(0.5, 0.36, leaf), 1.0, vc.g);
	// Self-shade the roots across the whole clump, including the shaded
	// side where the light function wraps sun through the blades.
	float foot = smoothstep(0.27, 1.0, root);
	col *= 1.0 - 0.36 * foot;
	AO = 1.0 - 0.45 * foot;
	// leaves are painted at their true (dark) reflectance; the game's ground is graded brighter
	// petals are paper-white at most: at 0.92 a blossom crown glowed under the moon
	ALBEDO = min(col * mix(mix(gain, leaf_gain, leaf), 0.72, white) * lush, vec3(0.7));
	ROUGHNESS = mix(0.9, 0.62, leaf);
	SPECULAR = mix(0.1, 0.28, leaf) * (1.0 - 0.59 * foot);
}

void light() {
	// soft wrap on the puffed normals, and the low sun coming through the leaves from behind
	float ndl = dot(NORMAL, LIGHT);
	float leaf = step(0.25, vc.a);
	float wrap = clamp((ndl + 0.35) / 1.35, 0.0, 1.0);
	float through = (max(-ndl, 0.0) * 0.45 + pow(max(dot(VIEW, -LIGHT), 0.0), 3.0) * 1.1) * leaf * (0.35 + 0.65 * vc.g);
	// Sunlight turns yellow-green on its way through a leaf. Moonlight is too weak for that: under
	// it (the one cool light in the sky) leaves stay dark and grey-green instead of glowing.
	float moon = 1.0 - smoothstep(0.76, 0.92, LIGHT_COLOR.r / max(LIGHT_COLOR.b, 0.0001));
	through *= 1.0 - 0.8 * moon;
	vec3 seen = mix(vec3(1.0), vec3(0.50, 0.60, 0.80), moon * leaf);
	// a crown is not a wall: a third of the sun or moon finds its way through the leaves above. Only
	// theirs: a lamp's attenuation is its distance too, and a third of every street lamp in reach
	// lit whole crowns and hedges yellow, however far away it stood.
	float att = LIGHT_IS_DIRECTIONAL ? mix(ATTENUATION, 1.0, 0.34 * leaf * vc.g) : ATTENUATION;
	DIFFUSE_LIGHT += LIGHT_COLOR * seen * att * (vec3(wrap) + through * vec3(1.25, 1.2, 0.42)) / PI;
}
