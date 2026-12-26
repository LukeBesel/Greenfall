class_name OchreEvenings
extends EveningAct
## How four of Ochre's bases celebrate once half of their land is clean ("act" in
## data/planets/ochre/evenings.json): Bench Cut flies kites, Mirror Field dances under a ball of broken
## mirrors, the truck stop shows a film on a bedsheet, Slag Dunes plays music on slag glass.
## Where, when and how often is the shared code's (story/town_evenings.gd, docs/EVENINGS.md).
##
## No lamps: what shines is painted bright. Small parts are merged into one mesh, only what moves by
## itself has its own. Reduced motion keeps everything in its place.

const Clockwork := preload("res://planet/planets/ochre/closing_time.gd")
const Props := preload("res://story/town_evening_props.gd")
const BACK_Z: float = Props.BACK_Z

# Kites: the wind blows to -z, away from the pad.
const RISE: float = 0.95                          # how steeply a line goes up (rad): over the rack behind them
const SPOOL := Vector3(0.0, 0.72, 1.0)            # where Lumi's own is tied

# The mirror ball.
const BALL_AT := Vector3(0.0, 2.3, BACK_Z)
const BEAM_Y: float = 3.02
const SUN_AT := Vector3(-2.5, 0.0, 1.9)           # the mirror that sends the light to the ball
const SILVER: Array[Color] = [Color(0.86, 0.89, 0.9), Color(0.72, 0.8, 0.86), Color(0.92, 0.86, 0.7), Color(0.8, 0.82, 0.83), Color(0.88, 0.72, 0.62)]
const FOIL: Array[String] = ["#d9dde0", "#e6d3a0", "#b9d2dc", "#e0b8a4"]
const SPOT_TINTS: Array[Color] = [Color(1.0, 0.93, 0.72), Color(1.0, 0.72, 0.36), Color(0.62, 0.9, 1.0), Color(1.0, 0.62, 0.6), Color(0.72, 1.0, 0.8)]

# The film.
const SHEET := Rect2(-2.2, 0.95, 4.4, 2.3)
const PROJECTOR := Vector3(0.0, 0.0, 2.0)
const TRUCK_BED := Vector3(-0.28, 0.72, 0.02)     # where the lizard ends up, on the truck

# The band: glass bars on a beam, low to high, and what they play: [beat, bar].
const BARS: Array[int] = [-5, -3, 0, 2, 4, 7, 9, 12]  # semitones from C, the tine's own tone
const BEAT_S: float = 0.34
const SONG: Array = [[0.0, 2], [1.0, 4], [2.0, 5], [3.0, 4], [4.0, 2], [5.0, 3], [6.0, 4], [8.0, 4], [9.0, 5], [10.0, 7],
	[11.0, 5], [12.0, 4], [13.0, 3], [14.0, 1], [16.0, 5], [16.5, 4], [17.0, 3], [18.0, 0], [19.0, 1], [20.0, 2], [20.0, 4], [20.0, 5]]
const GLASS: Array[Color] = [Color(0.2, 0.42, 0.24), Color(0.16, 0.46, 0.4), Color(0.18, 0.44, 0.56), Color(0.26, 0.36, 0.62),
	Color(0.44, 0.3, 0.58), Color(0.62, 0.28, 0.42), Color(0.74, 0.38, 0.2), Color(0.82, 0.62, 0.22)]

static var _hum: AudioStreamWAV

var _clock: float = 0.0
var _own_kite: Node3D
var _dish: Node3D
var _spots: Array[Node3D] = []
var _spot_mat: StandardMaterial3D
var _film: Node3D
var _reel: Node3D
var _beam: Node3D
var _heard: float = -1.0                          # how far into the song they are
var _ring := PackedFloat32Array()                 # each bar's swing, 1 when it is hit
var _nod := PackedFloat32Array()                  # each player's nod
var _players: Array[AudioStreamPlayer3D] = []


func kind() -> String:
	return str(def.get("act", ""))


func _colors() -> Array:
	return TownEvenings.cfg(eve.planet)["flags"]


# --- What the shared code asks -------------------------------------------------------------------

func trace(caption: String, colors: Array, robots: int) -> Node3D:
	var n := Node3D.new()
	n.name = "Trace"
	var p: Array = []
	var post := Vector3(Props.HALF_W + 0.05, 1.3, BACK_Z + 0.35)
	var pic := Props.frame(p, post, caption, colors, robots)
	match kind():
		"kites":
			_kite_rack(n, p, colors)
		"mirrors":
			_gallows(n, p)
		"film":
			_screen(n, p)
		"band":
			_chimes(n, p)
	var solid := Props._merged(p)
	solid.name = "Stand"
	n.add_child(solid)
	n.add_child(pic)
	EggProps.collider(n, Vector3(1.1, 2.0, 0.3), Vector3(post.x, 1.0, post.z))
	_dusk = Clockwork.new()
	_dusk.build(kind())
	if TownEvenings.peek(eve.hub_index).get("done", false):
		_dusk.show_at(7.0, true)  # Continue with the finished sign, even without a party
	n.add_child(_dusk)
	return n


func in_trace(at: Vector2) -> bool:
	return absf(at.y - BACK_Z) < 1.4 and absf(at.x) < Props.HALF_W + 1.6


func party() -> Node3D:
	var n := Node3D.new()
	n.name = "Party"
	var p: Array = []
	var cam := Vector3(2.35, 1.0, 2.5)
	match kind():
		"kites":
			_kite_crate(n, p)
		"mirrors":
			_sun_mirror(n, p)
		"film":
			_projector(n, p)
			cam = Vector3(-2.9, 1.0, -0.6)  # by the screen: from behind there is nobody to see
		"band":
			_bandstand(n, p)
	Props.camera(n, p, cam)
	n.add_child(Props._merged(p, 0.7))
	return n


func use_at() -> Vector3:
	match kind():
		"mirrors":
			return SUN_AT + Vector3(0, 0.9, 0)
		"film":
			return PROJECTOR + Vector3(0, 0.9, 0)
		"band":
			return Vector3(0, 0.8, 1.3)
	return SPOOL


func place(k: int, n: int) -> Array:
	match kind():
		"film":  # two rows, all of them looking at the screen
			var front: int = ceili(n * 0.5)
			var row: int = front if k < front else n - front
			var i: int = k if k < front else k - front
			var x: float = (i - (row - 1) * 0.5) * 1.5
			return [Vector3(x, 0, -0.5 if k < front else 0.65), Vector3(-x * 0.25, 0, -3.0)]
		"band":  # under the bars
			return [Vector3(lerpf(-1.65, 1.65, float(k) / maxi(1, n - 1)), 0, BACK_Z + 0.25), Vector3.BACK]
	return []


func dress(holder: Node3D, rv: RobotVisual, k: int) -> void:
	var top: Vector3 = Props.crown(rv)
	match kind():
		"kites":
			var kite := _flown(k, 4.3 + 0.45 * ((k * 2) % 4), 4, _colors())
			kite.position = top
			kite.rotation.y = PI  # it stands with its back to the wind; step() keeps the kite there when it dances
			holder.add_child(kite)
		"mirrors":
			var hat := Props.hat("cone", k, FOIL, 0.44)
			hat.position = top - Vector3(0, 0.03, 0)
			holder.add_child(hat)
		"band":
			var p: Array = []
			Props._rod(p, Vector3(0, -0.04, 0), Vector3(0, 0.44, 0), 0.016, Props.WOOD)
			Props._p(p, ProcMesh.sphere(0.075, 10, 7), Vector3(0, 0.46, 0), Props.RED)
			var stick := Props._merged(p)
			stick.name = "Mallet"
			stick.position = top
			holder.add_child(stick)


func tune() -> AudioStream:
	if kind() != "band":
		return super()
	if _hum == null:  # a wet finger on the rim of a big bowl: whole hertz, so one second goes round without a seam
		var b := StorySfx._buf(1.0)
		for i: int in b.size():
			var t: float = float(i) / StorySfx.RATE
			b[i] = (0.05 * sin(TAU * 131.0 * t) + 0.04 * sin(TAU * 196.0 * t) + 0.02 * sin(TAU * 393.0 * t)) * (1.0 + 0.3 * sin(TAU * 2.0 * t))
		_hum = StorySfx.wav(b, true)
	return _hum


func begin() -> void:
	if is_instance_valid(_dusk):
		_dusk.show_at(0.0, Settings.reduced_motion)
	var calm: bool = Settings.reduced_motion
	match kind():
		"kites":
			(eve.party.get_node("Ready") as Node3D).visible = false
			_own_kite = _flown(3, 5.4, 9, _colors())
			_own_kite.position = SPOOL
			eve.party.add_child(_own_kite)
			if not calm:
				_own_kite.scale = Vector3.ONE * 0.05
				_own_kite.create_tween().tween_property(_own_kite, "scale", Vector3.ONE, 1.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		"mirrors":
			var to := Basis.looking_at(-(BALL_AT - _dish.position)).get_rotation_quaternion()
			_dish.create_tween().tween_property(_dish, "quaternion", to, 0.1 if calm else 0.8).set_trans(Tween.TRANS_SINE)
			if eve._music:
				eve._music.pitch_scale = 1.25  # the same box, wound up for dancing
		"film":
			if eve._music:
				eve._music.pitch_scale = 0.84  # and as an old piano beside a screen
		"band":
			for k: int in BARS.size():
				var a := AudioStreamPlayer3D.new()
				a.bus = "Jukebox"
				a.stream = StorySfx.stream("tine")
				a.pitch_scale = pow(2.0, BARS[k] / 12.0)
				a.unit_size = 5.0
				a.max_distance = 40.0
				a.volume_db = -3.0
				a.position = Vector3(_bar_x(k), 1.7, BACK_Z)
				eve.party.add_child(a)
				_players.append(a)


func step(delta: float, t: float, dance: float) -> void:
	super.step(delta, t, dance)
	_clock += delta
	match kind():
		"kites":
			for k: int in eve.robots.size():
				var h: Node3D = eve.robots[k]
				_fly(h.get_node("Kite") as Node3D, -h.rotation.y - 0.12 * h.position.x, k * 1.9, dance)
			if _own_kite:
				_fly(_own_kite, 0.0, 0.7, dance)
		"mirrors":
			_step_spots(delta, t, dance)
		"film":
			_step_film(delta, t, dance)
		"band":
			_step_band(delta, t, dance)


## With a transform of its own; Props._p() takes a place and degrees.
static func _add(out: Array, m: Mesh, xf: Transform3D, c: Color) -> void:
	out.append(ProcMesh.part(m, xf, c.srgb_to_linear()))


## Bright paint: seen as it is, whatever the light does.
static func _bright(alpha: float = 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(1, 1, 1, alpha)
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static func _bright_mesh(parts: Array, at: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := EggProps.mesh(ProcMesh.merge(parts), _bright(), at)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func _post(p: Array, x: float, h: float, r: float = 0.05) -> void:
	Props._p(p, ProcMesh.cyl(r, r + 0.015, h, 8), Vector3(x, h * 0.5, BACK_Z), Props.WOOD)
	Props._p(p, ProcMesh.cyl(0.19, 0.25, 0.16, 10), Vector3(x, 0.07, BACK_Z), Props.STEEL.darkened(0.25))


# --- Bench Cut: kites ------------------------------------------------------------------------------

## What stays: a rail with the spare kites, and a mast whose own kite never comes down.
func _kite_rack(n: Node3D, p: Array, colors: Array) -> void:
	_post(p, -Props.HALF_W, 2.5, 0.04)
	for x: float in [-2.3, 1.9]:
		_post(p, x, 1.78, 0.035)
	Props._rod(p, Vector3(-2.45, 1.72, BACK_Z), Vector3(2.05, 1.72, BACK_Z), 0.03, Props.WOOD.darkened(0.1))
	for k: int in 4:
		_kite(p, Transform3D(Basis(Vector3.BACK, 0.07 * sin(k * 2.0)), Vector3(-1.75 + k * 1.1, 1.12, BACK_Z + 0.07)), k + 1, 2, colors)
	var mast := _flown(0, 3.6, 5, colors)
	mast.position = Vector3(-Props.HALF_W, 2.5, BACK_Z)
	mast.rotation.y = 0.25
	mast.tree_entered.connect(_sway.bind(mast), CONNECT_ONE_SHOT)
	n.add_child(mast)
	EggProps.collider(n, Vector3(4.5, 1.8, 0.2), Vector3(-0.2, 0.9, BACK_Z))
	EggProps.collider(n, Vector3(0.2, 2.4, 0.2), Vector3(-Props.HALF_W, 1.2, BACK_Z))


## To and fro by itself: the trace stays when the party is long over and nobody drives it any more.
func _sway(kite: Node3D) -> void:
	if Settings.reduced_motion:
		return
	var from: Vector3 = kite.rotation
	var tw := kite.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	tw.tween_property(kite, "rotation", from + Vector3(0.08, 0.17, 0), 2.3)
	tw.tween_property(kite, "rotation", from + Vector3(-0.05, -0.13, 0), 2.9)
	tw.tween_property(kite, "rotation", from, 1.7)


## A kite of two cloths on two sticks, nose up, its middle at `xf`, with a tail of `bows` bows.
static func _kite(p: Array, xf: Transform3D, k: int, bows: int, colors: Array) -> void:
	for s: float in [-1.0, 1.0]:
		_add(p, Props.cloth(PackedVector2Array([Vector2(0, 0.55), Vector2(0.42 * s, 0.14), Vector2(0, -0.65)])), xf,
			Color(str(colors[(k if s < 0.0 else k + 2) % colors.size()])))
	_add(p, ProcMesh.box(Vector3(0.022, 1.2, 0.022)), xf * Transform3D(Basis(), Vector3(0, -0.05, -0.012)), Props.WOOD)
	_add(p, ProcMesh.box(Vector3(0.84, 0.022, 0.022)), xf * Transform3D(Basis(), Vector3(0, 0.14, -0.012)), Props.WOOD)
	var last: Vector3 = xf * Vector3(0, -0.65, 0)
	for i: int in bows:
		var at := Vector3(0.09 * sin(i * 1.7 + k), -0.8 - 0.19 * i, 0)
		Props._rod(p, last, xf * at, 0.007, Props.CREAM)
		_add(p, ProcMesh.box(Vector3(0.15, 0.055, 0.01)), xf * Transform3D(Basis(Vector3.BACK, 0.5 * sin(i * 2.3)), at), Color(str(colors[(k + i) % colors.size()])))
		last = xf * at


## A kite in the air with its line, one mesh. The origin is where the line is tied.
static func _flown(k: int, line_m: float, bows: int, colors: Array) -> MeshInstance3D:
	var p: Array = []
	var up := Vector3(0, sin(RISE) * line_m, -cos(RISE) * line_m)
	for s: int in 5:
		Props._rod(p, Props._sag(Vector3.ZERO, up, s / 5.0, 0.12), Props._sag(Vector3.ZERO, up, (s + 1) / 5.0, 0.12), 0.008, Props.CREAM)
	_kite(p, Transform3D(Basis(Vector3.RIGHT, 0.35), up), k, bows, colors)
	var m := Props._merged(p, 0.85)
	m.name = "Kite"
	m.visibility_range_end = 95.0
	return m


func _kite_crate(n: Node3D, p: Array) -> void:
	var c := Vector3(SPOOL.x, 0, SPOOL.z)
	Props._p(p, ProcMesh.box(Vector3(0.9, 0.5, 0.5)), c + Vector3(0, 0.25, 0), Props.WOOD.darkened(0.1))
	for y: float in [0.09, 0.25, 0.41]:
		Props._p(p, ProcMesh.box(Vector3(0.93, 0.12, 0.53)), c + Vector3(0, y, 0), Props.WOOD.lightened(0.1 * y))
	# The spool, with its crank.
	for x: float in [-0.14, 0.14]:
		Props._p(p, ProcMesh.cyl(0.17, 0.17, 0.03, 16), SPOOL + Vector3(x, 0, 0), Props.STEEL, Vector3(0, 0, 90))
	Props._p(p, ProcMesh.cyl(0.1, 0.1, 0.26, 14), SPOOL, Props.CREAM, Vector3(0, 0, 90))
	Props._rod(p, SPOOL + Vector3(0.14, 0, 0), SPOOL + Vector3(0.28, 0, 0), 0.015, Props.DARK)
	Props._rod(p, SPOOL + Vector3(0.28, -0.02, 0), SPOOL + Vector3(0.28, 0.13, 0), 0.015, Props.DARK)
	# What was left over: rolls of cloth and a pot of glue.
	var colors: Array = _colors()
	for k: int in 3:
		Props._p(p, ProcMesh.cyl(0.07, 0.07, 0.85 - 0.12 * k, 10), Vector3(-1.55, 0.07 + (0.12 if k == 2 else 0.0), 1.35 + 0.15 * (k if k < 2 else 0.5)), Color(str(colors[k])), Vector3(0, 0, 90))
	Props._p(p, ProcMesh.cyl(0.08, 0.07, 0.15, 12), c + Vector3(0.33, 0.575, 0.05), Props.RED)
	Props._rod(p, c + Vector3(0.33, 0.6, 0.05), c + Vector3(0.4, 0.82, 0.02), 0.012, Props.WOOD)
	var own: Array = []
	_kite(own, Transform3D(Basis.from_euler(Vector3(-0.3, 0.2, 0)), c + Vector3(0.62, 0.68, 0.34)), 3, 0, colors)
	var ready_ := Props._merged(own, 0.85)
	ready_.name = "Ready"
	n.add_child(ready_)
	EggProps.collider(n, Vector3(0.95, 0.85, 0.55), c + Vector3(0, 0.42, 0))


func _fly(kite: Node3D, yaw: float, phase: float, dance: float) -> void:
	var wide: float = 0.02 if Settings.reduced_motion else 0.06 + 0.1 * dance
	kite.rotation = Vector3(sin(_clock * 1.1 + phase) * wide, yaw + cos(_clock * 0.8 + phase * 1.7) * wide * 1.8, 0)


# --- Mirror Field: the ball ------------------------------------------------------------------------

## What stays: the beam with the ball. It turns for good.
func _gallows(n: Node3D, p: Array) -> void:
	for s: float in [-1.0, 1.0]:
		var x: float = 2.35 * s
		_post(p, x, BEAM_Y + 0.06)
		Props._rod(p, Vector3(x, 2.45, BACK_Z), Vector3(x - 0.55 * s, BEAM_Y, BACK_Z), 0.03, Props.WOOD.darkened(0.1))
		Props._p(p, ProcMesh.box(Vector3(0.52, 0.74, 0.03)), Vector3(x - 0.05 * s, 0.37, BACK_Z + 0.24), Props.DARK, Vector3(-14, 0, 5 * s))
		Props._p(p, ProcMesh.box(Vector3(0.44, 0.66, 0.03)), Vector3(x - 0.05 * s, 0.375, BACK_Z + 0.25), SILVER[1], Vector3(-14, 0, 5 * s))
		EggProps.collider(n, Vector3(0.5, 3.0, 0.4), Vector3(x, 1.5, BACK_Z + 0.1))
	Props._rod(p, Vector3(-2.5, BEAM_Y, BACK_Z), Vector3(2.5, BEAM_Y, BACK_Z), 0.045, Props.WOOD)
	Props._rod(p, Vector3(0, BEAM_Y, BACK_Z), BALL_AT + Vector3(0, 0.36, 0), 0.01, Props.DARK)
	var ball := EggProps.mesh(ProcMesh.merge(_ball_parts()), EggProps.vc(0.12, 0.9), BALL_AT)
	ball.name = "Ball"
	ball.tree_entered.connect(_turn.bind(ball), CONNECT_ONE_SHOT)
	n.add_child(ball)


func _turn(ball: Node3D) -> void:
	if not Settings.reduced_motion:
		ball.create_tween().set_loops().tween_property(ball, "rotation:y", TAU, 24.0).from(0.0)


static func _ball_parts() -> Array:
	var p: Array = []
	Props._p(p, ProcMesh.sphere(0.37, 14, 8), Vector3.ZERO, Props.DARK)
	var at: int = 0
	for ring: int in 8:
		var lat: float = lerpf(-1.25, 1.25, ring / 7.0)
		var n: int = maxi(5, int(TAU * cos(lat) * 0.4 / 0.15))
		for i: int in n:
			at += 1
			if at % 9 == 4:
				continue  # not every piece was found
			var d := Vector3(cos(lat) * cos(TAU * i / n), sin(lat), cos(lat) * sin(TAU * i / n))
			_add(p, ProcMesh.box(Vector3(0.125, 0.125, 0.014)), Transform3D(Basis.looking_at(d), d * 0.39), SILVER[at % SILVER.size()])
	return p


func _sun_mirror(n: Node3D, p: Array) -> void:
	Props._p(p, ProcMesh.cyl(0.24, 0.3, 0.1, 14), SUN_AT + Vector3(0, 0.05, 0), Props.STEEL.darkened(0.3))
	Props._p(p, ProcMesh.cyl(0.035, 0.05, 0.95, 8), SUN_AT + Vector3(0, 0.5, 0), Props.STEEL)
	Props._p(p, ProcMesh.cyl(0.12, 0.12, 0.03, 14), SUN_AT + Vector3(0.1, 0.72, 0), Props.RED, Vector3(0, 0, 90))
	var d: Array = []
	Props._p(d, ProcMesh.box(Vector3(0.92, 0.64, 0.05)), Vector3.ZERO, Props.DARK)
	Props._p(d, ProcMesh.box(Vector3(0.84, 0.56, 0.02)), Vector3(0, 0, 0.026), SILVER[0])
	var dish := EggProps.mesh(ProcMesh.merge(d), EggProps.vc(0.1, 0.85), SUN_AT + Vector3(0, 1.05, 0))
	dish.name = "SunMirror"
	dish.basis = Basis.looking_at(Vector3(0.3, 0.6, -1.0))  # its face is +z: down at the sand
	n.add_child(dish)
	_dish = dish
	EggProps.collider(n, Vector3(0.6, 1.2, 0.5), SUN_AT + Vector3(0, 0.6, 0))
	_spot_mat = _bright(0.0)
	_spots.clear()
	for k: int in 2:
		var s := MeshInstance3D.new()
		s.name = "Spots%d" % k
		s.mesh = _spot_mesh(6 if Settings.quality == Settings.Quality.LOW else 13, 11 + k)
		s.material_override = _spot_mat
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		s.position = Vector3(0, 0.06 + 0.012 * k, 0.5)
		s.visible = false
		n.add_child(s)
		_spots.append(s)


## Flat spots of light on the ground round the middle.
static func _spot_mesh(count: int, seed_: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var v := PackedVector3Array()
	var c := PackedColorArray()
	for i: int in count:
		var a: float = TAU * (i + 0.6 * rng.randf()) / count
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-out.z, 0, out.x)
		var mid: Vector3 = out * rng.randf_range(0.8, 3.3)
		var r: float = rng.randf_range(0.11, 0.2)
		var tint: Color = SPOT_TINTS[i % SPOT_TINTS.size()].srgb_to_linear()
		for e: int in 6:
			for w: Vector3 in [mid, mid + (out * 1.5 * cos(TAU * e / 6.0) + side * sin(TAU * e / 6.0)) * r,
					mid + (out * 1.5 * cos(TAU * (e + 1) / 6.0) + side * sin(TAU * (e + 1) / 6.0)) * r]:
				v.append(w)
				c.append(tint)
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_COLOR] = c
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


func _step_spots(delta: float, t: float, dance: float) -> void:
	if _spots.is_empty():
		return
	var on: float = clampf((t - 0.6) / 1.2, 0.0, 1.0) if t >= 0.0 else (0.0 if TownEvenings.waiting(eve.hub_index) else 0.6)
	_spot_mat.albedo_color.a = 0.75 * on
	var speed: float = 0.05 if Settings.reduced_motion else 0.25 + 0.45 * dance
	for k: int in _spots.size():
		_spots[k].visible = on > 0.0
		_spots[k].rotation.y += delta * speed * (1.0 if k == 0 else -0.7)


# --- Truck Stop OH-7: the film ----------------------------------------------------------------------

## What stays: a bedsheet between two posts. The truck across the yard sees it best.
func _screen(n: Node3D, p: Array) -> void:
	var top: float = SHEET.end.y
	for s: float in [-1.0, 1.0]:
		_post(p, 2.4 * s, top + 0.2)
		for y: float in [SHEET.position.y + 0.04, SHEET.position.y + SHEET.size.y * 0.5, top - 0.04]:  # tied to the posts
			Props._rod(p, Vector3(2.18 * s, y, BACK_Z), Vector3(2.4 * s, y + 0.03, BACK_Z), 0.01, Props.DARK)
	Props._rod(p, Vector3(-2.4, top + 0.08, BACK_Z), Vector3(2.4, top + 0.08, BACK_Z), 0.025, Props.WOOD.darkened(0.1))
	Props._p(p, ProcMesh.box(Vector3(SHEET.size.x, SHEET.size.y, 0.012)), Vector3(0, SHEET.get_center().y, BACK_Z), Color(0.95, 0.93, 0.87))
	for y: float in [SHEET.position.y + 0.03, top - 0.03]:  # its hems still say what it was
		Props._p(p, ProcMesh.box(Vector3(SHEET.size.x, 0.025, 0.016)), Vector3(0, y, BACK_Z), Color(0.45, 0.6, 0.72))
	Props._p(p, ProcMesh.box(Vector3(0.24, 0.2, 0.016)), Vector3(1.95, SHEET.position.y + 0.16, BACK_Z), Color(0.8, 0.56, 0.42), Vector3(0, 0, 9))
	EggProps.collider(n, Vector3(4.9, top, 0.15), Vector3(0, top * 0.5, BACK_Z))


func _projector(n: Node3D, p: Array) -> void:
	Props._p(p, ProcMesh.box(Vector3(0.62, 0.62, 0.52)), PROJECTOR + Vector3(0, 0.31, 0), Props.WOOD.darkened(0.1))
	for y: float in [0.1, 0.31, 0.52]:
		Props._p(p, ProcMesh.box(Vector3(0.65, 0.14, 0.55)), PROJECTOR + Vector3(0, y, 0), Props.WOOD.lightened(0.1 * y))
	Props._p(p, ProcMesh.rounded_box(Vector3(0.2, 0.3, 0.42), 0.03, 2), PROJECTOR + Vector3(0, 0.78, 0), Color(0.29, 0.38, 0.4))
	Props._p(p, ProcMesh.cyl(0.05, 0.065, 0.14, 12), PROJECTOR + Vector3(0, 0.84, -0.27), Props.STEEL, Vector3(90, 0, 0))
	Props._rod(p, PROJECTOR + Vector3(0, 0.9, 0.1), PROJECTOR + Vector3(0.14, 1.1, 0.16), 0.02, Props.DARK)
	Props._p(p, ProcMesh.cyl(0.15, 0.15, 0.03, 16), PROJECTOR + Vector3(0.14, 0.76, 0.16), Props.STEEL, Vector3(0, 0, 90))
	for at: Vector3 in [Vector3(-0.78, 0, 0.1), Vector3(0.75, 0, 0.12), Vector3(1.5, 0, 0.7)]:  # nobody watches a film without
		Props._bolts(at, 1.2, p)
	var r: Array = []
	Props._p(r, ProcMesh.cyl(0.17, 0.17, 0.03, 16), Vector3.ZERO, Props.STEEL.lightened(0.15), Vector3(0, 0, 90))
	for k: int in 3:
		Props._p(r, ProcMesh.cyl(0.045, 0.045, 0.034, 8), Vector3(0, 0.1 * cos(TAU * k / 3.0), 0.1 * sin(TAU * k / 3.0)), Props.DARK, Vector3(0, 0, 90))
	_reel = Props._merged(r, 0.4)
	_reel.name = "Reel"
	_reel.position = PROJECTOR + Vector3(0.14, 1.1, 0.16)
	n.add_child(_reel)
	EggProps.collider(n, Vector3(0.65, 1.1, 0.6), PROJECTOR + Vector3(0, 0.55, 0))
	_film = _film_parts()
	n.add_child(_film)
	_beam = null
	if Settings.quality > Settings.Quality.LOW:
		_beam = _light_beam(PROJECTOR + Vector3(0, 0.84, -0.34))
		n.add_child(_beam)


## The film, cut out of paper: a truck, a sun, and somebody small who wants a ride.
static func _film_parts() -> Node3D:
	var film := Node3D.new()
	film.name = "Film"
	film.position = Vector3(0, SHEET.position.y, BACK_Z + 0.02)
	film.visible = false
	var b: Array = []
	for band: Array in [[0.1, 0.45, Color(0.8, 0.54, 0.3)], [0.55, 0.55, Color(0.96, 0.74, 0.42)], [1.1, 0.55, Color(0.9, 0.52, 0.32)], [1.65, 0.55, Color(0.6, 0.29, 0.36)]]:
		Props._p(b, ProcMesh.box(Vector3(4.2, band[1], 0.004)), Vector3(0, float(band[0]) + float(band[1]) * 0.5, 0), band[2])
	Props._p(b, Props.cloth(PackedVector2Array([Vector2(-2.1, 0.55), Vector2(-1.3, 0.84), Vector2(-0.4, 0.63), Vector2(0.5, 0.95), Vector2(1.5, 0.7), Vector2(2.1, 0.8), Vector2(2.1, 0.55)])),
		Vector3(0, 0, 0.018), Color(0.7, 0.38, 0.24))
	film.add_child(_bright_mesh(b))
	var s: Array = []
	Props._p(s, ProcMesh.cyl(0.24, 0.24, 0.006, 22), Vector3.ZERO, Color(1.0, 0.92, 0.66), Vector3(90, 0, 0))
	var sun := _bright_mesh(s)
	sun.name = "Sun"
	film.add_child(sun)
	film.add_child(_paper_truck())
	film.add_child(_paper_lizard())
	# TRANSLATORS: "Load 42" is the lizard that lives under the truck, and here the title of a film.
	var title := EggProps.label(TranslationServer.translate("Load 42"), 110, Color(0.3, 0.13, 0.1), Vector3(0, 1.42, 0.07), Vector3.ZERO, true)
	title.name = "Title"
	film.add_child(title)
	return film


static func _paper_truck() -> Node3D:
	var dark := Color(0.32, 0.15, 0.12)
	var p: Array = []
	Props._p(p, Props.cloth(PackedVector2Array([Vector2(-0.6, 0.28), Vector2(-0.78, 0.7), Vector2(0.24, 0.64), Vector2(0.18, 0.28)])), Vector3.ZERO, Color(0.86, 0.6, 0.18))
	Props._p(p, ProcMesh.box(Vector3(0.36, 0.42, 0.01)), Vector3(0.44, 0.45, 0), Color(0.86, 0.6, 0.18))
	Props._p(p, ProcMesh.box(Vector3(0.18, 0.15, 0.014)), Vector3(0.5, 0.54, 0), Color(0.98, 0.93, 0.8))
	Props._p(p, ProcMesh.box(Vector3(1.24, 0.09, 0.012)), Vector3(0.0, 0.25, 0), dark)
	for x: float in [-0.38, 0.42]:
		Props._p(p, ProcMesh.cyl(0.18, 0.18, 0.02, 18), Vector3(x, 0.18, 0), dark, Vector3(90, 0, 0))
		Props._p(p, ProcMesh.cyl(0.07, 0.07, 0.024, 12), Vector3(x, 0.18, 0), Color(0.93, 0.86, 0.7), Vector3(90, 0, 0))
	var m := _bright_mesh(p)
	m.name = "Truck"
	return m


static func _paper_lizard() -> Node3D:
	var green := Color(0.24, 0.5, 0.36)
	var p: Array = []
	Props._p(p, ProcMesh.sphere(0.1, 12, 6), Vector3(0, 0.09, 0), green, Vector3.ZERO, Vector3(1.7, 0.55, 0.06))
	Props._p(p, ProcMesh.sphere(0.07, 10, 6), Vector3(0.2, 0.13, 0), green, Vector3.ZERO, Vector3(1.2, 0.8, 0.09))
	Props._p(p, Props.cloth(PackedVector2Array([Vector2(-0.12, 0.13), Vector2(-0.12, 0.06), Vector2(-0.42, 0.14)])), Vector3.ZERO, green)
	for x: float in [-0.09, 0.09]:
		Props._p(p, ProcMesh.box(Vector3(0.03, 0.09, 0.008)), Vector3(x, 0.035, 0), green, Vector3(0, 0, 200.0 * x))
	Props._p(p, ProcMesh.cyl(0.015, 0.015, 0.02, 8), Vector3(0.22, 0.15, 0), Color(0.98, 0.93, 0.8), Vector3(90, 0, 0))
	var m := _bright_mesh(p)
	m.name = "Lizard"
	return m


## From the lens to the four corners of the sheet, barely there.
static func _light_beam(from: Vector3) -> MeshInstance3D:
	var q: Array[Vector3] = [Vector3(-2.1, SHEET.position.y + 0.1, BACK_Z + 0.1), Vector3(2.1, SHEET.position.y + 0.1, BACK_Z + 0.1),
		Vector3(2.1, SHEET.end.y - 0.1, BACK_Z + 0.1), Vector3(-2.1, SHEET.end.y - 0.1, BACK_Z + 0.1)]
	var v := PackedVector3Array()
	var c := PackedColorArray()
	for k: int in 4:
		for w: Vector3 in [from, q[k], q[(k + 1) % 4]]:
			v.append(w)
			c.append(Color(1.0, 0.86, 0.6))
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_COLOR] = c
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.name = "Beam"
	mi.mesh = m
	mi.material_override = _bright(0.05)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	return mi


func _step_film(delta: float, t: float, dance: float) -> void:
	var on: bool = t >= 0.0
	_film.visible = on
	if _beam:
		_beam.visible = on
	if not on:
		return
	var calm: bool = Settings.reduced_motion
	if not calm:
		_reel.rotation.x -= delta * 3.0
	# They came to watch: nobody hops, the rows sway a little together.
	if dance > 0.0:
		for h: Node3D in eve.robots:
			h.position.y = 0.0
			h.rotation.y = float(h.get_meta("yaw"))
			h.rotation.z = 0.0 if calm else sin(_clock * 1.5) * 0.05 * dance
	var u: float = clampf((t - 1.6) / 5.4, 0.0, 1.0)
	(_film.get_node("Title") as Node3D).visible = t < 2.0
	(_film.get_node("Sun") as Node3D).position = Vector3(lerpf(-1.7, 1.6, u), 0.98 + 0.85 * sin(PI * u), 0.01)
	var truck: Node3D = _film.get_node("Truck")
	truck.visible = t >= 2.0
	truck.position = Vector3(lerpf(-1.2, 1.1, smoothstep(0.0, 1.0, u)), 0.3 + (0.0 if calm else 0.015 * absf(sin(t * 11.0))), 0.035)
	# He runs after it, and rides home on it.
	var v: float = clampf((t - 3.2) / 3.4, 0.0, 1.0)
	var liz: Node3D = _film.get_node("Lizard")
	liz.visible = t >= 3.2
	var jump: float = clampf((v - 0.8) / 0.2, 0.0, 1.0)
	liz.position = Vector3(lerpf(-1.6, truck.position.x + TRUCK_BED.x, v), lerpf(0.26, truck.position.y + TRUCK_BED.y - 0.03, jump) + 0.18 * sin(PI * jump), 0.055)
	liz.rotation.z = 0.0 if calm or v >= 1.0 else sin(t * 15.0) * 0.09


# --- Slag Dunes: the band ----------------------------------------------------------------------------

static func _bar_x(k: int) -> float:
	return -1.75 + 0.5 * k


## What stays: eight bars of slag glass on a beam.
func _chimes(n: Node3D, p: Array) -> void:
	var beam: float = 2.4
	for s: float in [-1.0, 1.0]:
		_post(p, 2.15 * s, beam + 0.05)
		EggProps.collider(n, Vector3(0.25, beam, 0.25), Vector3(2.15 * s, beam * 0.5, BACK_Z))
	Props._rod(p, Vector3(-2.3, beam, BACK_Z), Vector3(2.3, beam, BACK_Z), 0.045, Props.WOOD)
	for k: int in BARS.size():
		var long_m: float = 0.98 - 0.055 * k
		var at := Vector3(_bar_x(k), beam - 0.16, BACK_Z)
		for x: float in [-0.06, 0.06]:
			Props._rod(p, at + Vector3(x, 0.16, 0), at + Vector3(x, -0.03, 0), 0.006, Props.CREAM)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(GLASS[k], 0.82)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.roughness = 0.08
		mat.metallic = 0.1
		mat.emission_enabled = true
		mat.emission = GLASS[k].lightened(0.25)
		mat.emission_energy_multiplier = 0.0
		var bar := EggProps.mesh(ProcMesh.merge([ProcMesh.part(ProcMesh.rounded_box(Vector3(0.2, long_m, 0.045), 0.018, 2), ProcMesh.xf(Vector3(0, -long_m * 0.5, 0)))]), mat, at)
		bar.name = "Bar%d" % k
		n.add_child(bar)


func _bandstand(n: Node3D, p: Array) -> void:
	# The conductor's desk, with the score on it.
	var d := Vector3(0, 0, 1.2)
	Props._p(p, ProcMesh.cyl(0.2, 0.24, 0.05, 14), d + Vector3(0, 0.025, 0), Props.DARK)
	Props._rod(p, d, d + Vector3(0, 0.78, 0), 0.022, Props.DARK)
	Props._p(p, ProcMesh.box(Vector3(0.6, 0.42, 0.02)), d + Vector3(0, 0.86, 0), Props.WOOD, Vector3(-35, 0, 0))
	for x: float in [-0.14, 0.14]:
		Props._p(p, ProcMesh.box(Vector3(0.25, 0.33, 0.012)), d + Vector3(x, 0.875, 0.012), Props.CREAM, Vector3(-35, 0, 0))
	EggProps.collider(n, Vector3(0.5, 1.0, 0.4), d + Vector3(0, 0.5, 0))
	# More glass than they need: a row of bottles, and a bowl as big as a drum.
	var g: Array = []
	var c := Vector3(-2.7, 0, 0.4)
	Props._p(p, ProcMesh.box(Vector3(0.6, 0.4, 1.3)), c + Vector3(0, 0.2, 0), Props.WOOD.darkened(0.1))
	for k: int in 5:
		var h: float = 0.36 - 0.045 * k
		var at: Vector3 = c + Vector3(0, 0.4, -0.48 + 0.24 * k)
		Props._p(g, ProcMesh.cyl(0.075, 0.085, h, 12), at + Vector3(0, h * 0.5, 0), GLASS[k + 2])
		Props._p(g, ProcMesh.cyl(0.03, 0.06, 0.12, 10), at + Vector3(0, h + 0.06, 0), GLASS[k + 2].lightened(0.1))
	var o := Vector3(2.75, 0, 0.3)
	Props._p(p, ProcMesh.cyl(0.3, 0.36, 0.22, 16), o + Vector3(0, 0.11, 0), Props.WOOD.darkened(0.15))
	Props._p(g, ProcMesh.hemisphere(0.46, 20, 8), o + Vector3(0, 0.62, 0), GLASS[1], Vector3(180, 0, 0))
	Props._p(g, ProcMesh.torus(0.42, 0.49, 24, 8), o + Vector3(0, 0.62, 0), GLASS[1].lightened(0.2))
	Props._p(g, ProcMesh.cyl(0.43, 0.43, 0.012, 20), o + Vector3(0, 0.58, 0), Color(0.4, 0.62, 0.66))  # the water that tunes it
	var glass := EggProps.mesh(ProcMesh.merge(g), EggProps.vc(0.08, 0.25))
	glass.name = "Glass"
	n.add_child(glass)
	EggProps.collider(n, Vector3(0.65, 0.8, 1.35), c + Vector3(0, 0.4, 0))
	EggProps.collider(n, Vector3(0.95, 0.7, 0.95), o + Vector3(0, 0.35, 0))
	_heard = -1.0
	_ring.resize(BARS.size())
	_ring.fill(0.0)
	_players.clear()


func _step_band(delta: float, t: float, dance: float) -> void:
	if _nod.size() != eve.robots.size():  # they come one a frame
		_nod.resize(eve.robots.size())
		_nod.fill(0.0)
	if t >= 0.0:
		for s: Array in SONG:
			var at: float = 0.4 + float(s[0]) * BEAT_S
			if at > _heard and at <= t:
				_strike(int(s[1]))
		_heard = t
	var calm: bool = Settings.reduced_motion
	for k: int in BARS.size():
		_ring[k] = maxf(0.0, _ring[k] - delta * 1.1)
		var bar := eve.trace.get_node("Bar%d" % k) as MeshInstance3D
		bar.rotation.x = 0.0 if calm else sin(_clock * 8.0 + k) * 0.14 * _ring[k]
		(bar.material_override as StandardMaterial3D).emission_energy_multiplier = 1.4 * _ring[k]
	for k: int in _nod.size():
		_nod[k] = maxf(0.0, _nod[k] - delta * 3.5)
		if dance > 0.0:  # no hopping out of time: up when it is their note
			eve.robots[k].position.y = 0.0 if calm else 0.15 * sin(PI * _nod[k])


func _strike(bar: int) -> void:
	_ring[bar] = 1.0
	if bar < _players.size():
		_players[bar].play()
	if not _nod.is_empty():
		_nod[roundi(float(bar) / (BARS.size() - 1) * (_nod.size() - 1))] = 1.0
