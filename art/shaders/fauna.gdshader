shader_type spatial;
// [wild] Animals (fauna/fauna.gd, meshes from fauna/fauna_models.gd), drawn as MultiMeshes.
// Cheap rig in the vertex shader: every vertex carries CUSTOM0 = (pivot.xyz, part id) and each
// instance passes INSTANCE_CUSTOM = (cycle phase, gait/flap amount, packed head yaw+pitch,
// packed coat index + tail amount). Parts: 0 body, 1-4 legs FL FR BL BR (trot), 5 head/neck,
// 6 tail, 7/8 wings L/R, 9 fish body flex, 10/11 outer wings L/R, 12 hind pair, 13 front pair
// (hoppers), 14 a dolphin's body (heaves up and down). [fauna2] Wings flap in two segments: the arm about the shoulder, the hand (CUSTOM1 =
// shoulder pivot) lagging behind and folding back on the upstroke, so a flap reads as a flap.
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

varying float v_ao;
varying vec2 v_mask;
varying vec3 v_tint;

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
	if (part >= 1 && part <= 4) {
		float off = (part == 2 || part == 3) ? 3.14159 : 0.0;
		float a = sin(phase + off) * gait;
		p = rot_x(p, a); n = rot_x(n, a);
	} else if (part == 12 || part == 13) {
		float a = sin(phase + (part == 13 ? 3.14159 : 0.0)) * gait;
		p = rot_x(p, a); n = rot_x(n, a);
	} else if (part == 5) {
		p = rot_x(p, -head_pitch); n = rot_x(n, -head_pitch);
		p = rot_y(p, head_yaw); n = rot_y(n, head_yaw);
	} else if (part == 6) {
		float a = sin(TIME * 5.0 + float(INSTANCE_ID) * 1.7) * tail;
		p = rot_y(p, a); n = rot_y(n, a);
	} else if (part == 7 || part == 8 || part == 10 || part == 11) {
		float side = (part == 7 || part == 10) ? -1.0 : 1.0;
		// Main stroke (a touch more up than down) plus a slight dihedral when gliding.
		float a = ((sin(phase) * 0.85 + 0.1) * gait + tail * 0.12) * side;
		if (part >= 10) {
			float fold = max(cos(phase), 0.0) * gait;
			float lag = sin(phase - 0.9) * gait * 0.45 - fold * 0.3;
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
	}
	VERTEX = p + base;
	NORMAL = normalize(n);
	// Cheap baked occlusion: undersides and the belly line sit in shadow.
	v_ao = mix(0.62, 1.0, smoothstep(-0.7, 0.5, NORMAL.y));
	v_mask = UV;
	int coat = int(floor(w / 2.0) + 0.5);
	v_tint = coats[clamp(coat, 0, 7)];
}

void fragment() {
	// Vertex colours and coat tints are authored in sRGB.
	vec3 alb = pow(mix(COLOR.rgb, COLOR.rgb * v_tint, v_mask.x), vec3(2.2));
	// [a6] The 2.2 curve doubles a colour's saturation as it darkens it (a buff rabbit authored at
	// S 0.16 drew orange-brown at S 0.6 in sunlight). Pull the coat back toward its own grey; eyes,
	// beaks and noses (gloss) keep their colour.
	alb = mix(vec3(dot(alb, vec3(0.2126, 0.7152, 0.0722))), alb, mix(coat_sat, 1.0, v_mask.y));
	alb *= mix(vec3(1.0), coat_gain, (1.0 - v_mask.y) * (1.0 - smoothstep(0.45, 0.62, dot(alb, vec3(0.2126, 0.7152, 0.0722)))));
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
