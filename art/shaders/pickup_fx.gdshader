shader_type spatial;
// One additive surface from player/pickup_fx.gd. UV2.x selects the effect.
// 0 = soft sprite, 1 = lock-on ring (UV2.y is spin), 2 = claw beam
// (UV2.y is the glint position along the beam, -1 hides it).
// Vertex colour supplies the design's light colour and strength.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

float aa(float d, float w) {
	float f = max(fwidth(d), 0.0001);
	return clamp(0.5 - (d - w) / f, 0.0, 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float k;
	float hot;
	if (UV2.x > 1.5) {
		// The inner filament needs a pixel of coverage even at the
		// widest camera setting. The outer light stays in world units.
		float width = clamp(fwidth(p.y) * 0.60, 0.062, 0.48);
		float line = 1.0 - smoothstep(0.0, width * 1.5, abs(p.y));
		float glint = 1.0 - smoothstep(0.0, 0.10, abs(UV.x - UV2.y));
		float glow = exp(-p.y * p.y * 6.0);
		hot = line * (0.36 + 0.64 * glint);
		k = 0.21 * glow + 0.32 * glow * glow * glow * glow + line * 0.51 + glint * glow * 0.46;
	} else if (UV2.x < 0.5) {
		float r = length(p);
		hot = smoothstep(0.42, 0.0, r);
		k = exp(-r * r * 5.0) * 0.55 + hot;
	} else {
		float a = UV2.y;
		vec2 q = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * p;
		float r = length(q);
		float ang = atan(q.y, q.x) / 6.2831853 + 0.5;
		// [fx] One thin ring with four small gaps (it was brackets, a dashed inner ring, ticks and a dot).
		float ring = aa(abs(r - 0.84), 0.035) * step(0.06, fract(ang * 4.0 + 0.03));
		float halo = exp(-(r - 0.84) * (r - 0.84) * 60.0) * 0.18;
		k = ring + halo;
		hot = 0.0;
	}
	ALBEDO = mix(COLOR.rgb, vec3(1.0), clamp(hot, 0.0, 1.0) * 0.7) * 1.4;
	ALPHA = clamp(COLOR.a * k, 0.0, 1.0);
}
