shader_type spatial;
// The soft part of the great snails in Ochre's vision "The first roads": the foot that glides, the
// head, the eyes on their stalks. Asleep it is all drawn into the shell.
//   COLOR = its colour (sRGB)
//   UV.x = how far up an eye stalk (0 on the body), UV2 = where that stalk begins (y, z)
render_mode diffuse_burley, specular_schlick_ggx, cull_back;
#include "res://art/shaders/vision_noise.gdshaderinc"

uniform float now = 0.0;
uniform float pull = 0.0;          // 0 out and about, 1 asleep in its shell
uniform float phase = 0.0;
uniform vec3 door = vec3(0.0, 1.9, 0.6);  // inside the shell

varying vec3 op;

void vertex() {
	vec3 p = VERTEX;
	op = p;
	float side = sign(p.x);
	float stalk = UV.x;
	float along = p.z;
	// The muscles of the foot run forward along its edge.
	float low = 1.0 - smoothstep(0.05, 0.55, p.y);
	p.x += side * 0.06 * low * smoothstep(0.2, 0.6, abs(p.x)) * sin(along * 3.0 - now * 2.4 + phase);
	// It looks about.
	float head = smoothstep(2.2, 4.4, along);
	p.y += head * 0.09 * sin(now * 0.8 + phase);
	p.x += head * 0.17 * sin(now * 0.43 + phase * 1.3);
	p.x += stalk * stalk * 0.26 * sin(now * 0.9 + phase + side * 0.8);
	p.z += stalk * stalk * 0.2 * sin(now * 0.67 + phase * 1.7 + side * 1.9);
	// To sleep: first the eyes go down, then the rest goes in.
	if (stalk > 0.001) {
		p = mix(p, vec3(side * 0.2, UV2.x, UV2.y), smoothstep(0.0, 0.4, pull) * 0.92);
	}
	p = mix(p, door, smoothstep(0.25, 1.0, pull) * 0.97);
	VERTEX = p;
}

void fragment() {
	float grain = vn3(op * 5.0) * 0.6 + vn3(op * 13.0) * 0.4;
	vec3 c = pow(COLOR.rgb, vec3(2.2)) * (0.62 + 0.72 * grain);
	ALBEDO = c;
	ROUGHNESS = 0.34 + 0.25 * grain;  // wet
	SPECULAR = 0.55;
	EMISSION = c * 0.55 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
}
