shader_type spatial;
// [a2] The pool of warm light a working street lamp throws on the ground (planet/street_power.gd):
// one flat quad a lamp, all of a hex's lamps in one MultiMesh, added over the ground. It is the
// cheap half of a lamp's light (docs/PERFORMANCE.md, the lamp budget): the Compatibility renderer
// lights a mesh with 8 lights at most, so a street of real lights would drop most of them; the
// nearest few lamps also get a real light (StreetPower's omni pool).
//   power  0 dead .. 1 on (PowerFx: the stutter of a lamp coming back runs through it)
//   night  0 by day .. 1 at night (the pool is the lamp's light; the sun drowns it)
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform float power = 0.0;
uniform float night = 1.0;
uniform vec3 colour : source_color = vec3(1.0, 0.74, 0.44);
uniform float energy = 0.6;

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float a = pow(clamp(1.0 - r, 0.0, 1.0), 1.7) * mix(1.0, 0.75, smoothstep(0.0, 0.12, r) * (1.0 - smoothstep(0.12, 0.3, r)));
	ALBEDO = colour * a * energy * power * night;
}
