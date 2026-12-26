extends GutTest
## No robot ever stands in a square (Lucas, 26 Dec 2026: "I also saw in some animation or something the square
## around all the bots again"). A flat card on a robot, its light on the ground or its contact shade, is clear at
## its rim: by its alpha, so neither thick air nor a picture with a clear background can show the card itself.
## tools/bot_square.gd looks at the drawn picture.

const LOOKS := ["salvage", "restored", "modern", "hover"]


## What is wrong with a card, or "".
static func fault(m: MeshInstance3D) -> String:
	var mat := m.material_override as BaseMaterial3D
	if mat == null:
		return "" if m.material_override is ShaderMaterial else "no material"
	if mat.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
		return "solid"
	var tex := mat.albedo_texture as GradientTexture2D
	if tex == null:
		return "no fading picture"
	if mat.blend_mode == BaseMaterial3D.BLEND_MODE_ADD and not mat.disable_fog:
		return "thick air lights it"
	# (Without a window the picture itself is never made: its recipe is read.)
	if tex.fill != GradientTexture2D.FILL_RADIAL or tex.fill_from.distance_to(Vector2(0.5, 0.5)) > 0.01 or tex.fill_from.distance_to(tex.fill_to) > 0.51:
		return "it does not fade out within the card"
	if tex.gradient.sample(1.0).a * mat.albedo_color.a > 0.03:
		return "its rim is not clear (%.2f)" % tex.gradient.sample(1.0).a
	return ""


func test_no_card_shows_its_square() -> void:
	var seen := 0
	for t: Dictionary in Economy.robot_cfg["types"]:
		for look: String in LOOKS:
			var v := RobotVisual.new()
			add_child(v)
			v.build(str(t["id"]), look)
			for m: MeshInstance3D in v.find_children("*", "MeshInstance3D", true, false):
				if m.mesh is PlaneMesh:  # QuadMesh is one too
					seen += 1
					assert_eq(fault(m), "", "%s %s %s" % [t["id"], look, m.name])
			v.free()
	assert_gt(seen, 50, "the cards are there to be looked at")


func test_a_light_that_fades_to_black_is_found() -> void:
	var g := Gradient.new()
	g.set_color(0, Color.WHITE)
	g.set_color(1, Color.BLACK)
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.disable_fog = true
	mat.albedo_texture = tex
	var m := MeshInstance3D.new()
	m.mesh = PlaneMesh.new()
	m.material_override = mat
	assert_ne(fault(m), "")
	m.free()


## Lucas, 26 Dec 2026: "The robots can and should have glow under them."
func test_every_robot_has_its_glow() -> void:
	for t: Dictionary in Economy.robot_cfg["types"]:
		for look: String in LOOKS:
			var v := RobotVisual.new()
			add_child(v)
			v.build(str(t["id"]), look)
			var light := 0.0
			for m: MeshInstance3D in v.find_children("*", "MeshInstance3D", true, false):
				var mat := m.material_override as BaseMaterial3D
				if m.mesh is PlaneMesh and mat != null and m.name != "contact":
					var tex := mat.albedo_texture as GradientTexture2D
					light = maxf(light, mat.albedo_color.v * mat.albedo_color.a * tex.gradient.sample(0.0).a * minf((m.mesh as PlaneMesh).size.x * m.scale.x, 1.0))
			assert_gt(light, 0.4, "%s %s" % [t["id"], look])
			v.free()
