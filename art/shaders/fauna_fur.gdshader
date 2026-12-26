shader_type spatial;
// [fauna2] Fur for the skinned animals (art/models/fauna/*.glb, fauna/fauna_rig.gd). The model's
// vertex colours are coat masks: R white areas (muzzle, bib, belly, socks), G tabby stripes,
// B low-frequency patches (calico), A soft occlusion. Per-instance coat colours make every
// animal its own (ginger tabby, tuxedo, grey, calico...). Soft look: fine strand grain, a warm
// subsurface-ish backlight, a fuzzy sheen at grazing angles. `shell` > 0 draws one fur shell
// (pushed out along the normal; strands discarded by a hash), used as next_pass layers.
render_mode diffuse_burley, specular_schlick_ggx, cull_back;

uniform vec3 look_tint = vec3(1.0); // as in fauna.gdshader
uniform float look_amt = 0.0;
uniform vec3 coat_base : source_color = vec3(0.86, 0.52, 0.24);
uniform vec3 coat_stripe : source_color = vec3(0.52, 0.25, 0.09);
uniform vec3 coat_white : source_color = vec3(0.93, 0.89, 0.82);
uniform vec3 coat_patch : source_color = vec3(0.12, 0.1, 0.09);
uniform float stripe_amt = 1.0;
uniform float white_amt = 0.5;
uniform float patch_amt = 0.0;

uniform float shell = 0.0;
uniform vec3 coat_gain = vec3(1.0); // baked coats: a warmer fur; white bibs, dark socks and noses stay
uniform vec2 coat_top = vec2(0.38, 0.52); // how light a fur may be and still take the gain
uniform bool baked = false;  // vendor models: the vertex colour is the albedo (no coat masks)
uniform float fur_len = 0.0045;
uniform float density = 1700.0;
uniform float sheen = 0.06;

// [skins] A painted coat with its hair as a normal map (as in fauna.gdshader); COLOR.g: wet (eyes, nose).
uniform bool skinned = false;
uniform sampler2D skin_col : source_color, filter_linear_mipmap_anisotropic, repeat_disable, hint_default_white;
uniform sampler2D skin_nrm : filter_linear_mipmap, repeat_disable, hint_normal;
uniform float skin_relief = 1.0;
uniform float skin_lift = 1.0; // a night scene may lift its animals out of the dark (times the painted coat)
// A coat of many colours (cats): where the skin's alpha is 1 its red is the light on the hair, green the
// stripes and blue how soon a spot turns white; COLOR.r the patches. The eyes' red is the light in the iris.
uniform bool coated = false;
uniform sampler2D skin_mask : filter_linear_mipmap_anisotropic, repeat_disable; // the same picture without the sRGB curve
uniform vec3 iris : source_color = vec3(0.7, 0.65, 0.2);
// Closed eyes: the ball takes the lid's colour, with the line of the lashes (COLOR.r = height on the eye).
uniform vec3 lid : source_color = vec3(0.45, 0.3, 0.2);
uniform float eye_closed = 0.0;

varying vec4 vc;
varying vec3 lp;

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

float vnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash13(i), hash13(i + vec3(1, 0, 0)), f.x), mix(hash13(i + vec3(0, 1, 0)), hash13(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash13(i + vec3(0, 0, 1)), hash13(i + vec3(1, 0, 1)), f.x), mix(hash13(i + vec3(0, 1, 1)), hash13(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	vc = COLOR;
	lp = VERTEX;
	if (shell > 0.0) {
		// Shorter fur on the face, paws and tail tip would need a mask; occlusion is a fair proxy.
		VERTEX += NORMAL * fur_len * shell * (0.5 + 0.5 * COLOR.a) - vec3(0.0, fur_len * 0.35 * shell * shell, 0.0);
	}
}

// The skin's normal map in the frame its own texture directions give, so a bent leg needs no tangents.
vec3 relief(vec3 n, vec3 at, vec2 uv, vec3 m) {
	vec3 e1 = dFdx(at);
	vec3 e2 = dFdy(at);
	vec2 d1 = dFdx(uv);
	vec2 d2 = dFdy(uv);
	vec3 p2 = cross(e2, n);
	vec3 p1 = cross(n, e1);
	vec3 t = p2 * d1.x + p1 * d2.x;
	vec3 b = p2 * d1.y + p1 * d2.y;
	float s = max(max(dot(t, t), dot(b, b)), 1e-20);
	float hand = sign(dot(cross(e1, e2), n)); // a frame drawn upside down (render targets) turns both
	return normalize((t * m.x + b * m.y) * hand * inversesqrt(s) + n * m.z);
}

// [skins] The game's sun burns a white coat out and drives a brown one to orange: whites come down to
// where their strokes still show, colours a step towards their own grey.
vec3 sunlit(vec3 a, float gloss) {
	float l = dot(a, vec3(0.2126, 0.7152, 0.0722));
	return mix(vec3(l), a, mix(0.72, 1.0, gloss)) * mix(1.0, 0.72, smoothstep(0.0, 0.5, l) * (1.0 - gloss)) * mix(skin_lift, 1.0, gloss);
}

void fragment() {
	if (skinned) {
		vec3 m = texture(skin_nrm, UV).xyz * 2.0 - 1.0;
		m.xy *= skin_relief;
		m.z = sqrt(max(1.0 - dot(m.xy, m.xy), 0.02));
		NORMAL = relief(normalize(NORMAL), VERTEX, UV, m);
		vec4 k = texture(skin_col, UV);
		vec3 a = k.rgb;
		if (coated) {
			vec2 grows = texture(skin_mask, UV).gb;
			float white = smoothstep(0.9 - white_amt, 1.1 - white_amt, grows.y);
			vec3 c = mix(coat_base, coat_stripe, grows.x * stripe_amt);
			c = mix(c, coat_patch, smoothstep(0.46, 0.54, vc.r) * patch_amt);
			a = mix(a, mix(c, coat_white, white) * k.r * 1.7, smoothstep(0.04, 0.35, k.a));
			a = mix(a, iris * k.r * 1.7, vc.g);
		}
		float wet = vc.g;
		if (vc.g > 0.5 && eye_closed > 0.5) {
			a = mix(lid, vec3(0.02, 0.015, 0.012), 1.0 - smoothstep(0.03, 0.08, abs(vc.r - 0.42)));
			wet = 0.0;
		}
		a = sunlit(a, wet);
		a = mix(a, pow(look_tint, vec3(2.2)) * clamp(dot(a, vec3(0.2126, 0.7152, 0.0722)) * 3.0 + 0.12, 0.0, 1.25), look_amt);
		ALBEDO = a;
		ROUGHNESS = mix(0.82, 0.08, wet);
		SPECULAR = mix(0.25, 0.6, wet);
		RIM = sheen * (1.0 - wet);
		RIM_TINT = 0.7;
		BACKLIGHT = a * 0.1 * (1.0 - wet);
	} else if (baked) {
		vec3 bc = vc.rgb;
		float fur = dot(bc, vec3(0.2126, 0.7152, 0.0722));
		bc *= mix(vec3(1.0), coat_gain, smoothstep(0.07, 0.13, fur) * (1.0 - smoothstep(coat_top.x, coat_top.y, fur)));
		float grain0 = vnoise(lp * vec3(density * 0.35, density, density * 0.35));
		vec3 alb0 = bc * (0.97 + 0.06 * grain0);
		if (shell > 0.0) {
			float graze0 = 1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
			if (hash13(floor(lp * density)) < shell * 0.95 + 0.05 + graze0 * graze0 * shell * 0.8) {
				discard;
			}
			alb0 *= mix(0.8, 1.05, shell);
		}
		alb0 = mix(alb0, pow(look_tint, vec3(2.2)) * clamp(dot(alb0, vec3(0.2126, 0.7152, 0.0722)) * 3.0 + 0.12, 0.0, 1.25), look_amt);
		ALBEDO = alb0;
		ROUGHNESS = 0.85;
		SPECULAR = 0.25;
		RIM = sheen;
		RIM_TINT = 0.7;
		BACKLIGHT = alb0 * 0.1;
	} else {
	float t = mix(1.1, 0.3, white_amt);
	float white = smoothstep(t - 0.2, t + 0.2, vc.r);
	float stripe = smoothstep(0.1, 0.9, vc.g) * stripe_amt;
	float patch = smoothstep(0.62, 0.7, vc.b) * patch_amt;
	vec3 c = mix(coat_base, coat_stripe, stripe);
	c = mix(c, coat_patch, patch);
	c = mix(c, coat_white, white);
	// Strand grain: fine streaks in the coat.
	float grain = vnoise(lp * vec3(density, density * 0.26, density * 0.83));
	float detail = 1.0 - smoothstep(0.6, 2.8, length(fwidth(lp)) * density);
	c *= 1.0 + (grain - 0.5) * mix(0.06, 0.24, detail);
	if (shell > 0.0) {
		float strand = hash13(floor(lp * density));
		float graze = 1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
		if (strand < shell * 0.95 + 0.05 + graze * graze * shell * 0.8) {
			discard;
		}
		c *= mix(0.78, 1.05, shell);
	}
	vec3 alb = c * mix(0.55, 1.0, vc.a);
	ALBEDO = alb;
	ROUGHNESS = 0.85;
	SPECULAR = 0.25;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	RIM = sheen;
	RIM_TINT = 0.7;
	BACKLIGHT = alb * 0.1;
	ALBEDO = alb * (1.0 - 0.12 * fres);
	}
}
