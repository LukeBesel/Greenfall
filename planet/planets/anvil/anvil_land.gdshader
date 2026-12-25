shader_type spatial;
// [anvil-ways] Brick, slate, sheet, iron and stone of the foundry land (AnvilOutskirts.mat). The plain
// textured materials it replaces drew every wall of every building in one even tone. This one knows the
// builder's vertex data (COLOR.g = shade at the foot, COLOR.b = one number per part) and which way is up:
//   - each brick wall, sheet, plank or stone has its own slightly different tone
//   - rain has run down the sides in thin streaks, soot sits at the foot
//   - ash and red dust lie on what faces up; on restored land lichen does
//   - crust that has only just set (crack > 0) is split by fine cracks, warm low down where the heat is left
// Pieces stand upright in their own frame, so the mesh's +Y is up wherever on the globe they are.
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D tex_diff : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_nor : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_arm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 dust : source_color = vec4(0.36, 0.23, 0.17, 1.0);
uniform vec4 moss : source_color = vec4(0.36, 0.42, 0.22, 1.0);
uniform float uv_scale = 0.5;
// true: the texture lies flat on each face, upright on walls and down the slope on roofs (courses run
// level round a chimney's eight sides). false: three-way projection, for round and lumpy things.
uniform bool flat_faces = false;
uniform bool turned = false;  // the texture a quarter round (ribs of a sheet upright, not lying)
uniform float part_var = 0.25;
uniform float streaks = 0.35;
uniform float foot_soot = 0.45;
uniform float dust_amt = 0.6;
uniform float moss_amt = 0.0;
uniform float metal = 0.0;
uniform float rough = 1.0;
uniform float crack = 0.0;       // 1: a net of fine cracks (AnvilOutskirts.mat "crust")
uniform float crack_glow = 0.0;  // how much of the fire still shows in them
uniform vec3 hot_col = vec3(1.0, 0.26, 0.04);

varying vec3 mp;
varying vec3 mn;
varying vec3 tw;

float h21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}

// Distance to the nearest cell edge: the cracks of a crust.
float seams(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			float d = length(g + vec2(h21(i + g), h21(i + g + 17.3)) - f);
			if (d < d1) { d2 = d1; d1 = d; } else if (d < d2) { d2 = d; }
		}
	}
	return d2 - d1;
}

void vertex() {
	mp = VERTEX;
	mn = NORMAL;
	if (flat_faces) {
		vec3 t = abs(NORMAL.y) > 0.985 ? vec3(1.0, 0.0, 0.0) : normalize(cross(vec3(0.0, 1.0, 0.0), NORMAL));
		TANGENT = t;
		BINORMAL = cross(NORMAL, t);
	} else {
		vec3 a = abs(NORMAL);
		TANGENT = normalize(vec3(0.0, 0.0, -1.0) * a.x + vec3(1.0, 0.0, 0.0) * (a.y + a.z));
		BINORMAL = normalize(vec3(0.0, 1.0, 0.0) * (a.x + a.z) + vec3(0.0, 0.0, -1.0) * a.y);
		tw = pow(a, vec3(4.0));
		tw /= dot(tw, vec3(1.0));
	}
}

void fragment() {
	vec3 n = normalize(mn);
	vec3 c;
	vec3 nm;
	vec3 arm;
	float along;  // metres sideways along the face, for the streaks
	if (flat_faces) {
		vec3 t = abs(n.y) > 0.985 ? vec3(1.0, 0.0, 0.0) : normalize(cross(vec3(0.0, 1.0, 0.0), n));
		vec3 b = cross(n, t);
		along = dot(mp, t);
		vec2 uv = vec2(along, -dot(mp, b)) * uv_scale + vec2(floor(COLOR.b * 7.0) * 0.137, 0.0);
		if (turned) {
			uv = uv.yx;
		}
		c = texture(tex_diff, uv).rgb;
		nm = texture(tex_nor, uv).rgb;
		if (turned) {
			nm.xy = vec2(1.0 - nm.y, 1.0 - nm.x);
		}
		arm = texture(tex_arm, uv).rgb;
	} else {
		vec3 q = mp * vec3(1.0, -1.0, 1.0) * uv_scale;
		vec2 ux = q.zy * vec2(-1.0, 1.0);
		vec2 uy = q.xz;
		vec2 uz = q.xy;
		along = mp.x + mp.z;
		c = texture(tex_diff, ux).rgb * tw.x + texture(tex_diff, uy).rgb * tw.y + texture(tex_diff, uz).rgb * tw.z;
		nm = texture(tex_nor, ux).rgb * tw.x + texture(tex_nor, uy).rgb * tw.y + texture(tex_nor, uz).rgb * tw.z;
		arm = texture(tex_arm, ux).rgb * tw.x + texture(tex_arm, uy).rgb * tw.y + texture(tex_arm, uz).rgb * tw.z;
	}
	c *= tint.rgb;
	// One tone per part: lighter or darker, a little warmer or colder.
	float s = COLOR.b - 0.5;
	c *= 1.0 + s * part_var * 2.0;
	c = mix(c, c * vec3(1.08, 0.98, 0.9), clamp(s * 2.0, 0.0, 1.0) * part_var);
	c = mix(c, vec3(dot(c, vec3(0.33))), clamp(-s * 2.0, 0.0, 1.0) * part_var * 1.4);
	float side = 1.0 - smoothstep(0.35, 0.8, abs(n.y));
	// Rain: thin, in some places only, longer here and shorter there.
	float broad = vnoise(vec2(along * 0.5, mp.y * 0.33) + COLOR.b * 9.0);
	float run = vnoise(vec2(along * 13.0, mp.y * 0.45)) * 0.55 + vnoise(vec2(along * 31.0, mp.y * 1.1)) * 0.45;
	c *= 1.0 - streaks * side * smoothstep(0.35, 0.95, run) * smoothstep(0.3, 0.75, broad);
	c *= 1.0 - streaks * 0.5 * broad;
	c *= mix(1.0 - foot_soot, 1.0, smoothstep(-0.1, 1.5, mp.y + broad * 0.7));
	// What has settled on top: soft, with the texture's own grain showing through.
	float grain = dot(c, vec3(1.2)) + vnoise(mp.xz * 1.7) * 0.7;
	float top = smoothstep(0.35, 0.95, n.y) * smoothstep(0.25, 0.85, grain);
	c = mix(c, dust.rgb * (0.75 + 0.4 * vnoise(mp.xz * 9.0)), top * dust_amt);
	float damp = max(smoothstep(0.2, 0.9, n.y), side * (1.0 - smoothstep(0.0, 1.1, mp.y)) * 0.7);
	float spots = smoothstep(0.42, 0.8, vnoise(mp.xz * 1.3 + mp.y * 0.6) * 0.6 + vnoise(mp.xz * 6.0 + mp.y * 5.0) * 0.4);
	c = mix(c, moss.rgb * (0.7 + 0.5 * vnoise(mp.xz * 13.0 + mp.y * 11.0)), damp * spots * moss_amt);
	if (crack > 0.0 && VERTEX.z > -60.0) {
		// Plan view on what lies, the wall's own measure on what stands. Thinner than a pixel far off, so they
		// fade, and from 60 m on the graphics card skips them.
		vec2 at = abs(n.y) > 0.6 ? mp.xz : vec2(along, mp.y);
		at += vec2(vnoise(at * 2.3), vnoise(at * 2.3 + 9.0)) * 0.45;
		float line = (1.0 - smoothstep(0.02, 0.09, seams(at * 1.5))) * crack * (1.0 - smoothstep(22.0, 60.0, -VERTEX.z));
		c *= 1.0 - 0.75 * line;
		float left = smoothstep(0.35, 0.75, vnoise(at * 0.55 + 4.0)) * (1.0 - smoothstep(0.2, 1.9, mp.y));
		EMISSION = hot_col * line * left * crack_glow;
	}
	ALBEDO = c;
	NORMAL_MAP = nm;
	AO = arm.r * mix(0.6, 1.0, COLOR.g);
	AO_LIGHT_AFFECT = 0.35;
	ROUGHNESS = clamp(arm.g * rough + 0.25 * top * dust_amt, 0.3, 1.0);
	METALLIC = arm.b * metal * (1.0 - top * dust_amt);
}
