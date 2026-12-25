// Metres from the camera to Lumi while it follows him (plants/flora_kit.gd sets it): what a post covers
// in the middle of the picture dissolves, as a tree's crown does (plants/flora.gdshader). 0 = off.
global uniform float lumi_sight;

bool hides_lumi(vec3 at, vec2 px) {
	if (lumi_sight <= 0.0) {
		return false;
	}
	float side = length(at.xy) / max(-at.z, 0.01);
	float whole = max(smoothstep(0.13, 0.24, side), smoothstep(lumi_sight - 1.6, lumi_sight - 0.8, -at.z));
	whole = min(whole, smoothstep(0.8, 1.7, -at.z));  // right at the camera a bough fills the picture
	return whole < fract(52.9829189 * fract(dot(px, vec2(0.06711056, 0.00583715))));
}
