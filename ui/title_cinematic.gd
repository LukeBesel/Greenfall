class_name TitleCinematic
extends Node
## [pod2] The title screen's slow cinematic behind the menu (owner): the camera starts high over the
## junk-covered district with the crash site (the smoking, sparking pod) beyond, glides down to
## Lumi and Juno, and stays while Lumi cleans nearby piece by piece (beam, the piece lifts and
## vanishes, a little hop). Then it rises again and the loop starts over; cleaned pieces quietly
## come back while the camera is high.
## Lumi and Juno are in the right half of the picture for the whole loop, clear of the menu, and
## the title opens on the close view (OPEN_AT), so they are the first thing a player sees.
## main_menu.gd builds the district; this adds the crash site, Juno and the cleaning, and drives
## the camera and Lumi. Low preset: fewer pieces. Dev: --title-t=SECONDS starts the loop at a time,
## --title-hold keeps the camera there (screenshots).

const LOOP: float = 72.0
const POD_AT := Vector3(-8.5, 0.0, 10.0)
const CLEAN_AT := 21.5
const CLOSE := 27.0
## Where a fresh title screen joins the loop: close in, Lumi looking at the player.
const OPEN_AT := 14.0
## Lumi's middle, and how far right of (x) and above (y) the picture's centre he sits, as the
## tangent of the angle: the same place on a 16:9 and a 16:10 screen, give or take a little.
const LUMI_AT := Vector3(0.0, 0.95, 0.0)
const FRAME := Vector2(0.29, -0.08)
const FACE := -0.5
## [seconds, camera position]. The gaze follows from FRAME.
const SHOT := [
	[0.0, Vector3(6.2, 8.8, -9.0)],
	[5.0, Vector3(5.6, 6.8, -8.4)],
	[10.0, Vector3(4.2, 3.7, -6.8)],
	[14.0, Vector3(3.2, 2.2, -5.5)],
	[CLOSE, Vector3(2.6, 1.8, -4.9)],
	[43.0, Vector3(2.1, 1.65, -5.0)],
	[56.0, Vector3(2.8, 1.8, -5.1)],
	[63.0, Vector3(4.8, 5.4, -7.4)],
	[68.0, Vector3(6.0, 8.2, -8.8)],
]

var menu: Node3D
var cam: Camera3D
var pivot: Node3D
var model: PatchModel
var juno: GlimBot
var built := false  # setup() is done; on a first launch the title already runs meanwhile

var _t: float = 0.0
var _site: CrashSite
var _pieces: Array[Dictionary] = []
var _target: int = -1
var _beam_k: float = 0.0
var _hop: float = 0.0
var _home := Vector3.ZERO


func setup(menu_: Node3D, cam_: Camera3D, pivot_: Node3D, model_: PatchModel) -> void:
	menu = menu_
	cam = cam_
	pivot = pivot_
	model = model_
	_t = DevHooks.get_f("title-t", CLOSE if Settings.reduced_motion else OPEN_AT)
	# The crash site, damaged (smoke, sparks), its door open toward the clearing.
	var pod: Node3D = EscapePod.build()
	await BuildBudget.pause("title pod")
	_site = CrashSite.attach(menu, pod, POD_AT, -2.3)
	_site.set_stage(0)
	EscapePod.set_open(pod, true, CrashSite.LEAN.x)
	await BuildBudget.pause("title crash site")
	# Pieces for Lumi to clean, in a loose ring round the clearing.
	var ids: Array[String] = ["can_rusted", "plastic_bottle_gallon", "trashbag", "cardboard_box_01", "old_tyre", "can_rusted", "plastic_bottle_gallon"]
	var n: int = 4 if Settings.quality <= 0 else ids.size()
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i: int in n:
		if not AssetLib.has_model(ids[i]):
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = AssetLib.model_mesh(ids[i])
		# Start on the camera side so we meet Lumi face-on before the sweep.
		var a: float = 0.95 - 1.35 * float(i) / maxf(n - 1, 1) + rng.randf_range(-0.1, 0.1)
		var r: float = rng.randf_range(1.4, 2.2)
		var lie: bool = rng.randf() < 0.5 and ids[i] != "old_tyre"
		mi.position = Vector3(sin(a) * r, 0.03 if lie else 0.0, -cos(a) * r)
		mi.rotation = Vector3(PI * 0.5 if lie else 0.0, rng.randf() * TAU, 0.0)
		menu.add_child(mi)
		_pieces.append({"node": mi, "home": mi.transform, "gone": false})
	_home = pivot.position
	pivot.position.y = _home.y + 0.32
	pivot.rotation.y = FACE
	await BuildBudget.pause("title Juno")
	# Juno at Lumi's shoulder, following him as in play.
	juno = GlimBot.new()
	juno.target = pivot
	juno.set_meta("display_model", true)
	menu.add_child(juno)
	juno.set_light(2.5, 0.5)
	juno.snap_to_target()
	built = true
	step(0.0)


## A periodic spline in shot seconds. The position keeps its velocity across every key, including
## the climb into the first frame; the gaze holds Lumi at FRAME, always level.
static func camera_pose(time_s: float, reduced: bool = false) -> Transform3D:
	var t := CLOSE if reduced else fposmod(time_s, LOOP)
	var n := SHOT.size()
	var i := 0
	while i + 1 < n and t >= float(SHOT[i + 1][0]):
		i += 1
	var prev: Array = SHOT[posmod(i - 1, n)]
	var a: Array = SHOT[i]
	var b: Array = SHOT[(i + 1) % n]
	var following: Array = SHOT[(i + 2) % n]
	var start := float(a[0])
	var before := float(prev[0]) - start - (LOOP if i == 0 else 0.0)
	var span := float(b[0]) - start + (LOOP if i + 1 >= n else 0.0)
	var after := float(following[0]) - start + (LOOP if i + 2 >= n else 0.0)
	var pos := (a[1] as Vector3).cubic_interpolate_in_time(b[1], prev[1], following[1], (t - start) / span, span, before, after)
	var to_lumi := Transform3D(Basis.IDENTITY, pos).looking_at(LUMI_AT, Vector3.UP).basis
	return Transform3D(Basis.IDENTITY, pos).looking_at(pos + to_lumi * Vector3(-FRAME.x, -FRAME.y, -1.0), Vector3.UP)


func step(delta: float) -> void:
	# The loader warms this scene under cover. Start the pass when it
	# actually becomes visible, even on slower machines.
	var dt := 0.0 if Loader.busy() else minf(delta, 0.1)
	if not DevHooks.has("title-hold"):
		_t = fposmod(_t + dt, LOOP)
	cam.transform = camera_pose(_t, Settings.reduced_motion)
	cam.h_offset = 0.0
	juno.aim_lens(cam.global_position if _t < CLEAN_AT or _t > 57.0 else null)
	if dt > 0.0:
		_clean(dt)


## Lumi's little cleaning loop: float to a piece, beam it up, hop, next. Pieces respawn while the
## camera is high (start of the loop).
func _clean(delta: float) -> void:
	if _t < 2.0:
		for p: Dictionary in _pieces:
			if p["gone"]:
				p["gone"] = false
				var n: Node3D = p["node"]
				n.transform = p["home"]
				n.visible = true
	_hop = maxf(0.0, _hop - delta * 2.5)
	var bob: float = 0.0 if Settings.reduced_motion else sin(_t * 1.3) * 0.06 + sin(_hop * PI) * 0.18
	if _t < (4.0 if Settings.reduced_motion else CLEAN_AT):
		# Let the camera find Lumi before the first pickup.
		pivot.position = pivot.position.lerp(_home + Vector3(0, 0.32 + bob, 0), minf(1.0, delta * 1.5))
		pivot.rotation.y = lerp_angle(pivot.rotation.y, FACE, minf(1.0, delta * 1.5))
		model.look_toward(cam.global_position)
		model.beam_at(null)
		return
	if _target < 0:
		for i: int in _pieces.size():
			if not _pieces[i]["gone"]:
				_target = i
				_beam_k = 0.0
				break
	if _target < 0:
		# All clean: drift home, happy.
		pivot.position = pivot.position.lerp(_home + Vector3(0, 0.32 + bob, 0), minf(1.0, delta * 1.5))
		pivot.rotation.y = lerp_angle(pivot.rotation.y, FACE, minf(1.0, delta * 1.5))
		model.beam_at(null)
		model.look_toward(cam.global_position if _t < 57.0 else null)
		return
	var p: Dictionary = _pieces[_target]
	var node: Node3D = p["node"]
	var home: Transform3D = p["home"]
	var spot: Vector3 = home.origin * 0.55  # hover between the clearing and the piece
	pivot.position = pivot.position.lerp(Vector3(spot.x, 0.32 + bob, spot.z), minf(1.0, delta * 1.2))
	var flat := Vector3(home.origin.x - pivot.position.x, 0, home.origin.z - pivot.position.z)
	if flat.length() > 0.05:
		pivot.rotation.y = lerp_angle(pivot.rotation.y, atan2(-flat.x, -flat.z), minf(1.0, delta * 3.0))
	model.look_toward(node.global_position)
	if pivot.position.distance_to(Vector3(spot.x, pivot.position.y, spot.z)) < 0.15:
		_beam_k += delta / 2.2
		model.beam_at(node.global_position)
		var to: Vector3 = model.claw_point()
		node.global_position = home.origin.lerp(to, smoothstep(0.15, 1.0, _beam_k)) + Vector3(0, sin(_beam_k * PI) * 0.25, 0)
		node.scale = Vector3.ONE * clampf(1.0 - smoothstep(0.55, 1.0, _beam_k), 0.01, 1.0)
		if _beam_k >= 1.0:
			node.visible = false
			p["gone"] = true
			_target = -1
			_hop = 1.0
			model.beam_at(null)
			model.hopper_pulse(0.9)
			if not Settings.reduced_motion:
				model.flash()
	else:
		model.beam_at(null)
