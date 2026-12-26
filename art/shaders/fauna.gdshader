shader_type spatial;
// [wild] Animals (fauna/fauna.gd, meshes from fauna/fauna_models.gd), drawn as MultiMeshes.
// Cheap rig in the vertex shader: every vertex carries CUSTOM0 = (pivot.xyz, part id) and each
// instance passes INSTANCE_CUSTOM = (cycle phase, gait/flap amount, packed head yaw+pitch,
// packed coat index + tail amount). Parts: 0 body, 1-4 legs FL FR BL BR (trot), 5 head/neck,
// 6 tail, 7/8 wings L/R, 9 fish body flex, 10/11 outer wings L/R, 12 hind pair, 13 front pair
// (hoppers), 14 a dolphin's body (heaves up and down). [fauna2] Wings flap in two segments: the arm about the shoulder, the hand (CUSTOM1 =
// shoulder pivot) lagging behind and folding back on the upstroke, so a flap reads as a flap.
// [skins] Animals sculpted as one body (art/models/fauna/sculpt/, `skinned`) bend instead of hinging:
// CUSTOM1.w = give + 2 * round(50 * knee), give = how little of its part's turn a vertex follows (0 all
// of it), knee = how much of the knee's bend (pivot in CUSTOM1.xyz). Parts 15-18: legs held out to the
// side (L R L R, the second pair out of step). Their UV is the skin's texture and COLOR.rg takes
// over the two below.
// UV.x = how much the coat tint applies, UV.y = gloss (eyes, noses, wet beaks).
render_mode diffuse_burley, specular_schlick_ggx, cull_back;

uniform vec3 coats[8];
uniform float fur_rim = 0.25;
uniform float roughness_base = 0.82;
uniform float sss_amt = 0.08;
uniform float coat_sat = 0.55;
uniform vec3 coat_gain = vec3(1.0); // times the coat's own colour (linear), for those that daylight bleached; white parts stay
uniform vec3 look_tint = vec3(1.0); // a planet's own colour for the species (sRGB); light and dark markings stay
uniform float look_amt = 0.0;
uniform bool skinned = false;
uniform sampler2D skin_col : source_color, filter_linear_mipmap_anisotropic, repeat_disable, hint_default_white; // A: how much the coat tints
uniform sampler2D skin_nrm : filter_linear_mipmap, repeat_disable, hint_normal;
uniform float skin_relief = 1.0;
uniform float skin_lift = 1.0; // a night scene may lift its animals out of the dark (times the painted coat)
uniform float wave = 0.0; // a lizard's body bends from side to side as it runs (m at the tail)

varying float v_ao;
varying vec2 v_mask;
varying vec3 v_tint;
varying vec2 v_uv;

vec3 rot_x(vec3 v, float a) { float c = cos(a); float s = sin(a); return vec3(v.x, c * v.y - s * v.z, s * v.y + c * v.z); }
vec3 rot_y(vec3 v, float a) { float c = cos(a); float s = sin(a); return vec3(c * v.x + s * v.z, v.y, -s * v.x + c * v.z); }
vec3 rot_z(vec3 v, float a) { float c = cos(a); float s = sin(a); return vec3(c * v.x - s * v.y, s * v.x + c * v.y, v.z); }

void vertex() {
	vec3 piv = CUSTOM0.xyz;
	int part = int(CUSTOM0.w + 0.5);
	float phase = INSTANCE_CUSTOM.x;
	float gait = INSTANCE_CUSTOM.y;
	float hz = INSTANCE_CUSTOM.z;
	float head_yaw = floor(hz) / 50.0 - 2.0;
	float head_pitch = fract(hz) / 0.99 * 2.5 - 1.0;
	float w = INSTANCE_CUSTOM.w;
	float tail = mod(w, 2.0);
	vec3 p = VERTEX - piv;
	vec3 n = NORMAL;
	vec3 base = piv;
	float give = skinned ? 1.0 - mod(CUSTOM1.w, 2.0) : 1.0;
	float knee = skinned ? floor(CUSTOM1.w * 0.5) / 50.0 : 0.0;
	if (part >= 1 && part <= 4) {
		float off = (part == 2 || part == 3) ? 3.14159 : 0.0;
		float a = sin(phase + off) * gait * give;
		if (knee > 0.0) { // the foot comes up as the leg swings forward
			float k = max(cos(phase + off), 0.0) * gait * knee * (part <= 2 ? -1.1 : 0.8);
			vec3 kp = CUSTOM1.xyz - piv;
			p = rot_x(p - kp, k) + kp; n = rot_x(n, k);
		}
		p = rot_x(p, a); n = rot_x(n, a);
	} else if (part == 12 || part == 13) {
		float a = sin(phase + (part == 13 ? 3.14159 : 0.0)) * gait * give;
		p = rot_x(p, a); n = rot_x(n, a);
	} else if (part == 5) {
		p = rot_x(p, -head_pitch * give); n = rot_x(n, -head_pitch * give);
		p = rot_y(p, head_yaw * give); n = rot_y(n, head_yaw * give);
	} else if (part == 6) {
		float a = sin(TIME * 5.0 + float(INSTANCE_ID) * 1.7) * tail * give;
		p = rot_y(p, a); n = rot_y(n, a);
	} else if (part == 7 || part == 8 || part == 10 || part == 11) {
		float side = (part == 7 || part == 10) ? -1.0 : 1.0;
		// Main stroke (a touch more up than down) plus a slight dihedral when gliding. A sculpted wing
		// moves less at the arm and more at the hand: a stiff arm showed its whole flat side.
		float a = ((sin(phase) * (skinned ? 0.56 : 0.85) + 0.1) * gait + tail * 0.12) * side * (part >= 10 ? 1.0 : give);
		if (part >= 10) {
			float fold = max(cos(phase), 0.0) * gait * give;
			float lag = sin(phase - 0.9) * gait * (skinned ? 0.62 : 0.45) * give - fold * 0.3;
			p = rot_y(p, -side * fold * 0.6); n = rot_y(n, -side * fold * 0.6);
			p = rot_z(p, side * lag); n = rot_z(n, side * lag);
			p += piv - CUSTOM1.xyz;
			base = CUSTOM1.xyz;
		}
		p = rot_z(p, a); n = rot_z(n, a);
	} else if (part == 9) {
		float k = max(p.z, 0.0);
		p.x += sin(phase - p.z * 9.0) * gait * k * 0.35;
	} else if (part == 14) { // a dolphin's body: the tail beats up and down
		float k = max(p.z, 0.0);
		p.y += sin(phase - k * 1.2) * gait * k * k * 0.35;
		n.z -= n.y * cos(phase - k * 1.2) * gait * k * 0.7;
	} else if (part >= 15 && part <= 18) {
		float side = (part == 15 || part == 17) ? -1.0 : 1.0;
		float t = phase + (part >= 17 ? 3.14159 : 0.0);
		float lift = max(cos(t), 0.0) * gait * 0.4 * give * side;
		float a = sin(t) * gait * 0.6 * give * side;
		p = rot_z(p, lift); n = rot_z(n, lift);
		p = rot_y(p, a); n = rot_y(n, a);
	}
	VERTEX = p + base;
	if (wave > 0.0) {
		float along = VERTEX.z * 14.0;
		float how = wave * (0.15 + smoothstep(0.0, 0.3, VERTEX.z));
		VERTEX.x += (sin(phase - along) * min(gait * 1.6, 1.0) + sin(TIME * 0.7 + float(INSTANCE_ID) - along * 0.6) * 0.35) * how;
	}
	NORMAL = normalize(n);
	// Cheap baked occlusion: undersides and the belly line sit in shadow.
	v_ao = mix(skinned ? 0.8 : 0.62, 1.0, smoothstep(-0.7, 0.5, NORMAL.y));
	v_mask = skinned ? COLOR.rg : UV;
	v_uv = UV;
	int coat = int(floor(w / 2.0) + 0.5);
	v_tint = coats[clamp(coat, 0, 7)];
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
	vec4 skin = vec4(COLOR.rgb, 1.0);
	if (skinned) {
		skin = texture(skin_col, v_uv);
		vec3 m = texture(skin_nrm, v_uv).xyz * 2.0 - 1.0;
		m.xy *= skin_relief;
		m.z = sqrt(max(1.0 - dot(m.xy, m.xy), 0.02));
		NORMAL = relief(normalize(NORMAL), VERTEX, v_uv, m);
	}
	// Vertex colours and coat tints are authored in sRGB.
	vec3 alb = skinned ? skin.rgb * mix(vec3(1.0), pow(v_tint, vec3(2.2)), skin.a) : pow(mix(COLOR.rgb, COLOR.rgb * v_tint, v_mask.x), vec3(2.2));
	// [a6] The 2.2 curve doubles a colour's saturation as it darkens it (a buff rabbit authored at
	// S 0.16 drew orange-brown at S 0.6 in sunlight). Pull the coat back toward its own grey; eyes,
	// beaks and noses (gloss) keep their colour.
	alb = skinned ? sunlit(alb, v_mask.y) : mix(vec3(dot(alb, vec3(0.2126, 0.7152, 0.0722))), alb, mix(coat_sat, 1.0, v_mask.y));
	alb *= skinned ? vec3(1.0) : mix(vec3(1.0), coat_gain, (1.0 - v_mask.y) * (1.0 - smoothstep(0.45, 0.62, dot(alb, vec3(0.2126, 0.7152, 0.0722)))));
	alb = mix(alb, pow(look_tint, vec3(2.2)) * clamp(dot(alb, vec3(0.2126, 0.7152, 0.0722)) * 3.0 + 0.12, 0.0, 1.25), look_amt * (1.0 - v_mask.y));
	ALBEDO = alb * v_ao;
	ROUGHNESS = mix(roughness_base, 0.12, v_mask.y);
	SPECULAR = mix(0.3, 0.7, v_mask.y);
	// Soft fur/feather sheen at grazing angles, coloured by the coat.
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	RIM = fur_rim * (1.0 - v_mask.y);
	RIM_TINT = 0.6;
	BACKLIGHT = vec3(sss_amt) * alb;
	EMISSION = alb * rim * 0.04;
}
