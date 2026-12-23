shader_type spatial;
// What is made of light in the sea under Rime's ice (story/visions/rime_heart.gd): the big drifting
// bells with their veils, the ribbons, the tiny ones like embers, and the warm water over the vents.
// The meshes are only grids; the shapes are made and moved here. A bell is 1 m in radius with
// its crown at the origin, scaled by its node.
//   UV = (across or round 0..1, along 0..1)   UV2 = (part, which one)
//   parts: 0 bell, 1 organs, 2 veils, 3 threads, 4 ribbon, 5 plume, 6 halo (which > 0: a drifting speck)
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, blend_premul_alpha;
#include "res://art/shaders/vision_noise.gdshaderinc"
uniform bool many = false;       // a MultiMesh: INSTANCE_CUSTOM = phase, brightness, seed, -
uniform float phase = 0.0;
uniform float base_y = 4000.0;
uniform float top = 46.0;
uniform float press = 0.0;       // how far the crown is flattened against the ice
uniform float power = 1.0;
uniform vec3 heart : source_color = vec3(1.0, 0.72, 0.42);
uniform vec3 skin : source_color = vec3(0.6, 0.82, 0.95);
varying vec3 wp;
varying vec3 wn;
varying vec3 lp;
varying vec3 kind;               // part, which, brightness

vec3 bell(float a, float u, float ph) {
	float p = sin(ph - u * 1.5);
	float th = u * 1.72;
	float waist = (u - 0.5) / 0.16;
	float r = sin(th) * (1.0 - 0.13 * exp(-waist * waist));
	float y = (cos(th) - 1.0) * 1.12;
	float u2 = u * u;
	r *= 1.0 + 0.17 * p * u2 + press * 0.1;
	y *= 1.0 - 0.1 * p * u - press * 0.24 * (1.0 - 0.6 * u2);
	float k = 0.5 + 0.5 * cos(a * 9.0);
	r *= 1.0 - 0.05 * k * u2 * u;
	y -= 0.17 * k * u2 * u2;
	r *= 1.0 + 0.03 * sin(a * 2.0 + ph * 0.4) * u;
	return vec3(cos(a) * r, y, sin(a) * r);
}

vec3 stream(vec3 p, float u, float ph, float id) {
	p.x += u * 0.34 * sin(u * 3.1 - ph * 0.55 + id * 0.5);
	p.z += u * 0.34 * cos(u * 2.6 - ph * 0.47 + id * 0.7);
	return p;
}

vec3 shape(float part, vec2 uv, float id, float ph) {
	float a = uv.x * 6.28318;
	float u = uv.y;
	if (part < 0.5) {
		return bell(a, u, ph);
	}
	if (part < 1.5) {
		float th = u * 3.14159;
		vec3 s = vec3(cos(a) * sin(th), cos(th), sin(a) * sin(th));
		if (id < 0.5) {
			return s * vec3(0.2, 0.27, 0.2) * (1.0 + 0.16 * cos(a * 5.0) * sin(th)) * (1.0 + 0.05 * sin(ph)) + vec3(0.0, -0.56 + 0.1 * press, 0.0);
		}
		float b = id * 0.7854;
		vec3 c = bell(b, 0.6, ph) * vec3(0.74, 1.0, 0.74) - vec3(0.0, 0.06, 0.0);
		return c + s * vec3(0.06, 0.13, 0.06);
	}
	if (part < 2.5) {
		float s = uv.x * 2.0 - 1.0;
		float b = id * 1.0472 + u * 1.3 + 0.35 * sin(ph * 0.3 + id);
		vec3 o = vec3(cos(b), 0.0, sin(b));
		vec3 t = vec3(-o.z, 0.0, o.x);
		float w = 0.4 * pow(max(sin(3.14159 * (0.1 + 0.88 * u)), 0.0), 0.7) * (1.0 - 0.45 * u);
		float ruff = sin(u * 26.0 - ph * 0.9 + id * 2.0 + s * 1.2) * 0.075 * s * s * (0.4 + u);
		vec3 p = o * (0.16 + 0.34 * u + ruff) + t * w * s;
		p.y += -0.7 - (2.3 + 0.5 * sin(id * 2.4)) * u + 0.06 * s * sin(u * 19.0 + id);
		return stream(p, u, ph, id * 0.4);
	}
	if (part < 3.5) {
		vec3 p = bell(id * 0.34907 + 0.17, 1.0, ph);
		p.xz *= 1.0 - 0.3 * u;
		p.y -= (2.2 + 1.3 * sin(id * 1.7)) * u;
		return stream(p, u, ph - 0.6, id * 0.3);
	}
	if (part < 4.5) {
		float s = uv.x * 2.0 - 1.0;
		float w = 0.5 * pow(max(sin(3.14159 * (0.03 + 0.94 * u)), 0.0), 0.55);
		float tw = 0.75 * sin(u * 5.0 - ph * 0.6) + 0.3;
		vec3 p = vec3((u - 0.5) * 7.0, 0.55 * sin(u * 7.0 - ph) * (0.4 + u), 0.6 * sin(u * 4.4 - ph * 0.7));
		p += vec3(0.0, cos(tw), sin(tw)) * w * s;
		p.z += 0.07 * sin(u * 42.0 - ph * 1.3) * s * s;
		return p;
	}
	return vec3(uv.x * 2.0 - 1.0, uv.y, 0.0);
}

// The Compatibility renderer shows unshaded colour as it is, the others brighten the dark end: this
// brings them to the same deep water.
vec3 grade(vec3 c) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return c;
#else
	return pow(max(c, vec3(0.0)), vec3(1.72)) * 0.6;
#endif
}

// The same for what is laid over it: only a little darker, and never redder.
vec3 grade_light(vec3 c) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return c;
#else
	return c * pow(max(dot(c, vec3(0.3, 0.5, 0.2)), 0.0) + 0.02, 0.35) * 1.15;
#endif
}

vec3 water(float h) {
	vec3 c = mix(vec3(0.38, 0.185, 0.07), vec3(0.085, 0.112, 0.135), smoothstep(0.0, 0.42, h));
	return mix(c, vec3(0.02, 0.1, 0.19), smoothstep(0.4, 0.95, h));
}

void vertex() {
	float ph = phase;
	float part = UV2.x;
	kind = vec3(part, UV2.y, 1.0);
	if (many) {
		ph = INSTANCE_CUSTOM.x;
		kind.z = INSTANCE_CUSTOM.y;
		if (part > 4.5) {
			kind.y = INSTANCE_CUSTOM.z;
		}
	}
	vec3 p = shape(part, UV, UV2.y, ph);
	vec3 n = vec3(0.0, 0.0, 1.0);
	if (part < 4.5) {
		float e = 0.012;
		float k = UV.y > 0.5 ? -e : e;
		n = cross(shape(part, UV + vec2(e, 0.0), UV2.y, ph) - p, shape(part, UV + vec2(0.0, k), UV2.y, ph) - p);
		n = dot(n, n) > 1e-14 ? normalize(n) : vec3(0.0, 1.0, 0.0);
	}
	lp = p;
	vec3 w = (MODEL_MATRIX * vec4(p, 1.0)).xyz;
	vec3 o = MODEL_MATRIX[3].xyz;
	if (part > 2.5 && part < 3.5) {
		// A thread keeps its width towards the eye.
		vec3 q = (MODEL_MATRIX * vec4(shape(part, UV + vec2(0.0, 0.03), UV2.y, ph), 1.0)).xyz;
		vec3 s = cross(q - w, w - CAMERA_POSITION_WORLD);
		w += s / max(length(s), 1e-4) * (UV.x - 0.5) * 0.035 * length(MODEL_MATRIX[1].xyz) * (1.0 - 0.7 * UV.y);
	} else if (part > 4.5) {
		// Plumes and halos turn to the eye.
		vec3 s = cross(vec3(0.0, 1.0, 0.0), CAMERA_POSITION_WORLD - o);
		s /= max(length(s), 1e-4);
		if (part < 5.5) {
			w = o + s * p.x * length(MODEL_MATRIX[0].xyz) * (0.12 + 0.88 * p.y) + vec3(0.0, p.y * length(MODEL_MATRIX[1].xyz), 0.0);
			w += s * sin(p.y * 5.0 - TIME * 0.35 + kind.y * 9.0) * p.y * 1.1;
		} else {
			vec3 up = normalize(cross(CAMERA_POSITION_WORLD - o, s));
			vec3 d = kind.y > 0.0 ? vec3(sin(TIME * 0.11 + kind.y * 40.0), sin(TIME * 0.07 + kind.y * 90.0), cos(TIME * 0.09 + kind.y * 60.0)) : vec3(0.0);
			w = o + d + (s * p.x + up * (p.y * 2.0 - 1.0)) * length(MODEL_MATRIX[0].xyz);
		}
	}
	wp = w;
	wn = mat3(MODEL_MATRIX) * n;
	wn /= max(length(wn), 1e-6);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD - wp;
	float dist = length(eye);
	vec3 v = eye / max(dist, 0.001);
	float h = clamp((wp.y - base_y) / top, 0.0, 1.0);
	float u = UV.y;
	vec3 c = vec3(0.0);
	float a = 0.0;
	if (kind.x > 5.5) {
		vec2 q = UV * 2.0 - 1.0;
		float d = clamp(1.0 - length(q), 0.0, 1.0);
		c = mix(vec3(1.0, 0.45, 0.15), vec3(1.0, 0.7, 0.38), d * d) * d * d * (0.34 + 0.6 * d * d * d) * kind.z;
	} else if (kind.x > 4.5) {
		float x = UV.x * 2.0 - 1.0;
		float t = TIME * 0.16;
		float n = vn2(vec2(x * 1.5 + kind.y * 17.0, u * 5.0 - t * 2.4)) * 0.6 + vn2(vec2(x * 3.2 - kind.y * 11.0, u * 13.0 - t * 5.0)) * 0.4;
		float w = 1.0 - x * x;
		float s = w * w * w * smoothstep(0.15, 0.85, n) * pow(max(1.0 - u, 0.0), 1.6) * smoothstep(0.0, 0.16, u);
		c = mix(vec3(1.0, 0.66, 0.32), vec3(0.8, 0.4, 0.17), smoothstep(0.0, 0.5, u)) * s * 1.0 * kind.z;
	} else {
		vec3 n = wn / max(length(wn), 1e-4);
		float f = clamp(1.0 - abs(dot(n, v)), 0.0, 1.0);
		vec3 low = vec3(1.0, 0.5, 0.2) * exp(-h * 2.6) * (0.62 - 0.38 * n.y * sign(dot(n, v)));
		vec3 lit = low * 2.4 + mix(vec3(0.1, 0.17, 0.24), vec3(0.22, 0.5, 0.72), h);
		vec3 to = lp - vec3(0.0, -0.56, 0.0);
		float inner = exp(-dot(to, to) * 1.9);
		if (kind.x < 0.5) {
			float ang = UV.x * 9.0;
			float rib = abs(fract(ang + 0.5) - 0.5);          // the nine canals from crown to lip
			float fine = abs(fract(ang * 3.0 + 0.35 * sin(u * 9.0) + 0.5) - 0.5);
			float ln = (1.0 - smoothstep(0.0, 0.06, rib)) * smoothstep(0.12, 0.3, u);
			ln += 0.35 * (1.0 - smoothstep(0.0, 0.16, fine)) * smoothstep(0.45, 0.75, u);
			float lip = smoothstep(0.93, 1.0, u);
			vec2 la = vec2(rib / 0.085, (u - 0.9) / 0.03);
			float lamp = exp(-dot(la, la));
			a = 0.07 + 0.62 * pow(f, 2.4) + 0.2 * lip;
			c = skin * lit * (a * 1.15 + ln * 0.12);
			c += heart * inner * (0.2 + 0.3 * f + 0.4 * ln) * power;
			c += mix(heart, skin, 0.35) * lamp * 1.1 * power;
			a *= 0.75;
		} else if (kind.x < 1.5) {
			float e = 1.0 - f;
			a = 0.5 * e;
			c = mix(heart * vec3(1.0, 0.62, 0.45), heart * vec3(1.05, 1.0, 0.9), e) * (0.25 + 1.0 * e * e) * (kind.y < 0.5 ? 1.25 : 0.7) * power;
		} else if (kind.x < 2.5) {
			float s = abs(UV.x * 2.0 - 1.0);
			float edge = smoothstep(0.72, 1.0, s);
			float fold = vn2(vec2(UV.x * 5.0 + kind.y * 3.0, u * 9.0));
			float fade = smoothstep(0.0, 0.08, u) * (1.0 - smoothstep(0.6, 1.0, u));
			a = (0.1 + 0.26 * f * f + 0.34 * edge + 0.2 * fold * fold) * fade;
			c = skin * lit * a * 1.35 + heart * exp(-u * 4.2) * (0.16 + 0.2 * fold) * fade * power;
			a *= 0.7;
		} else if (kind.x < 3.5) {
			float fade = 1.0 - smoothstep(0.25, 1.0, u);
			float bead = smoothstep(0.88, 1.0, sin(u * 60.0 + kind.y));
			a = 0.42 * fade;
			c = skin * lit * a + mix(heart, skin, u) * bead * fade * 0.28 * power;
		} else {
			float s = UV.x * 2.0 - 1.0;
			float fade = smoothstep(0.0, 0.1, u) * (1.0 - smoothstep(0.85, 1.0, u));
			float comb = 0.5 + 0.5 * sin(u * 210.0);
			float edge = smoothstep(0.75, 0.97, abs(s));
			float k = fract(u * 15.0) - 0.5;
			float dots = exp(-(k * k * 20.0 + s * s * 26.0));
			a = (0.17 + 0.4 * f * f + 0.34 * edge * (0.6 + 0.4 * comb)) * fade;
			c = skin * lit * a * 1.4 + heart * (dots * 0.8 + 0.16 * exp(-s * s * 5.0)) * fade * power;
			a *= 0.7;
		}
		if (many) {  // the tiny ones are mostly their own spark
			c = c * 0.3 + heart * inner * (kind.x < 1.5 ? 0.62 : 0.0);
		}
		c *= kind.z;
	}
	float clear = exp(-dist * (kind.x > 4.5 ? 0.009 : 0.0125));
	float near = many && kind.x < 4.5 ? smoothstep(6.0, 11.0, dist) : smoothstep(1.0, 5.0, dist);
	ALBEDO = (grade_light(c * clear) + grade(water(h)) * a * (1.0 - clear)) * near;
	ALPHA = clamp(a, 0.0, 1.0) * near;
}
