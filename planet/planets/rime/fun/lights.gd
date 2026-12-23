extends "res://planet/planets/rime/fun/piece.gd"
## A low northern-lights night. When it is night where Lumi is, two sheets of light come up close to the
## horizon and one crosses the sky over him, green into violet, for about two minutes. The crew robots
## in sight stop, turn and look up together for a while, then go on exactly where they left off.
## A standing Lumi looks up too, and Juno sometimes says one quiet line.
##
## The robots (_hold, _let_go): a robot that looks is an idle one whose next search for work is put off,
## and its job, bale and way are kept here with their claims, so nobody else takes them. Any order from
## the player wins at once. Nothing of this is in a save: after a quit they simply start work again.
## The lights hang over Lumi like the sky does (they follow him), fade out over the day side, and never
## show near the opened lake of Rime's great moment, whose own lights stay the brighter ones.

const SHADER := preload("res://planet/planets/rime/fun/rime_low_lights.gdshader")

const SHOW_S: float = 120.0
const IN_S: float = 16.0
const OUT_S: float = 20.0
const LOOK_FROM_S: float = 9.0     # they notice when the lights can be seen
const LOOK_S: float = 34.0
const LOOK_JOIN_S: float = 14.0    # a robot that comes into sight later than this drives on
const SEE_M: float = 85.0
const LET_GO_M: float = 130.0
const LAKE_FREE_M: float = 1400.0
const LINE_CHANCE: float = 0.35

# l10n:begin
const LINES: Array[String] = [
	"Nobody told them to stop. They just did.",
	"I have a word for this somewhere. It'll come to me.",
	"Work can wait a minute. I've checked with work.",
	"Nothing to scan. It's only pretty.",
]
# l10n:end

var strength: float = 0.0          # 0..1, how much shows now
var watching: Dictionary = {}      # slot -> what the robot was doing (see _hold)

var _t: float = -1.0               # seconds into the show, -1 = none
var _sky: MeshInstance3D
var _mat: ShaderMaterial
var _frame := Basis()              # x right, y up, -z where the lights stand
var _cut: float = 1.0              # goes to 0 when they must leave early
var _cutting: bool = false
var _spoken: bool = false
var _tinted: bool = false
var _rng := RandomNumberGenerator.new()

static var _mesh: ArrayMesh


func _init() -> void:
	event = true
	process_priority = 20  # after the crew and its robots: what is set here holds for the frame
	_rng.randomize()


func showing() -> bool:
	return _t >= 0.0


func can_start() -> bool:
	return not showing() and _dark() and _far_from_lake()


func start() -> bool:
	if showing():
		return false
	var up: Vector3 = up_at(lumi().global_position)
	var fwd: Vector3 = -lumi().global_basis.z
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam != null:
		fwd = -cam.global_basis.z
	fwd = fwd.slide(up)
	if fwd.length() < 0.1:
		fwd = up.cross(Vector3.RIGHT if absf(up.x) < 0.8 else Vector3.BACK)
	fwd = fwd.normalized().rotated(up, _rng.randf_range(-0.3, 0.3))
	_frame = Basis(fwd.cross(up), up, -fwd)
	_t = 0.0
	_cut = 1.0
	_cutting = false
	_spoken = false
	_build()
	_follow()
	sound("ri_low_lights", "aurora_shimmer", 0.9, -16.0)
	return true


func stop() -> void:
	_release_all()
	_tint(0.0)
	_t = -1.0
	strength = 0.0
	if _sky != null:
		_sky.queue_free()
		_sky = null


func _exit_tree() -> void:
	stop()


## Dev: the lights at once, whatever the hour.
func dev_show() -> void:
	start()


# --- When ---------------------------------------------------------------------------------------------

func _sky_director() -> SkyDirector:
	return world.get("sky_director") as SkyDirector


## Full night here, with some of it left, and no snow or storm to hide the sky.
func _dark() -> bool:
	var sky: SkyDirector = _sky_director()
	if sky == null or sky.daylight > 0.05 or sky.storm > 0.2 or sky.snow > 0.3:
		return false
	return sky.time_of_day > 0.8 or sky.time_of_day < 0.15


func _far_from_lake() -> bool:
	for n: Node in get_tree().get_nodes_in_group("rime_finish"):
		if not bool(n.get("done")) and (n.get("saved") as Dictionary).is_empty():
			return false  # the moment itself is playing
		if (n.get("_o") as Vector3).distance_to(lumi().global_position) < LAKE_FREE_M:
			return false
	return true


## Something bigger has the stage: a flight, a film. (An open map or menu is no reason to go.)
func _must_go() -> bool:
	var sites: OrbitSites = OrbitSites.of(world)
	if sites != null and sites.hop != null and sites.hop.flying:
		return true
	return StoryScene.busy(world) or Loader.active or not _far_from_lake()


# --- The show -----------------------------------------------------------------------------------------

func _tend() -> void:
	if not showing():
		return
	if not _cutting and _must_go():
		_cutting = true
		_release_all()
	if not _cutting and _t > LOOK_FROM_S and _t < LOOK_FROM_S + LOOK_JOIN_S:
		_gather()


func _live(delta: float) -> void:
	if not showing():
		return
	_t += delta
	if _cutting:
		_cut = move_toward(_cut, 0.0, delta * 0.4)
	if _t >= SHOW_S or _cut <= 0.0:
		var whole: bool = not _cutting
		stop()
		ended.emit(whole)
		return
	var day: SkyDirector = _sky_director()
	var night: float = 1.0 - smoothstep(0.03, 0.35, day.daylight) if day != null and not DevHooks.has("rime-fun") else 1.0
	strength = smoothstep(0.0, IN_S, _t) * (1.0 - smoothstep(SHOW_S - OUT_S, SHOW_S, _t)) * _cut * night
	_follow()
	_mat.set_shader_parameter("strength", strength)
	_mat.set_shader_parameter("t_slow", _t * (0.35 if Settings.reduced_motion else 1.0))
	_tint(strength)
	_watch(delta)
	_lumi_looks()
	if not _spoken and _t > LOOK_FROM_S + 12.0:
		_spoken = true
		_juno()


## The sheets keep over Lumi as he walks, turned with the ground under him.
func _follow() -> void:
	var at: Vector3 = lumi().global_position
	var up: Vector3 = up_at(at)
	if _frame.y.dot(up) < 0.9999999:
		_frame = (Basis(Quaternion(_frame.y, up)) * _frame).orthonormalized()
	_sky.global_transform = Transform3D(_frame, at)


## A breath of the lights' green in the night air: the sky's own hook, given back when they go.
func _tint(k: float) -> void:
	var sky: SkyDirector = _sky_director() if world != null and is_instance_valid(world) else null
	if sky == null or (k <= 0.0 and not _tinted):
		return
	_tinted = k > 0.0
	sky.night_tint = Color(0.2, 0.62, 0.5, 0.3 * k) if _tinted else Color(0, 0, 0, 0)


## Where a robot or Lumi at `at` looks: up into the brighter sheet.
func _look_at(at: Vector3) -> Vector3:
	return at - _frame.z * 100.0 + _frame.y * 62.0


func _lumi_looks() -> void:
	if _t < LOOK_FROM_S or _t > SHOW_S - OUT_S or not lumi() is Patch:
		return
	var idle: LumiIdle = (lumi() as Patch).idle_life
	if idle.busy or idle.idle_time < LumiIdle.ATTEND_FROM or idle.fidget != "" or str(idle.target.get("kind", "")) == "lights":
		return
	idle.target = {"kind": "lights", "id": "lights", "at": _look_at(lumi().global_position)}
	idle.set("_look_until", idle.idle_time + 14.0)


func _juno() -> void:
	var first: bool = not state.has("seen")
	state["seen"] = int(state.get("seen", 0)) + 1
	keep()
	if not first and _rng.randf() > LINE_CHANCE:
		return
	var juno: GlimDirector = GlimDirector.of(world)
	if juno == null or juno.bot == null or not Glim.is_found() or Subtitles.scene_up():
		return
	if juno.bot.global_position.distance_to(lumi().global_position) > 12.0:
		return
	# The one about the robots only when there are some; the rest in turn.
	var n: int = int(state.get("line", 0))
	if n == 0 and watching.is_empty():
		n = 1
	state["line"] = (n + 1) % LINES.size()
	keep()
	Subtitles.say(tr(LINES[n]), "glim")


# --- The robots ---------------------------------------------------------------------------------------

func _crew() -> SphereCrew:
	return SphereCrew.active if is_instance_valid(SphereCrew.active) else null


func _gather() -> void:
	var crew: SphereCrew = _crew()
	if crew == null:
		return
	for u: Dictionary in crew.near_units():
		if not watching.has(u["slot"]) and (u["bot"] as SphereBot).global_position.distance_to(lumi().global_position) < SEE_M:
			_hold(crew, u)


func _hold(crew: SphereCrew, u: Dictionary) -> void:
	if watching.has(u["slot"]) or is_same(u, crew.rescue) or str(u["mode"]) in ["passenger", "hello", "refill"]:
		return
	var b: SphereBot = u["bot"]
	if crew.crossing != null and crew.crossing.on_deck(b.dir):
		return
	if str(u["role"]) in CrewTending.ROLES or u.has("tend_key"):
		crew._drop_job(u)  # its little steps have clocks of their own: it finds the same plant again
	var h: Dictionary = {"u": u, "mode": u["mode"], "job": u["job"], "bale": u["bale"], "goal": b.goal, "path": b.path.duplicate(),
		"idle": u["idle"], "idle_s": (u["log"] as Dictionary)["idle_s"], "wait": _rng.randf_range(0.0, 2.2), "until": _t + LOOK_S + _rng.randf_range(0.0, 7.0)}
	crew._stop(u)
	u["job"] = -1
	u["bale"] = -1
	u["mode"] = "idle"
	u["idle"] = "lights"
	u["rescan"] = 5.0
	var badge: Node3D = b.get_node_or_null("Badge") as Node3D
	if badge != null:
		badge.visible = false  # no "z" over a robot that is wide awake
	watching[u["slot"]] = h


## Still one of the crew: a load or a transfer may have made the roster anew.
static func _in_crew(crew: SphereCrew, u: Dictionary) -> bool:
	var slot: int = int(u["slot"])
	return slot < crew.units.size() and is_same(crew.units[slot], u)


## Every frame: each robot stands still and turns to the lights; one that got an order goes at once.
func _watch(delta: float) -> void:
	if watching.is_empty():
		return
	var crew: SphereCrew = _crew()
	for slot: int in watching.keys():
		var h: Dictionary = watching[slot]
		var u: Dictionary = h["u"]
		if crew == null or not _in_crew(crew, u):
			watching.erase(slot)
			continue
		var b: SphereBot = u["bot"]
		if b == null or str(u["mode"]) != "idle" or float(u["rescan"]) <= 0.0 or _t > float(h["until"]) \
				or b.global_position.distance_to(lumi().global_position) > LET_GO_M:
			_let_go(crew, slot)
			continue
		u["rescan"] = 5.0
		h["wait"] = float(h["wait"]) - delta
		if float(h["wait"]) > 0.0:
			continue
		var want: Vector3 = SphereMath.tangent_dir(-_frame.z, b.dir, b.heading)
		b.heading = SphereSteer.turn(b.dir, b.heading, want, 1.5, delta)
		b._desired_s = Vector3.ZERO
		var rv: RobotVisual = b.visual as RobotVisual
		if rv != null:
			rv.mood = RobotVisual.MOOD_READY
			rv.attend = _look_at(b.global_position)


## Back to what it was doing. If it was given something else meanwhile, only its old claims are freed.
func _let_go(crew: SphereCrew, slot: int) -> void:
	var h: Dictionary = watching[slot]
	watching.erase(slot)
	var u: Dictionary = h["u"]
	var b: SphereBot = u["bot"]
	(u["log"] as Dictionary)["idle_s"] = h["idle_s"]
	if b != null:
		var badge: Node3D = b.get_node_or_null("Badge") as Node3D
		if badge != null:
			badge.visible = true
	if str(u["idle"]) == "lights":
		u["idle"] = h["idle"]
	var job: int = int(h["job"])
	var bi: int = crew._bale_index(int(h["bale"])) if int(h["bale"]) >= 0 else -1
	var free: bool = str(u["mode"]) == "idle" and float(u["rescan"]) > 0.0 and int(u["job"]) < 0
	if b == null or not free or (int(h["bale"]) >= 0 and bi < 0):
		if job >= 0 and int(u["job"]) != job and str(u["role"]) != "find":
			crew.release(job)
		if bi >= 0 and int(u["bale"]) != int(h["bale"]):
			crew.bales[bi]["claimed"] = ""
		if str(u["mode"]) == "idle":
			u["rescan"] = 0.0
		return
	u["job"] = job
	u["bale"] = h["bale"]
	u["mode"] = h["mode"]
	u["rescan"] = 0.0
	u["stall_best"] = INF
	u["stall_t"] = 0.0
	u["wp_goal"] = Vector3.ZERO
	b.goal = h["goal"]
	b.path = h["path"]


func _release_all() -> void:
	if watching.is_empty():
		return
	var crew: SphereCrew = _crew()
	if crew == null:
		watching.clear()
		return
	for slot: int in watching.keys():
		if _in_crew(crew, watching[slot]["u"]):
			_let_go(crew, slot)
	watching.clear()


# --- The sheets --------------------------------------------------------------------------------------

func _build() -> void:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = SHADER
	if _mesh == null:
		_mesh = _sheets()
	_mat.set_shader_parameter("strength", 0.0)
	_sky = MeshInstance3D.new()
	_sky.name = "LowLights"
	_sky.mesh = _mesh
	_sky.material_override = _mat
	_sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sky.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_sky.extra_cull_margin = 80.0
	_sky.set_meta("no_collide", true)
	add_child(_sky)
	_sky.top_level = true


## All three sheets in one mesh. The planet is small: 700 m out the ground lies far below eye level,
## so a hem at 20 m stands just over the land.
static func _sheets() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wide := PackedVector3Array()
	var behind := PackedVector3Array()
	var over := PackedVector3Array()
	const SEG := 56
	for i: int in SEG + 1:
		var u: float = float(i) / SEG
		var a: float = (u - 0.5) * 2.7
		var r: float = 660.0 * (1.0 + 0.13 * sin(u * 9.0) + 0.05 * sin(u * 23.0 + 1.0))
		wide.append(Vector3(sin(a) * r, 14.0 + 22.0 * sin(u * 5.0 + 0.6), -cos(a) * r))
		a = (u - 0.32) * 2.1
		r = 830.0 * (1.0 + 0.1 * sin(u * 7.0 + 2.0))
		behind.append(Vector3(sin(a) * r, 70.0 + 30.0 * sin(u * 4.0), -cos(a) * r))
		# From the left horizon over the sky a little ahead of him and down behind to the right.
		var s: float = u * 2.0 - 1.0
		over.append(Vector3(s * 760.0, 215.0 - 120.0 * s * s, -120.0 + 210.0 * s + 70.0 * sin(u * 10.0)))
	_sheet(st, wide, 215.0, Color(0.1, 0.1, 1.0))
	_sheet(st, behind, 300.0, Color(0.45, 0.6, 0.62))
	_sheet(st, over, 130.0, Color(0.8, 0.35, 0.5))
	return st.commit()


static func _sheet(st: SurfaceTool, hem: PackedVector3Array, height: float, look: Color) -> void:
	const ROWS := 4
	var n: int = hem.size()
	for i: int in n - 1:
		for j: int in ROWS:
			for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var k: int = i + c.x
				var v: float = float(j + c.y) / ROWS
				var along: Vector3 = hem[mini(k + 1, n - 1)] - hem[maxi(k - 1, 0)]
				st.set_color(look)
				st.set_uv(Vector2(float(k) / (n - 1), v))
				st.set_normal(along.cross(Vector3.UP).normalized())
				st.add_vertex(hem[k] + Vector3.UP * height * v)
