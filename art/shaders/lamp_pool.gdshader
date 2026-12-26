shader_type spatial;
// [a2] The pool of warm light a working street lamp throws on the ground (planet/street_power.gd):
// one flat quad a lamp, all of a hex's lamps in one MultiMesh, added over the ground. It is the
// cheap half of a lamp's light (docs/PERFORMANCE.md, the lamp budget): the Compatibility renderer
// lights a mesh with 8 lights at most, so a street of real lights would drop most of them; the
// nearest few lamps also get a real light (StreetPower's omni pool).
//   power  0 dead .. 1 on (PowerFx: the stutter of a lamp coming back runs through it)
//   night  0 by day .. 1 at night (the wet paving catches the lantern from dusk)
render_mode unshaded, blend_add, fog_disabled, depth_draw_never, cull_disabled, shadows_disabled;

uniform float power = 0.0;
uniform float night = 1.0;
uniform vec3 colour : source_color = vec3(1.0, 0.74, 0.44);
uniform float energy = 0.6;

varying vec2 viewer;
varying float grazing;

void vertex() {
	// Use the eye relative to the foot of this post, projected onto the site's
	// own pavement. A fixed world XZ direction would flip on the far side of the globe.
	vec3 eye = normalize(CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz);
	vec2 direction = vec2(dot(eye, normalize(MODEL_MATRIX[0].xyz)), dot(eye, normalize(MODEL_MATRIX[2].xyz)));
	float reach = length(direction);
	viewer = direction / max(reach, 0.0001);
	grazing = smoothstep(0.35, 0.91, reach);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float along = dot(p, viewer);
	float side = dot(p, vec2(-viewer.y, viewer.x));
	float falloff = max(0.0, 1.0 - dot(p, p));
	float spill = falloff * falloff * falloff * 0.22;
	// The warm reflection broadens toward the viewer. Keep a soft shoulder
	// so seams, shadows and the edge of the pavement still read through it.
	float streak = smoothstep(-0.42, 0.33, along) * (1.0 - smoothstep(0.33, 1.0, along));
	float width = 0.056 + 0.074 * max(along, 0.0);
	float wet = 1.0 / (1.0 + (side * side) / (width * width));
	float shine = streak * grazing * wet * (0.45 + 0.65 * wet) * falloff;
	ALBEDO = colour * energy * power * night * (spill + shine);
}
