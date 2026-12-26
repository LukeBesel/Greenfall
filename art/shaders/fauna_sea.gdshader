shader_type spatial;
// Tidewell's swimmers (planet/planets/tidewell/sea_life.gd): the rig of fauna.gdshader for an animal
// that is half in and half under the sea. The sea there is hardly see-through and is drawn into the depth
// buffer, so what lies under it would never be seen. Here every part under the surface is drawn just on
// top of it, along the line of sight, so it keeps its place in the picture, and it fades into the water
// the deeper it lies. Parts above the surface are drawn as they are. The instance colour's alpha is
// the animal's own height over the sea (metres).
render_mode diffuse_burley, specular_schlick_ggx, cull_back, blend_mix, depth_draw_always, skip_vertex_transform;

uniform vec3 coats[8];
uniform float roughness_base = 0.4;
uniform float clear_m = 1.15; // metres of water after which only a third of it is left

uniform bool skinned = false; // sculpted as one body with a painted skin (fauna.gdshader, [skins])
uniform sampler2D skin_col : source_color, filter_linear_mipmap_anisotropic, repeat_disable, hint_default_white;

varying vec2 v_uv;
varying vec2 v_mask;
varying vec3 v_tint;
varying float v_wet; // metres of water between it and the eye
varying float v_ao;

vec3 rot_x(vec3 v, float a) { float c = cos(a); float s = sin(a); return vec3(v.x, c * v.y - s * v.z, s * v.y + c * v.z); }
vec3 rot_y(vec3 v, float a) { float c = cos(a); float s = sin(a); return vec3(c * v.x + s * v.z, v.y, -s * v.x + c * v.z); }
vec3 rot_z(vec3 v, float a) { float c = cos(a); float s = sin(a); return vec3(c * v.x - s * v.y, s * v.x + c * v.y, v.z); }

void vertex() {
	// The rig: fauna.gdshader, the parts that swimmers have.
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
	if (part >= 1 && part <= 4) {
		float a = sin(phase + ((part == 2 || part == 3) ? 3.14159 : 0.0)) * gait * give;
		p = rot_x(p, a); n = rot_x(n, a);
	} else if (part == 5) {
		p = rot_y(rot_x(p, -head_pitch * give), head_yaw * give); n = rot_y(rot_x(n, -head_pitch * give), head_yaw * give);
	} else if (part == 6) {
		float a = sin(TIME * 1.6 + float(INSTANCE_ID) * 1.7) * tail * give;
		p = rot_y(p, a); n = rot_y(n, a);
	} else if (part == 7 || part == 8 || part == 10 || part == 11) {
		float side = (part == 7 || part == 10) ? -1.0 : 1.0;
		float a = (sin(phase) * 0.85 + 0.1) * gait * side * (part >= 10 ? 1.0 : give);
		if (part >= 10) {
			float lag = sin(phase - 0.9) * gait * 0.45 * give;
			p = rot_z(p, side * lag); n = rot_z(n, side * lag);
			p += piv - CUSTOM1.xyz;
			base = CUSTOM1.xyz;
		}
		p = rot_z(p, a); n = rot_z(n, a);
	} else if (part == 9) {
		p.x += sin(phase - p.z * 9.0) * gait * max(p.z, 0.0) * 0.35;
	} else if (part == 14) {
		float k = max(p.z, 0.0);
		p.y += sin(phase - k * 1.2) * gait * k * k * 0.35;
		n.z -= n.y * cos(phase - k * 1.2) * gait * k * 0.7;
	}
	// Onto the sea.
	vec3 mid = MODEL_MATRIX[3].xyz;
	vec3 up = normalize(mid);
	vec3 at = (MODEL_MATRIX * vec4(p + base, 1.0)).xyz;
	vec3 eye = CAMERA_POSITION_WORLD;
	float h = dot(at - mid, up) + COLOR.a;
	float eye_h = dot(eye - mid, up) + COLOR.a;
	v_wet = 0.0;
	if (h < 0.0 && eye_h > 0.05) {
		at += (MODEL_MATRIX[0].xyz * sin(TIME * 2.1 + at.x * 5.0 + at.z * 3.0)) * 0.012 * smoothstep(0.0, 0.12, -h); // the water moves over it
		float to_sea = eye_h / (eye_h - h);
		float far = distance(eye, at);
		v_wet = far * (1.0 - to_sea);
		// In front of the surface; what lies nearer to the eye stays nearer.
		float order = clamp((far - distance(eye, mid)) / max(far, 0.1), -0.5, 0.5);
		at = eye + (at - eye) * to_sea * (1.0 - 0.02 * smoothstep(0.0, 0.05, -h) + 0.018 * order);
	}
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	NORMAL = normalize(mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX) * n);
	v_ao = mix(0.62, 1.0, smoothstep(-0.7, 0.5, n.y));
	v_mask = skinned ? COLOR.rg : UV;
	v_uv = UV;
	v_tint = coats[clamp(int(floor(w / 2.0) + 0.5), 0, 7)];
}

void fragment() {
	vec4 skin = skinned ? texture(skin_col, v_uv) : vec4(1.0);
	vec3 alb = (skinned ? skin.rgb * mix(vec3(1.0), pow(v_tint, vec3(2.2)), skin.a) : pow(mix(COLOR.rgb, COLOR.rgb * v_tint, v_mask.x), vec3(2.2))) * v_ao;
	float left = exp(-v_wet / clear_m);
	float under = smoothstep(0.0, 0.06, v_wet);
	ALBEDO = mix(alb, alb * vec3(0.42, 0.78, 0.86), 1.0 - left * left);
	ALPHA = clamp(left * mix(1.0, 0.94, under), 0.0, 1.0);
	ROUGHNESS = mix(mix(roughness_base, 0.12, v_mask.y), 1.0, under);
	SPECULAR = mix(0.5, 0.0, under);
}
