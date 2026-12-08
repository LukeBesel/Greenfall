class_name Rainfall
extends Node3D
## Rain comes back to Verdance. The dusty planet has no rain: a shower needs a thick cloud deck
## AND clear air where Lumi stands, so it falls on the land that has been cleaned (and, late in
## the game, anywhere). Light, straight, quiet rain round the camera, the sun a little dimmer and
## the far land a little softer while it lasts. Nothing is saved: the cloud cover is (SkyDirector).
##
## One call from OrbitLayers: Rainfall.attach(world, sky). Renders and tests: --rain=0..1 holds
## the amount, --no-rain turns it off.

## Cards of streaks, not single drops (see _streak_mesh).
const DROPS: int = 150
const BOX := Vector3(16.0, 9.0, 16.0)  # half extents round the camera, y = up
const FALL_MPS: float = 15.0
const ALPHA: float = 0.5

var sky: SkyDirector
## 0 dry .. 1 a steady shower. Eased: a shower builds and thins over about 20 s.
var amount: float = 0.0
var drops: CPUParticles3D
var _mat: StandardMaterial3D
var _held: bool = false


static func attach(world: Node, p_sky: SkyDirector) -> Rainfall:
	if DevHooks.has("no-rain"):
		return null
	var r := Rainfall.new()
	r.name = "Rainfall"
	r.sky = p_sky
	world.add_child(r)
	if DevHooks.has("rain"):
		r._held = true
		r.amount = clampf(DevHooks.get_f("rain", 1.0), 0.0, 1.0)
	r._build()
	return r


## How hard it should rain for a cloud cover and haze (both 0..1): nothing under a thin deck or in
## dusty air, a full shower under cover 0.8 in clear air.
static func wanted(clouds: float, haze: float) -> float:
	return smoothstep(0.6, 0.8, clouds) * (1.0 - smoothstep(0.4, 0.7, haze))


func _process(delta: float) -> void:
	if sky == null or drops == null:
		return
	if not _held:
		amount = move_toward(amount, wanted(sky.clouds, sky.haze), delta * 0.05)
	sky.rain = amount
	var in_play: bool = sky.fog_scale >= 1.0 and not (sky.space_fn.is_valid() and bool(sky.space_fn.call()))
	drops.visible = in_play
	drops.emitting = in_play and amount > 0.03
	if not in_play or not sky.eye_fn.is_valid():
		return
	var e: Vector3 = sky.eye_fn.call()
	drops.global_transform = Transform3D(SphereGrid.frame(e), e + e.normalized() * 2.0)
	# Lit by the sky it falls from: pale by day, a dim blue at night.
	var c: Color = Color(0.86, 0.9, 0.95).lerp(Color(0.4, 0.47, 0.62), 1.0 - sky.daylight)
	_mat.albedo_color = Color(c.r, c.g, c.b, ALPHA * amount)


func _build() -> void:
	drops = CPUParticles3D.new()
	drops.name = "Drops"
	drops.amount = DROPS
	drops.lifetime = BOX.y * 2.0 / FALL_MPS
	drops.preprocess = drops.lifetime
	drops.local_coords = false
	drops.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	drops.emission_box_extents = Vector3(BOX.x, 0.5, BOX.z)
	drops.direction = Vector3(0.06, -1.0, 0.02)  # nearly straight down: calm rain, no gale
	drops.spread = 1.5
	drops.initial_velocity_min = FALL_MPS * 0.9
	drops.initial_velocity_max = FALL_MPS * 1.1
	drops.gravity = Vector3.ZERO
	drops.mesh = _streak_mesh()
	drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	drops.emitting = false
	add_child(drops)
	drops.position = Vector3(0, BOX.y, 0)


## A card of fine streaks that faces the camera. Single thin blades were tried first: at any
## distance they fell under a pixel and vanished, and the few near the lens drew as white sticks.
func _streak_mesh() -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(2.6, 4.2)
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	_mat.billboard_keep_scale = true
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat.albedo_texture = _streak_texture()
	_mat.albedo_color = Color(0.86, 0.9, 0.95, 0.0)
	q.material = _mat
	return q


## Fine vertical streaks of mixed length and strength, fading at both ends, on clear.
static func _streak_texture() -> ImageTexture:
	var w: int = 128
	var h: int = 256
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	for i: int in 16:
		var x: int = rng.randi_range(6, w - 7)
		var len: int = rng.randi_range(28, 70)
		var y0: int = rng.randi_range(8, h - len - 8)
		var k: float = rng.randf_range(0.35, 1.0)
		for y: int in len:
			var t: float = float(y) / len
			var a: float = k * sin(t * PI)
			img.set_pixel(x, y0 + y, Color(1, 1, 1, maxf(a, img.get_pixel(x, y0 + y).a)))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
